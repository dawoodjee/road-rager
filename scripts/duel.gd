extends RefCounted

# Races against other people: two players, or a pack of up to five.
# main.gd owns the race; this file owns everything about the others.
#
# How two games stay in step:
#   - The road is the same: oil, potholes and pickups are laid out from one shared seed.
#   - Each game drives its own car and tells the other where it is, 20 times a second.
#   - Every traffic car has ONE owner that drives it. The other game shows a mirror of it.
#     Whoever hits a car becomes its owner, so your hits always feel instant.
#   - Lost or late packets only make things a little less exact. Junk is thrown away.
#   - Everyone has a number (NetLink.me). When two disagree about a car, the lower number wins.
#   - If someone disappears, their traffic stays and the others race on.

const GameData := preload("res://scripts/game_data.gd")
const NetLink := preload("res://scripts/net_link.gd")
const NetLan := preload("res://scripts/net_lan.gd")
const NetPack := preload("res://scripts/net_pack.gd")
const NetRelay := preload("res://scripts/net_relay.gd")
const LobbyUI := preload("res://scripts/lobby_ui.gd")
const Share := preload("res://scripts/share.gd")

const SITE := "example.com/games/rager/play" # the playable web game. The landing page is one step up, at /games/rager.
const ONLINE_READY := true # The relay answers at SITE/relay. Off hides ONLINE.
const PROTOCOL := 5
const TOP_SPEED := {"EV": 327.0, "GAS": 341.0} # closer than solo. EVs launch harder, gas runs faster.
const CATCH_UP := 16.0 # most extra speed for the player behind

const PX := 2.45 / 0.24 # screen pixels per metre of road
const SEND_EVERY := 0.05
const SILENCE_LIMIT := 10.0
const FRIEND_LIMIT := 150.0 # your friend may still be in the chat app where the link was sent
const GO_DELAY := 1.5
const MEET_TIME := 1.4
const MAX_CARS := 10
const LOCK := 0.42 # seconds before it lands that a missile stops following you
const LONG_ROAD := 60000.0 # a knockout never gets this far
const CAR_BYTES := 32
const STATE_BYTES := 32

enum Msg { HELLO = 1, START, STATE, SHOVE, GIVE, READY, PING, PONG, BYE, MISSILE, BOOM }
enum Phase { OFF, CHOOSE, WIFI, ONLINE, CODE, TYPE, MEET, RACE, SEEK, PACK }

static var lan_targets: Array[String] = [] # tests stay off the real network

var m # main.gd
var link: NetLink
var phase := Phase.OFF
var notice := ""
var typed := ""
var my_id := 0
var rival_id := 0
var rival_car := 0

var versus := false # this race uses two-player rules, even after the other player left
var clock := 0.0 # seconds since GO, never stops
var my_finish := 0.0 # when I crossed the line, or in a knockout when I was out
var want_knockout := false # the choice on my lobby screen
var rival_wants := false
var knockout := false # no finish line: the last one driving wins
var verdict := "" # "", WIN, LOSE or ALONE
var my_ready := false
var rival_ready := false
var pack := false # this race is open to more than two
var slot := 0 # my number
var place := 0 # 1 to 5 once it is decided
var people := {} # number -> {id, car}
var rivals := {} # number -> where they are. Nobody is in here until their first position arrives.
var rival: Dictionary: # the one closest to you, and with two players simply the other one
	get:
		return _closest()
	set(v):
		rivals.clear()
		if not v.is_empty():
			rivals[1 - slot] = v
var track: Array = []
var parked: Array = [] # my cars that neither player can see right now

var _hello_seen := false
var _meet := 0.0
var _uptime := 0.0
var _best_trip := 9.0
var _ping_timer := 0.0
var _silence := 0.0
var _send_timer := 0.0
var _seq := 0
var _next_car := 0
var _track_i := 0
var _touch_cd := 0.0
var _shoved_cd := 0.0
var _my_shove_age := 99.0
var _shoved_who := 0
var _quiet := {} # number -> seconds since they last said something
var _rtts := {}
var _ready_ones := {}
var _final_music := false
var incoming := {} # a missile on its way to me: when it lands (t), and where it is (x, y)
var outgoing := {} # mine, only to look at

func _init(main: Node) -> void:
	m = main
	my_id = randi() & 0x7fffffff

func racing() -> bool:
	return versus and link != null and link.status == NetLink.Status.OPEN

func connected() -> bool:
	return link != null and link.status == NetLink.Status.OPEN and _hello_seen

func relay_url() -> String:
	var env := OS.get_environment("RR_RELAY")
	if env != "":
		return "" if env == "off" else env
	return "wss://" + SITE + "/relay" if ONLINE_READY else ""

# Browsers cannot look for games on the Wi-Fi, so there only the relay works.
func has_wifi() -> bool:
	return not (OS.has_feature("web") or OS.get_environment("RR_NO_WIFI") != "")

func available() -> bool:
	return has_wifi() or relay_url() != ""

func car_index() -> int:
	return 0 if m.car_id == "volt_hatch" else 1

static func nick(id: int, car: int) -> String:
	return "%s %d" % ["VOLT" if car == 0 else "PONY", 10 + id % 90]

# ─── LOBBY ────────────────────────────────────────────────────────────────────

func open_lobby() -> void:
	leave()
	m.state = m.State.LOBBY
	if not available():
		m.state = m.State.TITLE
	elif relay_url() == "":
		_open_wifi()
	elif not has_wifi():
		_open_watch()
	else:
		phase = Phase.CHOOSE

func _open_wifi() -> void:
	var lan := NetLan.new()
	lan.open(my_id, car_index(), PROTOCOL, NetLan.GAME_PORT, NetLan.FIND_PORT, lan_targets)
	link = lan
	phase = Phase.WIFI

# The online menu: a quiet line that tells how many people are looking for a race.
func _open_watch() -> void:
	_hang_up()
	var relay := NetRelay.new()
	relay.open_any(relay_url(), PROTOCOL)
	link = relay
	phase = Phase.ONLINE

func _seek_anyone() -> void:
	if not (link is NetRelay and (link as NetRelay).anyone and link.status == NetLink.Status.WAITING):
		_open_watch()
	(link as NetRelay).seek()
	phase = Phase.SEEK

# In a room with a code, before the first word from your friend.
func away() -> bool:
	return phase == Phase.MEET and not _hello_seen and link is NetRelay and not (link as NetRelay).anyone

# ─── A LINK TO SHARE ──────────────────────────────────────────────────────────

# The invite page: who invites you, race now, or get the app. Its button opens the game with the code.
func share_url() -> String:
	if not link is NetRelay or not NetRelay.valid_code((link as NetRelay).code):
		return ""
	return "https://%s/race#%s-%s" % [SITE.get_base_dir(), (link as NetRelay).code, nick(my_id, car_index()).replace(" ", "-")]

# The phone's own share sheet where there is one, else the link is copied.
func share() -> void:
	var url := share_url()
	if url == "":
		return
	Share.send("Race me in Road Rager:", url, "Race a friend")
	notice = "LINK COPIED"

# The code in the address of the page, once: a reload goes to the menu.
static func code_in_address() -> String:
	if not OS.has_feature("web"):
		return ""
	return str(JavaScriptBridge.eval("(function(){try{var c=location.hash.slice(1).toUpperCase();if(c)history.replaceState(null,'',location.pathname+location.search);return c}catch(e){return ''}})()", true)).left(8)

# Someone opened the link: straight into the room.
func join_link(code: String) -> bool:
	code = code.to_upper()
	if not NetRelay.valid_code(code) or relay_url() == "":
		return false
	leave()
	m.state = m.State.LOBBY
	_open_online(code)
	return true

# A race for up to five on this Wi-Fi: open one, or join one that is open.
func _open_pack(at := {}) -> void:
	_hang_up()
	var p := NetPack.new()
	if at.is_empty():
		p.open(my_id, car_index(), PROTOCOL)
	else:
		p.join(my_id, car_index(), PROTOCOL, str(at["ip"]), int(at["port"]))
	enter_pack(p)

# Also used by the tests, with a pretend link.
func enter_pack(with: NetLink) -> void:
	link = with
	phase = Phase.PACK
	my_ready = true
	_hello_seen = false
	_quiet.clear()
	_rtts.clear()
	_ready_ones.clear()

func _hang_up() -> void:
	if link != null:
		link.close()
	link = null

func _open_online(code := "") -> void:
	_hang_up()
	var relay := NetRelay.new()
	relay.introduce(my_id, car_index(), PROTOCOL)
	relay.open(relay_url(), code)
	link = relay
	phase = Phase.CODE

# A room for up to five, with a code and a link to share.
func _open_room() -> void:
	_hang_up()
	var relay := NetRelay.new()
	relay.introduce(my_id, car_index(), PROTOCOL)
	relay.open_room(relay_url())
	enter_pack(relay)

func tap(id: String) -> void:
	notice = ""
	if id == "vs_mode":
		want_knockout = not want_knockout
	elif id == "vs_wifi":
		_open_wifi()
	elif id == "vs_online":
		_open_watch()
	elif id == "vs_any":
		_seek_anyone()
	elif id == "vs_new":
		_open_online()
	elif id == "vs_type":
		_hang_up()
		typed = ""
		phase = Phase.TYPE
	elif id == "vs_share":
		share()
	elif id == "vs_del":
		typed = typed.left(-1)
	elif id.begins_with("vs_key_") and typed.length() < 4:
		typed += id.substr(7, 1)
		if typed.length() == 4:
			_open_online(typed)
	elif id == "vs_room":
		_open_room()
	elif id == "vs_pack":
		_open_pack()
	elif id.begins_with("vs_pack_") and link is NetLan:
		var at: Dictionary = (link as NetLan).packs.get(int(id.substr(8)), {})
		if not at.is_empty():
			_open_pack(at)
	elif id == "vs_go" and phase == Phase.PACK and link != null and link.is_host and link.call("ready"):
		_send_start()
	elif id.begins_with("vs_join_") and link is NetLan:
		(link as NetLan).join(int(id.substr(8)))
	m.sfx.play_tick()

# Hangs up and forgets everything. Safe to call at any time.
func leave() -> void:
	if link != null:
		if link.status == NetLink.Status.OPEN:
			_send_small(Msg.BYE)
			link.poll(0.0)
		link.close()
	link = null
	phase = Phase.OFF
	notice = ""
	versus = false
	knockout = false
	rival_wants = false
	_hello_seen = false
	my_ready = false
	rival_ready = false
	pack = false
	slot = 0
	rivals.clear()
	people.clear()
	parked.clear()

# Used by the lobby once a link opens, and by the tests with a pretend link.
func meet(with: NetLink) -> void:
	link = with
	phase = Phase.MEET
	_meet = 0.0
	_silence = 0.0
	_hello_seen = false
	my_ready = true
	rival_ready = true
	_hello()

func again() -> void:
	if connected() and verdict != "":
		my_ready = true
		_send_small(Msg.READY)

# ─── EVERY FRAME ──────────────────────────────────────────────────────────────

func poll(delta: float) -> void:
	_uptime += delta
	if versus:
		clock += delta
	if link == null:
		return
	link.poll(delta)
	if phase != Phase.MEET and phase != Phase.RACE and phase != Phase.PACK and link.status == NetLink.Status.OPEN:
		if link.is_pack: # the code was for a room for five
			enter_pack(link)
		else:
			meet(link)
	for one: Array in link.take_all():
		if link == null:
			return
		if int(one[0]) in link.others(): # not from someone who just left
			_receive(one[1], int(one[0]))
	if link == null:
		return
	for who in link.gone():
		_left(who)
		if link == null:
			return
	if link.status == NetLink.Status.CLOSED:
		_lost(link.problem)
		return
	if link.status != NetLink.Status.OPEN:
		return

	_silence += minf(delta, 1.0)
	if link.is_pack:
		_silence = 0.0
		for who in link.others():
			_quiet[who] = float(_quiet.get(who, 0.0)) + minf(delta, 1.0)
			if float(_quiet[who]) > (SILENCE_LIMIT if versus else FRIEND_LIMIT):
				link.drop(who)
	if _silence > (FRIEND_LIMIT if away() else SILENCE_LIMIT):
		_lost("")
		return
	_ping_timer -= delta
	if _ping_timer <= 0.0:
		_ping_timer = 0.25 if phase == Phase.MEET else 0.5
		var b := _msg(Msg.PING)
		b.put_u32(int(_uptime * 1000.0) & 0xffffffff)
		link.send(b.data_array, false)

	if phase == Phase.MEET and _hello_seen:
		_meet += delta
	if link.is_host and _hello_seen and my_ready and _others_ready() and (phase == Phase.RACE or _meet >= MEET_TIME):
		_send_start()
	if versus:
		_fly_missiles(delta)
		_send_timer -= delta
		if _send_timer <= 0.0:
			_send_timer = SEND_EVERY
			_send_state()
		_judge()

func _others_ready() -> bool:
	if not link.is_pack:
		return rival_ready
	return link.others().all(func(who): return _ready_ones.has(who))

# One of several left. The rest race on.
func _left(who: int) -> void:
	_ready_ones.erase(who)
	_quiet.erase(who)
	if not versus:
		return
	_learn_names()
	for tc in m.traffic:
		if int(tc.get("net_from", -1)) == who:
			tc["mirror"] = false
	if not outgoing.is_empty() and int(outgoing["who"]) == who:
		outgoing = {}
	if rivals.has(who) and float(rivals[who]["finish"]) <= 0.0:
		rivals.erase(who)
	if link.others().is_empty():
		_lost("")
	elif m.state != m.State.WIN:
		_banner("%s LEFT" % name_of(who), "KEEP GOING")
	_judge()

func _learn_names() -> void:
	var roster: Dictionary = link.get("roster") if link != null and link.is_pack else {}
	for who: int in roster:
		people[who] = {"id": roster[who]["id"], "car": roster[who]["car"]}

func name_of(who: int) -> String:
	return nick(int(people[who]["id"]), int(people[who]["car"])) if people.has(who) else "FRIEND"

func _lost(why: String) -> void:
	var online := link is NetRelay
	link.close()
	link = null
	_hello_seen = false
	if versus:
		for tc in m.traffic:
			tc["mirror"] = false
		for tc in parked:
			tc["mirror"] = false
		if m.state != m.State.WIN:
			_banner("FRIEND LEFT", "KEEP GOING")
		for who in rivals.keys(): # in a pack, those who finished keep their place
			if not pack or float(rivals[who]["finish"]) <= 0.0:
				rivals.erase(who)
		incoming = {}
		outgoing = {}
		parked.clear()
		_judge()
	else:
		var alone := phase == Phase.ONLINE or phase == Phase.SEEK
		notice = why if why != "" else "TRY AGAIN" if alone else "FRIEND LEFT"
		if phase == Phase.PACK and not online:
			_open_wifi()
			return
		phase = Phase.WIFI if relay_url() == "" else Phase.ONLINE if alone or not has_wifi() else Phase.CHOOSE
		if phase == Phase.WIFI:
			_open_wifi()

func _banner(text: String, sub: String) -> void:
	m.takedown_banner_text = text
	m.takedown_banner_sub = sub
	m.takedown_banner_timer = 1.6

# ─── THE RACE ─────────────────────────────────────────────────────────────────

func _send_start() -> void:
	var race_seed := randi() & 0x7fffffff
	var last_one: bool = want_knockout or (rival_wants and not link.is_pack)
	for who in link.others():
		var b := _msg(Msg.START)
		b.put_u32(race_seed)
		b.put_float(clampf(GO_DELAY - float(_rtts.get(who, 0.1)) * 0.5, 0.6, GO_DELAY))
		b.put_u8(1 if last_one else 0)
		link.send_to(who, b.data_array)
	begin(race_seed, GO_DELAY, last_one)

func begin(race_seed: int, delay: float, last_one := false) -> void:
	pack = link.is_pack
	slot = link.me()
	if pack:
		link.call("lock")
		_hello_seen = true
		people.clear()
		_learn_names()
	m._start_run(race_seed * 2 + slot, true) # own traffic differs, the road does not
	versus = true
	knockout = last_one
	if knockout:
		m.start_knockout()
	phase = Phase.RACE
	clock = -delay
	my_finish = 0.0
	verdict = ""
	place = 0
	my_ready = false
	rival_ready = false
	_ready_ones.clear()
	rivals.clear()
	parked.clear()
	_touch_cd = 0.0
	_shoved_cd = 0.0
	_my_shove_age = 99.0
	_final_music = false
	incoming = {}
	outgoing = {}
	_next_car = (floori(_next_car / 8.0) + 1) * 8 + slot # everyone counts in their own numbers
	_build_track(race_seed)
	m.player_x = [m._lane_center(1), m._lane_center(2), m._lane_center(0), m._lane_center(3), (m._lane_center(1) + m._lane_center(2)) * 0.5][clampi(slot, 0, 4)]
	m.prev_play_state = m.State.PLAYING
	m.state = m.State.COUNTDOWN
	m.countdown_timer = delay
	m.sfx.play_tick()

func _build_track(race_seed: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = race_seed
	track.clear()
	_track_i = 0
	var length := LONG_ROAD if knockout else GameData.STAGE_COAST_DISTANCE
	var at := 260.0
	while at < length:
		var kind := "oil" if r.randf() < 0.7 else "pothole"
		track.append({"at": at, "kind": kind, "x": m._lane_center(r.randi_range(0, 3)) + r.randf_range(-10.0, 10.0), "seed": r.randf_range(0.0, TAU)})
		at += r.randf_range(230.0, 340.0) * (1.0 - 0.45 * _worn(at))
	at = 330.0
	while at < length:
		track.append({"at": at, "kind": "energy", "x": m._lane_center(r.randi_range(0, 3)), "seed": 0.0})
		at += r.randf_range(300.0, 400.0) * (1.0 + 0.8 * _worn(at))
	var share := 0.2
	while share * GameData.STAGE_COAST_DISTANCE < length and share < (1.2 if knockout else 0.9): # nothing mends you after 9 km
		track.append({"at": share * GameData.STAGE_COAST_DISTANCE, "kind": "view" if r.randf() < 0.5 else "repair", "x": m._lane_center(r.randi_range(0, 3)), "seed": 0.0})
		share += 0.16
	at = r.randf_range(650.0, 900.0)
	while at < length - 500.0:
		track.append({"at": at, "kind": "weapon", "x": m._lane_center(r.randi_range(0, 3)), "seed": 0.0})
		at += r.randf_range(950.0, 1350.0)
	track.sort_custom(func(a, b): return a["at"] < b["at"])

# A knockout gets harder the further you are: 0 at the start, 1 after 9 km.
func _worn(at: float) -> float:
	return clampf(at / 9000.0, 0.0, 1.0) if knockout else 0.0

func road_y(at: float) -> float:
	return m.player_y - (at - m.distance - m.roll_dist) * PX

func road_at(y: float) -> float:
	return m.distance + m.roll_dist + (m.player_y - y) / PX

# How far along the road the other car is right now, allowing for the trip its packet made.
func at_of(r: Dictionary) -> float:
	return float(r["d"]) + float(r["speed"]) * m.M_SPEED * clampf(clock - float(r["t"]), 0.0, 1.0)

func rival_at() -> float:
	return at_of(rival)

func _closest() -> Dictionary:
	if rivals.size() < 2:
		return {} if rivals.is_empty() else rivals.values()[0]
	var best := {}
	var near := INF
	for r: Dictionary in rivals.values():
		var off := absf(at_of(r) - float(m.distance)) + (1000000.0 if float(r["finish"]) > 0.0 else 0.0)
		if off < near:
			near = off
			best = r
	return best

# How far the first one is ahead of me. Below zero when that is me.
func _behind_first() -> float:
	var gap := -INF
	for r: Dictionary in rivals.values():
		gap = maxf(gap, at_of(r) - float(m.distance))
	return 0.0 if rivals.is_empty() else gap

func _is_ahead(who: int) -> bool:
	var gap := at_of(rivals[who]) - float(m.distance)
	return gap > 0.0 or (gap == 0.0 and who < slot)

# My place at this moment.
func place_now() -> int:
	if place > 0:
		return place
	var p := 1
	for who: int in rivals:
		var done := float(rivals[who]["finish"]) > 0.0
		p += 1 if (done != knockout if done else _is_ahead(who)) else 0
	return p

func top_speed() -> float:
	return float(TOP_SPEED[m._current_car()["team"]]) + clampf((_behind_first() - 8.0) * 0.16, 0.0, CATCH_UP)

# Replaces the solo spawners. Same feel, but only one of us fills any stretch of road.
func update_spawners(delta: float) -> void:
	var progress := lerpf(0.1, 1.3, _worn(m.distance)) if knockout else clampf(m.distance / GameData.STAGE_COAST_DISTANCE, 0.0, 1.0)
	var wb: Rect2 = m._world_bounds()
	if progress >= 0.8 and not _final_music and not knockout:
		_final_music = true
		m.sfx.set_music(m.SoundFX.MusicMode.BOSS_FIGHT)

	var ahead := road_at(minf(m.SPAWN_TOP_Y, wb.position.y - 60.0))
	while _track_i < track.size() and float(track[_track_i]["at"]) <= ahead:
		_place(track[_track_i])
		_track_i += 1
	if m.energy < 14.0 and _worn(m.distance) < 0.6 and m.pickups.is_empty() and m.distance - m.last_pickup_dist > 360.0:
		m.last_pickup_dist = m.distance
		m._spawn_pickup("energy")

	if m.distance >= m.next_emergency_dist:
		m.next_emergency_dist = m.distance + m.fx_rng.randf_range(1550.0, 2050.0)
		m._spawn_emergency_scene()

	var gap := _behind_first()
	var max_cars := 3 if progress < 0.45 else (4 if progress < 1.0 else 5)
	m.spawn_timer -= delta * m.PACE
	if m.spawn_timer <= 0.0 and m.traffic.size() < max_cars:
		if not rivals.keys().any(func(who): return _is_ahead(who) and _sees(rivals[who], ahead)):
			_spawn(progress, false)
			m.spawn_timer = lerpf(1.95, 1.18, progress) + m.rng.randf_range(0.0, 0.35)
		else:
			m.spawn_timer = 0.3
	if m.speed < 158.0:
		m.rear_spawn_timer -= delta * m.PACE
		if m.rear_spawn_timer <= 0.0 and m.traffic.size() < max_cars + 1:
			var back := road_at(wb.end.y + 75.0)
			if not rivals.keys().any(func(who): return not _is_ahead(who) and _sees(rivals[who], back)):
				_spawn(progress, true)
			m.rear_spawn_timer = m.rng.randf_range(2.3, 3.2)
	else:
		m.rear_spawn_timer = minf(m.rear_spawn_timer, 1.3)

	# A little nitro for whoever is behind, see also top_speed()
	if gap > 40.0:
		m.boost = minf(100.0, m.boost + 5.0 * delta)

func _place(t: Dictionary) -> void:
	var kind := str(t["kind"])
	var y := road_y(float(t["at"]))
	if kind == "oil" or kind == "pothole":
		m.hazards.append({"kind": kind, "x": t["x"], "y": y, "r": 24.0 if kind == "oil" else 19.0, "seed": t["seed"]})
	else:
		m.pickups.append({"kind": kind, "x": t["x"], "y": y, "is_ev": m._is_ev(), "w": 46.0, "h": 52.0, "pulse": 0.0})

func _sees(r: Dictionary, at: float) -> bool:
	var rel := at - at_of(r)
	return rel > -80.0 and rel < 145.0

# Is this spot between these distances from any of the others? Gives their number, or -1.
func _who_near(at: float, back: float, front: float, driving := false) -> int:
	for who: int in rivals:
		var rel := at - at_of(rivals[who])
		if rel > back and rel < front and not (driving and float(rivals[who]["finish"]) > 0.0):
			return who
	return -1

func _spawn(progress: float, from_rear: bool) -> void:
	var before: int = m.traffic.size()
	m._spawn_traffic_car(progress, from_rear)
	if m.traffic.size() > before:
		m.traffic[-1].merge({"id": _next_car, "own": 0, "mirror": false}, true)
		_next_car += 8

# I hit it, so I drive it from now on.
func claim(tc: Dictionary) -> void:
	if bool(tc.get("mirror", false)):
		tc["mirror"] = false
		tc["own"] = mini(255, int(tc["own"]) + 1)
		tc["can_shift"] = false

func move_mirror(tc: Dictionary, delta: float) -> void:
	var age := clampf(clock - float(tc["net_t"]), 0.0, 1.0)
	var want_y := road_y(float(tc["net_at"]) + float(tc["spd"]) * m.M_SPEED * age)
	var want_x := clampf(float(tc["net_x"]) + float(tc["vx"]) * age, m.ROAD_LEFT, m.ROAD_RIGHT)
	var pull := minf(1.0, 10.0 * delta)
	tc["y"] = lerpf(float(tc["y"]) + (float(m.speed) - float(tc["spd"])) * m.PX_SPEED * delta, want_y, pull)
	tc["x"] = lerpf(float(tc["x"]), want_x, pull)
	tc["hit_cd"] = maxf(0.0, float(tc["hit_cd"]) - delta)

# One of my cars left my view. Keep it for the other player if they may still meet it.
func left_view(tc: Dictionary) -> void:
	if not racing() or rivals.is_empty() or bool(tc.get("mirror", false)) or bool(tc["wrecked"]) or not tc.has("id"):
		return
	var at := road_at(float(tc["y"]))
	if _who_near(at, -90.0, 400.0) >= 0 and parked.size() < 6:
		tc["at"] = at
		tc["enraged"] = false
		parked.append(tc)

func _update_parked(delta: float) -> void:
	for i in range(parked.size() - 1, -1, -1):
		var tc: Dictionary = parked[i]
		tc["at"] = float(tc["at"]) + float(tc["spd"]) * m.M_SPEED * delta
		var at := float(tc["at"])
		var who := _who_near(at, -60.0, 150.0, pack)
		if who >= 0:
			_give(tc, at, who)
			parked.remove_at(i)
		elif _who_near(at, -90.0, 500.0) < 0:
			parked.remove_at(i)

func _give(tc: Dictionary, at: float, who: int) -> void:
	tc["own"] = mini(255, int(tc["own"]) + 1)
	var b := _msg(Msg.GIVE)
	_put_car(b, tc, at)
	link.send_to(who, b.data_array)

# I stopped racing for a moment (pause or finish): hand over the cars the other player can see.
func shed_traffic() -> void:
	if not racing() or rivals.is_empty():
		return
	for i in range(m.traffic.size() - 1, -1, -1):
		var tc: Dictionary = m.traffic[i]
		if not tc.has("id") or bool(tc["mirror"]) or bool(tc["wrecked"]):
			continue
		var at := road_at(float(tc["y"]))
		var who := _who_near(at, -60.0, 150.0, pack)
		if who >= 0:
			tc["enraged"] = false
			_give(tc, at, who)
			m.traffic.remove_at(i)

# The other car: smooth movement, contact and drafting. Called once per physics step.
func step(delta: float) -> void:
	_touch_cd = maxf(0.0, _touch_cd - delta)
	_shoved_cd = maxf(0.0, _shoved_cd - delta)
	_my_shove_age += delta
	_update_parked(delta)
	for who: int in rivals:
		_glide(rivals[who], delta)
	for who: int in rivals:
		if m.state != m.State.PLAYING or _touch_cd > 0.0 or m.invuln_timer > 0.0:
			return
		_touch(who)

# Two cars side by side, or nose to tail.
func _touch(who: int) -> void:
	var r: Dictionary = rivals[who]
	if bool(r["wrecked"]) or bool(r["safe"]) or float(r["finish"]) > 0.0:
		return
	var dx: float = float(r["sx"]) - m.player_x
	var dy: float = float(r["sy"]) - m.player_y
	var hw: float = m.PLAYER_W * 0.92
	if absf(dx) >= hw or absf(dy) >= m.PLAYER_H * 0.92:
		return
	_touch_cd = 0.45
	var dir := signf(dx)
	if dir == 0.0:
		dir = 1.0 if slot < who else -1.0
	var mid := (float(r["sx"]) + float(m.player_x)) * 0.5
	m._emit_sparks(mid, m.player_y + dy * 0.5, 12, Color("#fde047"))
	m.sfx.play_shunt()
	m.shake = maxf(m.shake, 6.0)
	Input.vibrate_handheld(45)
	if m.boosting:
		_shove(dir, 2, who)
		m.player_vx = -dir * 95.0
	elif absf(m.player_vx) > 155.0 and signf(m.player_vx) == dir:
		_shove(dir, 1, who)
		m.player_vx = -dir * 140.0
		m.boost = minf(100.0, m.boost + 18.0)
	else:
		m.player_vx = -dir * 200.0
		if dy < -30.0 and absf(dx) < hw * 0.42:
			m.speed = maxf(82.0, m.speed - 40.0)

func _glide(r: Dictionary, delta: float) -> void:
	var age := clampf(clock - float(r["t"]), 0.0, 0.25)
	var pull := minf(1.0, 12.0 * delta)
	var want_y := road_y(at_of(r))
	var want_x := clampf(float(r["x"]) + float(r["vx"]) * age, m.ROAD_LEFT, m.ROAD_RIGHT)
	if absf(want_y - float(r["sy"])) > 500.0:
		r["sy"] = want_y
	r["sy"] = lerpf(float(r["sy"]) + (float(m.speed) - float(r["speed"])) * m.PX_SPEED * delta, want_y, pull)
	r["sx"] = lerpf(float(r["sx"]), want_x, pull)
	r["spin"] = float(r["spin"]) + 9.0 * delta if bool(r["wrecked"]) else 0.0

func _shove(dir: float, power: int, who: int) -> void:
	_my_shove_age = 0.0
	_shoved_who = who
	if not racing():
		return
	var b := _msg(Msg.SHOVE)
	b.put_8(int(dir))
	b.put_u8(power)
	link.send_to(who, b.data_array)

func _got_shoved(dir: float, power: int, from: int) -> void:
	if m.state != m.State.PLAYING or m.invuln_timer > 0.0 or _shoved_cd > 0.0 or not rivals.has(from) or absf(at_of(rivals[from]) - m.distance) > 40.0:
		return
	_shoved_cd = 0.4
	_touch_cd = 0.45
	m.player_vx = dir * (430.0 if power == 1 else 540.0)
	m._emit_sparks(m.player_x - dir * 18.0, m.player_y, 12, Color("#fde047"))
	m.sfx.play_shunt()
	m._take_damage(0.5 if power == 1 else 1.0)

# ─── THE MISSILE ──────────────────────────────────────────────────────────────
# It goes for the car just ahead of you, so whoever is first cannot carry it. There the crate holds nitro.

func behind() -> bool:
	return _target() >= 0

# The next one ahead of me who is still driving, or -1.
func _target() -> int:
	var best := -1
	var near := INF
	if racing():
		for who: int in rivals:
			var gap := at_of(rivals[who]) - float(m.distance)
			if gap > 4.0 and gap < near and float(rivals[who]["finish"]) <= 0.0:
				near = gap
				best = who
	return best

func open_crate() -> void:
	if behind():
		m.robots.take("missile")
		m.robots.ammo = 1
	else:
		m.boost = minf(100.0, m.boost + 50.0)
		m._add_popup(m.player_x, m.player_y - 60.0, "NITRO", Color("#ffc94d"), false)

func can_fire() -> bool:
	return behind() and outgoing.is_empty() and not bool(rivals[_target()]["wrecked"])

func launch() -> void:
	var who := _target()
	if who < 0:
		return
	var lands := clock + clampf((at_of(rivals[who]) - float(m.distance)) / 90.0, 1.3, 2.6)
	var b := _msg(Msg.MISSILE)
	b.put_float(lands)
	link.send_to(who, b.data_array)
	outgoing = {"who": who, "from": clock, "t": lands, "x": float(m.player_x), "y": float(m.player_y) - 44.0}
	m.sfx.play("missile")

func _got_missile(lands: float, from: int) -> void:
	if not incoming.is_empty() or m.state != m.State.PLAYING:
		_boom(false, from)
		return
	incoming = {"who": from, "t": clampf(lands, clock + 1.0, clock + 3.0), "x": float(m.player_x), "y": m._world_bounds().end.y + 60.0}
	m.sfx.play_horn()
	Input.vibrate_handheld(60)

func _boom(hit: bool, who: int) -> void:
	var b := _msg(Msg.BOOM)
	b.put_u8(1 if hit else 0)
	link.send_to(who, b.data_array)

func _fly_missiles(delta: float) -> void:
	if not outgoing.is_empty():
		var whole := maxf(0.1, float(outgoing["t"]) - float(outgoing["from"]))
		var p := clampf((clock - float(outgoing["from"])) / whole, 0.0, 1.0)
		var up := float(m.player_y) - 44.0
		var goal: float = m._world_bounds().position.y - 80.0
		var to: Dictionary = rivals.get(int(outgoing["who"]), {})
		if not to.is_empty():
			goal = maxf(goal, float(to["sy"]) + 30.0)
			outgoing["x"] = lerpf(float(outgoing["x"]), float(to["sx"]), minf(1.0, 4.0 * delta))
		outgoing["y"] = lerpf(up, goal, p)
		if clock > float(outgoing["t"]) + 1.5: # no answer
			outgoing = {}
	if incoming.is_empty():
		return
	var left := float(incoming["t"]) - clock
	if left > LOCK: # it follows you, then it can no longer turn
		incoming["x"] = lerpf(float(incoming["x"]), float(m.player_x), minf(1.0, 9.0 * delta))
	incoming["y"] = lerpf(float(m.player_y) + 10.0, m._world_bounds().end.y + 60.0, clampf(left / 0.9, 0.0, 1.0))
	if left > 0.0:
		return
	var hit: bool = m.state == m.State.PLAYING and m.invuln_timer <= 0.0 and absf(float(m.player_x) - float(incoming["x"])) < 34.0
	m._emit_sparks(float(incoming["x"]), float(m.player_y), 22, Color("#ff6b4a"))
	m._emit_smoke(float(incoming["x"]), float(m.player_y), 5, 13.0)
	m.sfx.play_crash()
	if hit:
		m.speed = maxf(90.0, float(m.speed) * 0.5)
		m.shake = maxf(m.shake, 10.0)
		m._take_damage(1.0)
	else:
		m._add_popup(m.player_x, m.player_y - 60.0, "DODGED!", Color("#86efac"), false)
		m.boost = minf(100.0, m.boost + 20.0)
	var who := int(incoming["who"])
	incoming = {}
	_boom(hit, who)

func _got_boom(hit: bool, from: int) -> void:
	if outgoing.is_empty() or int(outgoing["who"]) != from:
		return
	if hit and rivals.has(from):
		m._emit_sparks(float(rivals[from]["sx"]), float(rivals[from]["sy"]), 22, Color("#ff6b4a"))
		m._emit_smoke(float(rivals[from]["sx"]), float(rivals[from]["sy"]), 5, 13.0)
		_my_shove_age = 0.0
		_shoved_who = from
		m.score += 500
	outgoing = {}
	_banner("HIT!" if hit else "MISSED", "+500" if hit else "")

func draw_missiles() -> void:
	for one: Dictionary in [incoming, outgoing]:
		if one.is_empty():
			continue
		var at := Vector2(float(one["x"]), float(one["y"]))
		m._on_bend(at.y)
		m.draw_circle(at + Vector2(0.0, 17.0), 6.0, Color("#ffc94d"))
		m.robots._draw_missile(at, 0.0, 1.0)
	m._off_bend()

func draw_warning() -> void:
	if incoming.is_empty() or sin(m.wave_time * 24.0) < -0.3:
		return
	m._say(Vector2(60.0, m._vp().y * 0.5 + 70.0), "MISSILE! SWERVE!", HORIZONTAL_ALIGNMENT_CENTER, 420.0, 26, Color("#ff6b4a"), true)

func drafting() -> bool:
	for r: Dictionary in rivals.values():
		var dy: float = m.player_y - float(r["sy"])
		if not bool(r["wrecked"]) and absf(float(r["sx"]) - m.player_x) < 30.0 and dy > 54.0 and dy < 170.0:
			return true
	return false

# Wrecks and empty tanks cost time, not the race.
func respawn() -> void:
	m.state = m.State.PLAYING
	m.hearts = 3.0
	m.energy = maxf(m.energy, 45.0)
	m.speed = 90.0
	m.player_vx = 0.0
	m.player_tilt = 0.0
	m.player_x = m._lane_center(m._nearest_lane(m.player_x))
	m.invuln_timer = 2.0
	m.flat_tire_timer = 0.0
	m.pothole_hits = 0
	m.oil_slip_timer = 0.0
	m.fail_reason = ""
	m.sfx.set_music(m.SoundFX.MusicMode.BOSS_FIGHT if _final_music else m.SoundFX.MusicMode.SCENIC)

# In a knockout there is no second chance.
func out() -> void:
	m._finish_run(false, m.fail_reason)

func finished() -> void:
	my_finish = maxf(0.001, clock)
	shed_traffic()
	if racing():
		_send_state()
	_judge()

# Every game compares the same times, so all agree. In a knockout the time is when you were out.
func _judge() -> void:
	if verdict != "":
		return
	if link != null and link.others().any(func(who): return not rivals.has(who)):
		return # not everyone has said where they are
	if my_finish <= 0.0:
		# Still driving while all the others are out. If I am crashing right now, wait: I was out later, so I win anyway.
		if knockout and not rivals.is_empty() and m.state != m.State.DYING and rivals.values().all(func(r): return float(r["finish"]) > 0.0 and clock > float(r["finish"])):
			_decide("WIN")
			m._finish_run(true)
		return
	if rivals.is_empty():
		if link == null:
			_decide("ALONE")
		return
	var p := 1
	for who: int in rivals:
		var theirs := float(rivals[who]["finish"])
		if theirs == my_finish:
			p += 1 if who < slot else 0
		elif theirs > 0.0:
			p += 1 if (theirs < my_finish) != knockout else 0
		elif float(rivals[who]["t"]) > my_finish: # still driving
			p += 1 if knockout else 0
		else:
			return
	_decide("WIN" if p == 1 else "LOSE", p)

func _decide(what: String, p := 1) -> void:
	verdict = what
	place = p
	m.stars[1] = verdict == "WIN"
	if verdict != "ALONE":
		m.save.data["duels"] = int(m.save.data["duels"]) + 1
		if verdict == "WIN":
			m.save.data["duel_wins"] = int(m.save.data["duel_wins"]) + 1
		m.save.save_data()
	if verdict == "LOSE":
		m.sfx.play_star()
	else:
		m.sfx.play_win()

# ─── PACKETS ──────────────────────────────────────────────────────────────────

func _msg(kind: int) -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.put_u8(kind)
	return b

func _send_small(kind: int) -> void:
	if link != null:
		link.send(_msg(kind).data_array)

func _hello() -> void:
	var b := _msg(Msg.HELLO)
	b.put_u8(PROTOCOL)
	b.put_u32(my_id)
	b.put_u8(car_index())
	b.put_u8(1 if want_knockout else 0)
	link.send(b.data_array)

func _send_state() -> void:
	_seq += 1
	var b := _msg(Msg.STATE)
	var halted: bool = m.state == m.State.PAUSED or m.state == m.State.COUNTDOWN or m.state == m.State.WIN or m.state == m.State.EMPTY
	b.put_u32(_seq)
	b.put_float(clock)
	b.put_float(m.distance)
	b.put_float(m.player_x)
	b.put_float(0.0 if halted else m.speed)
	b.put_float(0.0 if halted else m.player_vx)
	var wreck: bool = m.state == m.State.DYING and m.dying_is_wreck
	b.put_u8((1 if m.boosting else 0) | (2 if m.braking_visual or halted else 0) | (4 if wreck else 0) | (8 if m.invuln_timer > 0.0 or halted else 0))
	b.put_u8(int(clampf(m.hearts, 0.0, 5.0) * 40.0))
	b.put_float(my_finish)
	var cars: Array = []
	if not halted and not rivals.is_empty():
		for tc in m.traffic:
			if tc.has("id") and not bool(tc["mirror"]) and cars.size() < MAX_CARS:
				if _who_near(road_at(float(tc["y"])), -95.0, 190.0) >= 0:
					cars.append(tc)
	b.put_u8(cars.size())
	for tc in cars:
		_put_car(b, tc, road_at(float(tc["y"])))
	link.send(b.data_array, false)

func _put_car(b: StreamPeerBuffer, tc: Dictionary, at: float) -> void:
	var loose: bool = bool(tc["wrecked"]) or float(tc["shunted_timer"]) > 0.0
	b.put_u32(int(tc["id"]))
	b.put_u8(int(tc["own"]))
	b.put_float(at)
	b.put_float(float(tc["x"]))
	b.put_float(float(tc["vx"]) if loose else 0.0)
	b.put_float(minf(float(tc["spd"]), float(m.speed) - 340.0 / m.PX_SPEED) if bool(tc["wrecked"]) else float(tc["spd"]))
	b.put_float(float(tc["spin"]))
	b.put_float(float(tc["target_x"]))
	b.put_u8(int(tc["arch"]))
	b.put_u8((1 if tc["wrecked"] else 0) | (2 if tc["hothead"] else 0) | (4 if tc["enraged"] else 0) | (8 if float(tc["brake_flash"]) > 0.0 else 0) | (16 if tc["fsd"] else 0))
	b.put_u8(clampi(int(tc["hp"]), 0, 9))

# Returns an empty dictionary for anything that could not be a real car.
func _get_car(b: StreamPeerBuffer) -> Dictionary:
	var c := {"id": b.get_u32(), "own": b.get_u8(), "at": b.get_float(), "x": b.get_float(), "vx": b.get_float(), "spd": b.get_float(), "spin": b.get_float(), "target_x": b.get_float(), "arch": b.get_u8(), "flags": b.get_u8(), "hp": b.get_u8()}
	if not (_sane(c["at"], -500.0, LONG_ROAD + 20000.0) and _sane(c["x"], 0.0, 540.0) and _sane(c["vx"], -900.0, 900.0) and _sane(c["spd"], -200.0, 600.0) and _sane(c["spin"], -1000.0, 1000.0) and _sane(c["target_x"], 0.0, 540.0)):
		return {}
	if int(c["arch"]) >= GameData.TRAFFIC_ARCHETYPES.size() or int(c["hp"]) > 9:
		return {}
	return c

static func _sane(v: float, low: float, high: float) -> bool:
	return is_finite(v) and v >= low and v <= high

func _receive(bytes: PackedByteArray, from: int) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var kind := b.get_u8()
	var size := bytes.size()
	if kind == Msg.HELLO and size >= 2 and not link.is_pack:
		if b.get_u8() != PROTOCOL or size != 8:
			_lost("UPDATE BOTH GAMES")
			return
		rival_id = b.get_u32()
		rival_car = clampi(b.get_u8(), 0, 1)
		rival_wants = b.get_u8() == 1
		people = {from: {"id": rival_id, "car": rival_car}}
		_hello_seen = true
	elif not _hello_seen and not link.is_pack:
		return
	elif kind == Msg.START and size == 10 and not link.is_host and my_ready and from < link.me():
		var race_seed := b.get_u32() & 0x7fffffff
		var delay := b.get_float()
		if _sane(delay, 0.0, 5.0):
			begin(race_seed, maxf(0.3, delay), b.get_u8() == 1)
	elif kind == Msg.STATE and size >= STATE_BYTES and versus:
		_got_state(b, size, from)
	elif kind == Msg.SHOVE and size == 3 and versus:
		var dir := b.get_8()
		var power := b.get_u8()
		if absi(dir) == 1 and (power == 1 or power == 2):
			_got_shoved(float(dir), power, from)
	elif kind == Msg.GIVE and size == 1 + CAR_BYTES and versus:
		var c := _get_car(b)
		if not c.is_empty():
			_got_given(c, from)
	elif kind == Msg.MISSILE and size == 5 and versus:
		var lands := b.get_float()
		if _sane(lands, 0.0, 100000.0) and racing():
			_got_missile(lands, from)
	elif kind == Msg.BOOM and size == 2 and versus:
		_got_boom(b.get_u8() == 1, from)
	elif kind == Msg.READY and size == 1:
		rival_ready = true
		_ready_ones[from] = true
	elif kind == Msg.PING and size == 5:
		var stamp := b.get_u32()
		var p := _msg(Msg.PONG)
		p.put_u32(stamp)
		p.put_float(clock)
		link.send_to(from, p.data_array, false)
	elif kind == Msg.PONG and size == 9:
		var trip := float((int(_uptime * 1000.0) & 0xffffffff) - b.get_u32()) / 1000.0
		if _sane(trip, 0.0, 3.0):
			_rtts[from] = lerpf(float(_rtts.get(from, 0.1)), trip, 0.4)
			if from == link.others().min():
				_tune_clock(b.get_float(), trip)
	elif kind == Msg.BYE and size == 1:
		if link.is_pack:
			link.drop(from)
		else:
			_lost("")
		return
	else:
		return
	_silence = 0.0
	_quiet[from] = 0.0

# The guest nudges its clock towards the host's, trusting only the quickest round trips.
func _tune_clock(theirs: float, trip: float) -> void:
	_best_trip = minf(_best_trip * 1.03, trip)
	if link.is_host or not versus or my_finish > 0.0 or trip > _best_trip * 1.25 + 0.01 or not _sane(theirs, 0.0, 100000.0):
		return
	if clock > 0.0 and rivals.values().all(func(r): return float(r["finish"]) <= 0.0):
		clock += clampf(theirs + trip * 0.5 - clock, -0.05, 0.05)

func _got_state(b: StreamPeerBuffer, size: int, from: int) -> void:
	var seq := b.get_u32()
	var t := b.get_float()
	var d := b.get_float()
	var x := b.get_float()
	var spd := b.get_float()
	var vx := b.get_float()
	var flags := b.get_u8()
	var hearts := float(b.get_u8()) / 40.0
	var fin := b.get_float()
	var count := b.get_u8()
	if count > MAX_CARS or size != STATE_BYTES + count * CAR_BYTES:
		return
	if not (_sane(t, -10.0, 100000.0) and _sane(d, 0.0, LONG_ROAD + 9000.0) and _sane(x, 0.0, 540.0) and _sane(spd, 0.0, 600.0) and _sane(vx, -900.0, 900.0) and _sane(fin, 0.0, 100000.0)):
		return
	if rivals.has(from) and seq <= int(rivals[from]["seq"]):
		return # arrived late
	if absf(t - clock) > 30.0:
		return # left over from the race before
	var wrecked := flags & 4 != 0
	if not rivals.has(from):
		_learn_names()
		rivals[from] = {"who": from, "sx": x, "sy": road_y(d), "spin": 0.0, "wrecked": false, "finish": 0.0}
	var r: Dictionary = rivals[from]
	if wrecked and not bool(r["wrecked"]) and _my_shove_age < 3.0 and _shoved_who == from and m.state == m.State.PLAYING:
		_banner("RIVAL KO!", "+1000")
		m.takedowns += 1
		m.score += 1000
		m.boost = 100.0
		m.sfx.play_takedown()
	if wrecked and not bool(r["wrecked"]):
		m._emit_sparks(float(r["sx"]), float(r["sy"]), 24, Color("#f97316"))
		m._emit_smoke(float(r["sx"]), float(r["sy"]), 6, 14.0)
	r.merge({"seq": seq, "t": t, "d": d, "x": x, "speed": spd, "vx": vx, "boost": flags & 1 != 0, "brake": flags & 2 != 0, "wrecked": wrecked, "safe": flags & 8 != 0, "hearts": hearts}, true)
	if fin > 0.0 and float(r["finish"]) <= 0.0:
		r["finish"] = fin

	var listed := {}
	for i in count:
		var c := _get_car(b)
		if not c.is_empty():
			listed[int(c["id"])] = true
			_got_car(c, t, from)
	for i in range(m.traffic.size() - 1, -1, -1):
		if bool(m.traffic[i].get("mirror", false)) and int(m.traffic[i].get("net_from", from)) == from and not listed.has(int(m.traffic[i]["id"])):
			m.traffic.remove_at(i)

func _find_car(id: int) -> Dictionary:
	for tc in m.traffic:
		if int(tc.get("id", -1)) == id:
			return tc
	return {}

func _got_car(c: Dictionary, t: float, from: int) -> void:
	var tc := _find_car(int(c["id"]))
	if tc.is_empty():
		var y := road_y(float(c["at"]))
		var wb: Rect2 = m._world_bounds()
		if y < wb.position.y - 200.0 or y > wb.end.y + 140.0 or m.traffic.size() >= 12:
			return
		tc = _make_car(c)
		tc["y"] = y
		m.traffic.append(tc)
	elif not bool(tc["mirror"]) or int(tc.get("net_from", from)) != from:
		# Two of us think they drive it: the newer claim wins, and the lower number wins a tie.
		var owner := int(tc["net_from"]) if bool(tc["mirror"]) else slot
		if int(c["own"]) < int(tc["own"]) or (int(c["own"]) == int(tc["own"]) and owner < from):
			return
	if int(c["flags"]) & 1 and not bool(tc["wrecked"]):
		m._emit_sparks(float(tc["x"]), float(tc["y"]), 14, Color("#fde047"))
	_copy_car(tc, c)
	tc["mirror"] = true
	tc["net_t"] = t
	tc["net_from"] = from

func _got_given(c: Dictionary, _from: int) -> void:
	var tc := _find_car(int(c["id"]))
	if tc.is_empty():
		if m.traffic.size() >= 8 or m.state == m.State.WIN or m.state == m.State.EMPTY:
			return
		tc = _make_car(c)
		tc["y"] = road_y(float(c["at"]))
		m.traffic.append(tc)
	elif not bool(tc["mirror"]) and int(tc["own"]) > int(c["own"]):
		return
	_copy_car(tc, c)
	tc["mirror"] = false

func _copy_car(tc: Dictionary, c: Dictionary) -> void:
	var f := int(c["flags"])
	tc.merge({"own": c["own"], "net_at": c["at"], "net_x": c["x"], "vx": c["vx"], "spd": c["spd"], "spin": c["spin"], "target_x": c["target_x"], "hp": c["hp"],
		"wrecked": f & 1 != 0, "hothead": f & 2 != 0, "enraged": f & 4 != 0, "brake_flash": 0.2 if f & 8 else 0.0, "fsd": f & 16 != 0}, true)

func _make_car(c: Dictionary) -> Dictionary:
	var arch: Dictionary = GameData.TRAFFIC_ARCHETYPES[int(c["arch"])]
	var hot := int(c["flags"]) & 2 != 0
	var tc := {"id": c["id"], "arch": c["arch"], "x": c["x"], "y": 0.0, "net_t": clock,
		"w": GameData.HOTHEAD_SIZE.x if hot else arch["w"], "h": GameData.HOTHEAD_SIZE.y if hot else arch["h"], "shape": "sport" if hot else str(arch["shape"]),
		"color": Color("#1e293b") if hot else arch["color"], "roof": Color("#ef4444") if hot else arch["roof"],
		"team": arch["team"], "max_hp": maxi(int(c["hp"]), 2 if hot else int(arch["hp"])), "heavy": arch["heavy"],
		"spin_vel": 0.0, "shift_dir": 1, "can_shift": false, "shifted": false, "telegraph": 0.0, "chase_timer": 0.0, "ram_cd": 0.9,
		"from_rear": false, "shunted_timer": 0.0, "near_missed": false, "roasted": false, "hit_cd": 0.0, "wrecked": false, "mirror": true}
	_copy_car(tc, c)
	return tc

# ─── DRAWING ──────────────────────────────────────────────────────────────────

const RIVAL_COLORS := [Color("#facc15"), Color("#2563eb")] # never the same as your own car
const PACK_COLORS: Array[Color] = [Color("#facc15"), Color("#3b82f6"), Color("#22c55e"), Color("#e879f9"), Color("#fb7a3c")] # one for each number

func color_of(who: int) -> Color:
	return PACK_COLORS[clampi(who, 0, 4)] if pack else RIVAL_COLORS[rival_car]

func car_of(who: int) -> int:
	return int(people[who]["car"]) if people.has(who) else rival_car

func draw_rival() -> void:
	if versus:
		for who: int in rivals:
			_draw_one(who, rivals[who])

func _draw_one(who: int, r: Dictionary) -> void:
	if float(r["finish"]) > 0.0:
		return
	var x := float(r["sx"])
	var y := float(r["sy"])
	var wb: Rect2 = m._world_bounds()
	if y < wb.position.y or y > wb.end.y:
		return
	m._on_bend(y)
	var ev := car_of(who) == 0
	var wrecked := bool(r["wrecked"])
	if bool(r["safe"]) and not wrecked and float(r["speed"]) > 0.0 and int(m.wave_time * 18.0) % 2 == 0:
		return
	var tilt := float(r["spin"]) if wrecked else clampf(float(r["vx"]) / 480.0, -0.25, 0.25)
	if m._is_dark() and not wrecked:
		m._draw_night_headlamp_beams(x, y, m.PLAYER_W, m.PLAYER_H, tilt, ev, bool(r["boost"]))
	if bool(r["boost"]):
		var col := Color(0.18, 0.9, 1.0, 0.55) if ev else Color(1.0, 0.53, 0.0, 0.8)
		for side: float in [-9.0, 9.0]:
			m.draw_line(Vector2(x + side, y + 30.0), Vector2(x + side, y + 72.0), col, 4.0)
	var body := color_of(who)
	m._draw_car_shape(x, y, m.PLAYER_W, m.PLAYER_H, body.darkened(0.45) if wrecked else body, Color("#0f172a") if ev else Color("#f8fafc"), tilt, true, ev, "cyber" if ev else "muscle", false, m._is_dark(), bool(r["brake"]), bool(r["boost"]))
	m._draw_life(x, y - 40.0, float(r["hearts"]), 5)

func draw_progress(from: float, to: float, top: float) -> void:
	if not versus or rivals.is_empty():
		return
	var next := {} # the nearest one out of sight, ahead (true) and behind (false)
	for who: int in rivals:
		var at := at_of(rivals[who])
		m.draw_rect(Rect2(lerpf(from, to, clampf(m.leg_share(at), 0.0, 1.0)) - 3.0, top, 6.0, 10.0), color_of(who))
		var gap := int(at - m.distance)
		if absi(gap) >= 60 and float(rivals[who]["finish"]) <= 0.0:
			var up := gap > 0
			if not next.has(up) or absi(gap) < absi(int(next[up][0])):
				next[up] = [gap, who]
	if m.state == m.State.WIN or m.state == m.State.EMPTY:
		return
	for up: bool in next:
		var tip := Vector2(W_MID, m._hud_h() - m.safe_top + 72.0 if up else m._vp().y - m.safe_top - 34.0) # the bar draws below the cut-out
		var d := -1.0 if up else 1.0
		m.draw_colored_polygon(PackedVector2Array([tip + Vector2(-34.0, 9.0 * d), tip + Vector2(-46.0, -5.0 * d), tip + Vector2(-22.0, -5.0 * d)]), color_of(int(next[up][1])))
		m._say(tip + Vector2(-14.0, 6.0), "%d M" % absi(int(next[up][0])), HORIZONTAL_ALIGNMENT_LEFT, 130.0, 17, Color.WHITE, true)
	if pack:
		m._say(Vector2(m.ROAD_LEFT + 14.0, m._hud_h() - m.safe_top + 40.0), PLACES[place_now() - 1], HORIZONTAL_ALIGNMENT_LEFT, 120.0, 26, Color("#ffc94d"), true)

const PLACES: Array[String] = ["1ST", "2ND", "3RD", "4TH", "5TH"]

# Everyone in order: whoever is done first, then the ones still driving.
func standings() -> Array[int]:
	var out: Array[int] = [slot]
	out.assign(rivals.keys() + [slot])
	var key := func(who: int) -> Array:
		var done: float = my_finish if who == slot else float(rivals[who]["finish"])
		var at: float = float(m.distance) if who == slot else at_of(rivals[who])
		return [1 if (done > 0.0) == knockout else 0, -done if knockout else done if done > 0.0 else -at]
	out.sort_custom(func(a, b):
		var ka: Array = key.call(a)
		var kb: Array = key.call(b)
		if ka[0] != kb[0]:
			return ka[0] < kb[0]
		return ka[1] < kb[1] if ka[1] != kb[1] else a < b)
	return out

# The cars in the order they came in, yours a little bigger.
func draw_standings(cy: float) -> void:
	var order := standings()
	var step := minf(100.0, 380.0 / float(order.size()))
	for i in order.size():
		var who := order[i]
		var x := W_MID + (float(i) - float(order.size() - 1) * 0.5) * step
		var mine := who == slot
		var index: int = car_index() if mine else car_of(who)
		var big := 1.0 if mine else 0.84
		if mine:
			m._pixel_box(Rect2(x - 32.0, cy - 160.0, 64.0, 116.0), m.INK_SOFT, m.SUN, 3.0)
		m._draw_car_shape(x, cy - 114.0, 40.0 * big, 72.0 * big, m._current_car()["body_color"] if mine else color_of(who), Color("#0f172a") if index == 0 else Color("#f8fafc"), 0.0, true, index == 0, "cyber" if index == 0 else "muscle", true, false)
		m._say(Vector2(x - 32.0, cy - 54.0), PLACES[i], HORIZONTAL_ALIGNMENT_CENTER, 64.0, 17, m.SUN if i == 0 else m.CREAM)

const W_MID := 270.0

func result_title() -> String:
	if pack and place > 0 and verdict != "ALONE":
		return "YOU WIN!" if place == 1 else PLACES[place - 1]
	match verdict:
		"WIN": return "YOU WIN!"
		"LOSE": return "OUT!" if knockout else "2ND"
		"ALONE": return "OUT!" if knockout else "FINISH!"
	return "PHOTO..."

func draw_lobby() -> void:
	LobbyUI.draw(self, m)
