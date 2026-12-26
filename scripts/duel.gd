extends RefCounted

# Two-player races. main.gd owns the race; this file owns everything about the other player.
#
# How two games stay in step:
#   - The road is the same: oil, potholes and pickups are laid out from one shared seed.
#   - Each game drives its own car and tells the other where it is, 20 times a second.
#   - Every traffic car has ONE owner that drives it. The other game shows a mirror of it.
#     Whoever hits a car becomes its owner, so your hits always feel instant.
#   - Lost or late packets only make things a little less exact. Junk is thrown away.
#   - If the other player disappears, you keep their traffic and finish the race alone.

const GameData := preload("res://scripts/game_data.gd")
const NetLink := preload("res://scripts/net_link.gd")
const NetLan := preload("res://scripts/net_lan.gd")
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
enum Phase { OFF, CHOOSE, WIFI, ONLINE, CODE, TYPE, MEET, RACE, SEEK }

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
var rival := {} # empty until the first position arrives
var track: Array = []
var parked: Array = [] # my cars that neither player can see right now

var _hello_seen := false
var _meet := 0.0
var _rtt := 0.1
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

func _hang_up() -> void:
	if link != null:
		link.close()
	link = null

func _open_online(code := "") -> void:
	_hang_up()
	var relay := NetRelay.new()
	relay.open(relay_url(), code)
	link = relay
	phase = Phase.CODE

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
	rival = {}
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
	if phase != Phase.MEET and phase != Phase.RACE and link.status == NetLink.Status.OPEN:
		meet(link)
	for bytes in link.take():
		if link == null:
			return
		_receive(bytes)
	if link == null:
		return
	if link.status == NetLink.Status.CLOSED:
		_lost(link.problem)
		return
	if link.status != NetLink.Status.OPEN:
		return

	_silence += minf(delta, 1.0)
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
	if link.is_host and _hello_seen and my_ready and rival_ready and (phase == Phase.RACE or _meet >= MEET_TIME):
		_send_start()
	if versus:
		_fly_missiles(delta)
		_send_timer -= delta
		if _send_timer <= 0.0:
			_send_timer = SEND_EVERY
			_send_state()
		_judge()

func _lost(why: String) -> void:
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
		rival = {}
		incoming = {}
		outgoing = {}
		parked.clear()
		_judge()
	else:
		var alone := phase == Phase.ONLINE or phase == Phase.SEEK
		notice = why if why != "" else "TRY AGAIN" if alone else "FRIEND LEFT"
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
	var b := _msg(Msg.START)
	b.put_u32(race_seed)
	b.put_float(clampf(GO_DELAY - _rtt * 0.5, 0.6, GO_DELAY))
	b.put_u8(1 if want_knockout or rival_wants else 0)
	link.send(b.data_array)
	begin(race_seed, GO_DELAY, want_knockout or rival_wants)

func begin(race_seed: int, delay: float, last_one := false) -> void:
	m._start_run(race_seed * 2 + (0 if link.is_host else 1), true) # own traffic differs, the road does not
	versus = true
	knockout = last_one
	if knockout:
		m.start_knockout()
	phase = Phase.RACE
	clock = -delay
	my_finish = 0.0
	verdict = ""
	my_ready = false
	rival_ready = false
	rival = {}
	parked.clear()
	_touch_cd = 0.0
	_shoved_cd = 0.0
	_my_shove_age = 99.0
	_final_music = false
	incoming = {}
	outgoing = {}
	_next_car = (_next_car | 1) + (1 if link.is_host else 2) # host even, guest odd
	_build_track(race_seed)
	m.player_x = m._lane_center(1 if link.is_host else 2)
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
func rival_at() -> float:
	return float(rival["d"]) + float(rival["speed"]) * m.M_SPEED * clampf(clock - float(rival["t"]), 0.0, 1.0)

func top_speed() -> float:
	var gap := 0.0 if rival.is_empty() else rival_at() - float(m.distance)
	return float(TOP_SPEED[m._current_car()["team"]]) + clampf((gap - 8.0) * 0.16, 0.0, CATCH_UP)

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

	var gap := 0.0 if rival.is_empty() else rival_at() - float(m.distance)
	var leading: bool = rival.is_empty() or gap < 0.0 or (gap == 0.0 and link != null and link.is_host)
	var max_cars := 3 if progress < 0.45 else (4 if progress < 1.0 else 5)
	m.spawn_timer -= delta * m.PACE
	if m.spawn_timer <= 0.0 and m.traffic.size() < max_cars:
		if leading or not _rival_sees(ahead):
			_spawn(progress, false)
			m.spawn_timer = lerpf(1.95, 1.18, progress) + m.rng.randf_range(0.0, 0.35)
		else:
			m.spawn_timer = 0.3
	if m.speed < 158.0:
		m.rear_spawn_timer -= delta * m.PACE
		if m.rear_spawn_timer <= 0.0 and m.traffic.size() < max_cars + 1:
			if not leading or not _rival_sees(road_at(wb.end.y + 75.0)):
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

func _rival_sees(at: float) -> bool:
	if rival.is_empty():
		return false
	var rel := at - rival_at()
	return rel > -80.0 and rel < 145.0

func _spawn(progress: float, from_rear: bool) -> void:
	var before: int = m.traffic.size()
	m._spawn_traffic_car(progress, from_rear)
	if m.traffic.size() > before:
		m.traffic[-1].merge({"id": _next_car, "own": 0, "mirror": false}, true)
		_next_car += 2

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
	if not racing() or rival.is_empty() or bool(tc.get("mirror", false)) or bool(tc["wrecked"]) or not tc.has("id"):
		return
	var at := road_at(float(tc["y"]))
	var rel := at - rival_at()
	if rel > -90.0 and rel < 400.0 and parked.size() < 6:
		tc["at"] = at
		tc["enraged"] = false
		parked.append(tc)

func _update_parked(delta: float) -> void:
	for i in range(parked.size() - 1, -1, -1):
		var tc: Dictionary = parked[i]
		tc["at"] = float(tc["at"]) + float(tc["spd"]) * m.M_SPEED * delta
		if rival.is_empty():
			parked.remove_at(i)
			continue
		var rel := float(tc["at"]) - rival_at()
		if rel > -60.0 and rel < 150.0:
			_give(tc, float(tc["at"]))
			parked.remove_at(i)
		elif rel < -90.0 or rel > 500.0:
			parked.remove_at(i)

func _give(tc: Dictionary, at: float) -> void:
	tc["own"] = mini(255, int(tc["own"]) + 1)
	var b := _msg(Msg.GIVE)
	_put_car(b, tc, at)
	link.send(b.data_array)

# I stopped racing for a moment (pause or finish): hand over the cars the other player can see.
func shed_traffic() -> void:
	if not racing() or rival.is_empty():
		return
	for i in range(m.traffic.size() - 1, -1, -1):
		var tc: Dictionary = m.traffic[i]
		if not tc.has("id") or bool(tc["mirror"]) or bool(tc["wrecked"]):
			continue
		var at := road_at(float(tc["y"]))
		var rel := at - rival_at()
		if rel > -60.0 and rel < 150.0:
			tc["enraged"] = false
			_give(tc, at)
			m.traffic.remove_at(i)

# The other car: smooth movement, contact and drafting. Called once per physics step.
func step(delta: float) -> void:
	_touch_cd = maxf(0.0, _touch_cd - delta)
	_shoved_cd = maxf(0.0, _shoved_cd - delta)
	_my_shove_age += delta
	_update_parked(delta)
	if rival.is_empty():
		return
	_glide(delta)
	if m.state != m.State.PLAYING or _touch_cd > 0.0 or bool(rival["wrecked"]) or bool(rival["safe"]) or float(rival["finish"]) > 0.0 or m.invuln_timer > 0.0:
		return
	var dx: float = float(rival["sx"]) - m.player_x
	var dy: float = float(rival["sy"]) - m.player_y
	var hw: float = m.PLAYER_W * 0.92
	if absf(dx) >= hw or absf(dy) >= m.PLAYER_H * 0.92:
		return
	_touch_cd = 0.45
	var dir := signf(dx)
	if dir == 0.0:
		dir = 1.0 if link != null and link.is_host else -1.0
	var mid := (float(rival["sx"]) + float(m.player_x)) * 0.5
	m._emit_sparks(mid, m.player_y + dy * 0.5, 12, Color("#fde047"))
	m.sfx.play_shunt()
	m.shake = maxf(m.shake, 6.0)
	Input.vibrate_handheld(45)
	if m.boosting:
		_shove(dir, 2)
		m.player_vx = -dir * 95.0
	elif absf(m.player_vx) > 155.0 and signf(m.player_vx) == dir:
		_shove(dir, 1)
		m.player_vx = -dir * 140.0
		m.boost = minf(100.0, m.boost + 18.0)
	else:
		m.player_vx = -dir * 200.0
		if dy < -30.0 and absf(dx) < hw * 0.42:
			m.speed = maxf(82.0, m.speed - 40.0)

func _glide(delta: float) -> void:
	var age := clampf(clock - float(rival["t"]), 0.0, 0.25)
	var pull := minf(1.0, 12.0 * delta)
	var want_y := road_y(rival_at())
	var want_x := clampf(float(rival["x"]) + float(rival["vx"]) * age, m.ROAD_LEFT, m.ROAD_RIGHT)
	if absf(want_y - float(rival["sy"])) > 500.0:
		rival["sy"] = want_y
	rival["sy"] = lerpf(float(rival["sy"]) + (float(m.speed) - float(rival["speed"])) * m.PX_SPEED * delta, want_y, pull)
	rival["sx"] = lerpf(float(rival["sx"]), want_x, pull)
	rival["spin"] = float(rival["spin"]) + 9.0 * delta if bool(rival["wrecked"]) else 0.0

func _shove(dir: float, power: int) -> void:
	_my_shove_age = 0.0
	if not racing():
		return
	var b := _msg(Msg.SHOVE)
	b.put_8(int(dir))
	b.put_u8(power)
	link.send(b.data_array)

func _got_shoved(dir: float, power: int) -> void:
	if m.state != m.State.PLAYING or m.invuln_timer > 0.0 or _shoved_cd > 0.0 or rival.is_empty() or absf(rival_at() - m.distance) > 40.0:
		return
	_shoved_cd = 0.4
	_touch_cd = 0.45
	m.player_vx = dir * (430.0 if power == 1 else 540.0)
	m._emit_sparks(m.player_x - dir * 18.0, m.player_y, 12, Color("#fde047"))
	m.sfx.play_shunt()
	m._take_damage(0.5 if power == 1 else 1.0)

# ─── THE MISSILE ──────────────────────────────────────────────────────────────
# It always goes for number 1, so only the one behind can carry it. In front, the crate holds nitro.

func behind() -> bool:
	return racing() and not rival.is_empty() and float(rival["finish"]) <= 0.0 and rival_at() - float(m.distance) > 4.0

func open_crate() -> void:
	if behind():
		m.robots.take("missile")
		m.robots.ammo = 1
	else:
		m.boost = minf(100.0, m.boost + 50.0)
		m._add_popup(m.player_x, m.player_y - 60.0, "NITRO", Color("#ffc94d"), false)

func can_fire() -> bool:
	return behind() and outgoing.is_empty() and not bool(rival["wrecked"])

func launch() -> void:
	var lands := clock + clampf((rival_at() - float(m.distance)) / 90.0, 1.3, 2.6)
	var b := _msg(Msg.MISSILE)
	b.put_float(lands)
	link.send(b.data_array)
	outgoing = {"from": clock, "t": lands, "x": float(m.player_x), "y": float(m.player_y) - 44.0}
	m.sfx.play("missile")

func _got_missile(lands: float) -> void:
	if not incoming.is_empty() or m.state != m.State.PLAYING:
		_boom(false)
		return
	incoming = {"t": clampf(lands, clock + 1.0, clock + 3.0), "x": float(m.player_x), "y": m._world_bounds().end.y + 60.0}
	m.sfx.play_horn()
	Input.vibrate_handheld(60)

func _boom(hit: bool) -> void:
	var b := _msg(Msg.BOOM)
	b.put_u8(1 if hit else 0)
	link.send(b.data_array)

func _fly_missiles(delta: float) -> void:
	if not outgoing.is_empty():
		var whole := maxf(0.1, float(outgoing["t"]) - float(outgoing["from"]))
		var p := clampf((clock - float(outgoing["from"])) / whole, 0.0, 1.0)
		var up := float(m.player_y) - 44.0
		var goal: float = m._world_bounds().position.y - 80.0
		if not rival.is_empty():
			goal = maxf(goal, float(rival["sy"]) + 30.0)
			outgoing["x"] = lerpf(float(outgoing["x"]), float(rival["sx"]), minf(1.0, 4.0 * delta))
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
	incoming = {}
	_boom(hit)

func _got_boom(hit: bool) -> void:
	if outgoing.is_empty():
		return
	if hit and not rival.is_empty():
		m._emit_sparks(float(rival["sx"]), float(rival["sy"]), 22, Color("#ff6b4a"))
		m._emit_smoke(float(rival["sx"]), float(rival["sy"]), 5, 13.0)
		_my_shove_age = 0.0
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
	if rival.is_empty() or bool(rival["wrecked"]):
		return false
	var dy: float = m.player_y - float(rival["sy"])
	return absf(float(rival["sx"]) - m.player_x) < 30.0 and dy > 54.0 and dy < 170.0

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

# Both games compare the same two times, so they always agree.
func _judge() -> void:
	if verdict != "":
		return
	var theirs := 0.0 if rival.is_empty() else float(rival["finish"])
	if my_finish <= 0.0:
		# Still driving while the other one is out. If I am crashing right now, wait: I was out later, so I win anyway.
		if knockout and theirs > 0.0 and clock > theirs and m.state != m.State.DYING:
			_decide("WIN")
			m._finish_run(true)
		return
	if link == null:
		_decide("ALONE")
	elif rival.is_empty():
		return
	elif theirs > 0.0:
		var first := my_finish < theirs
		if my_finish == theirs:
			_decide("WIN" if link.is_host else "LOSE")
		else:
			_decide("WIN" if first != knockout else "LOSE")
	elif float(rival["t"]) > my_finish: # they are still driving
		_decide("LOSE" if knockout else "WIN")

func _decide(what: String) -> void:
	verdict = what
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
	if not halted and not rival.is_empty():
		for tc in m.traffic:
			if tc.has("id") and not bool(tc["mirror"]) and cars.size() < MAX_CARS:
				var rel := road_at(float(tc["y"])) - rival_at()
				if rel > -95.0 and rel < 190.0:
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

func _receive(bytes: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var kind := b.get_u8()
	var size := bytes.size()
	if kind == Msg.HELLO and size >= 2:
		if b.get_u8() != PROTOCOL or size != 8:
			_lost("UPDATE BOTH GAMES")
			return
		rival_id = b.get_u32()
		rival_car = clampi(b.get_u8(), 0, 1)
		rival_wants = b.get_u8() == 1
		_hello_seen = true
	elif not _hello_seen:
		return
	elif kind == Msg.START and size == 10 and not link.is_host and my_ready:
		var race_seed := b.get_u32() & 0x7fffffff
		var delay := b.get_float()
		if _sane(delay, 0.0, 5.0):
			begin(race_seed, maxf(0.3, delay), b.get_u8() == 1)
	elif kind == Msg.STATE and size >= STATE_BYTES and versus:
		_got_state(b, size)
	elif kind == Msg.SHOVE and size == 3 and versus:
		var dir := b.get_8()
		var power := b.get_u8()
		if absi(dir) == 1 and (power == 1 or power == 2):
			_got_shoved(float(dir), power)
	elif kind == Msg.GIVE and size == 1 + CAR_BYTES and versus:
		var c := _get_car(b)
		if not c.is_empty():
			_got_given(c)
	elif kind == Msg.MISSILE and size == 5 and versus:
		var lands := b.get_float()
		if _sane(lands, 0.0, 100000.0) and racing():
			_got_missile(lands)
	elif kind == Msg.BOOM and size == 2 and versus:
		_got_boom(b.get_u8() == 1)
	elif kind == Msg.READY and size == 1:
		rival_ready = true
	elif kind == Msg.PING and size == 5:
		var stamp := b.get_u32()
		var p := _msg(Msg.PONG)
		p.put_u32(stamp)
		p.put_float(clock)
		link.send(p.data_array, false)
	elif kind == Msg.PONG and size == 9:
		var trip := float((int(_uptime * 1000.0) & 0xffffffff) - b.get_u32()) / 1000.0
		if _sane(trip, 0.0, 3.0):
			_rtt = lerpf(_rtt, trip, 0.4)
			_tune_clock(b.get_float(), trip)
	elif kind == Msg.BYE and size == 1:
		_lost("")
		return
	else:
		return
	_silence = 0.0

# The guest nudges its clock towards the host's, trusting only the quickest round trips.
func _tune_clock(theirs: float, trip: float) -> void:
	_best_trip = minf(_best_trip * 1.03, trip)
	if link.is_host or not versus or my_finish > 0.0 or trip > _best_trip * 1.25 + 0.01 or not _sane(theirs, 0.0, 100000.0):
		return
	if clock > 0.0 and (rival.is_empty() or float(rival["finish"]) <= 0.0):
		clock += clampf(theirs + trip * 0.5 - clock, -0.05, 0.05)

func _got_state(b: StreamPeerBuffer, size: int) -> void:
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
	if not rival.is_empty() and seq <= int(rival["seq"]):
		return # arrived late
	if absf(t - clock) > 30.0:
		return # left over from the race before
	var wrecked := flags & 4 != 0
	if rival.is_empty():
		rival = {"sx": x, "sy": road_y(d), "spin": 0.0, "wrecked": false, "finish": 0.0}
	if wrecked and not bool(rival["wrecked"]) and _my_shove_age < 3.0 and m.state == m.State.PLAYING:
		_banner("RIVAL KO!", "+1000")
		m.takedowns += 1
		m.score += 1000
		m.boost = 100.0
		m.sfx.play_takedown()
	if wrecked and not bool(rival["wrecked"]):
		m._emit_sparks(float(rival["sx"]), float(rival["sy"]), 24, Color("#f97316"))
		m._emit_smoke(float(rival["sx"]), float(rival["sy"]), 6, 14.0)
	rival.merge({"seq": seq, "t": t, "d": d, "x": x, "speed": spd, "vx": vx, "boost": flags & 1 != 0, "brake": flags & 2 != 0, "wrecked": wrecked, "safe": flags & 8 != 0, "hearts": hearts}, true)
	if fin > 0.0 and float(rival["finish"]) <= 0.0:
		rival["finish"] = fin

	var listed := {}
	for i in count:
		var c := _get_car(b)
		if not c.is_empty():
			listed[int(c["id"])] = true
			_got_car(c, t)
	for i in range(m.traffic.size() - 1, -1, -1):
		if bool(m.traffic[i].get("mirror", false)) and not listed.has(int(m.traffic[i]["id"])):
			m.traffic.remove_at(i)

func _find_car(id: int) -> Dictionary:
	for tc in m.traffic:
		if int(tc.get("id", -1)) == id:
			return tc
	return {}

func _got_car(c: Dictionary, t: float) -> void:
	var tc := _find_car(int(c["id"]))
	if tc.is_empty():
		var y := road_y(float(c["at"]))
		var wb: Rect2 = m._world_bounds()
		if y < wb.position.y - 200.0 or y > wb.end.y + 140.0 or m.traffic.size() >= 12:
			return
		tc = _make_car(c)
		tc["y"] = y
		m.traffic.append(tc)
	elif not bool(tc["mirror"]):
		# We both think we drive it: the newer claim wins, and the host wins a tie.
		if int(c["own"]) < int(tc["own"]) or (int(c["own"]) == int(tc["own"]) and link.is_host):
			return
	if int(c["flags"]) & 1 and not bool(tc["wrecked"]):
		m._emit_sparks(float(tc["x"]), float(tc["y"]), 14, Color("#fde047"))
	_copy_car(tc, c)
	tc["mirror"] = true
	tc["net_t"] = t

func _got_given(c: Dictionary) -> void:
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

func draw_rival() -> void:
	if not versus or rival.is_empty() or float(rival["finish"]) > 0.0:
		return
	var x := float(rival["sx"])
	var y := float(rival["sy"])
	var wb: Rect2 = m._world_bounds()
	if y < wb.position.y or y > wb.end.y:
		return
	m._on_bend(y)
	var ev := rival_car == 0
	var wrecked := bool(rival["wrecked"])
	if bool(rival["safe"]) and not wrecked and float(rival["speed"]) > 0.0 and int(m.wave_time * 18.0) % 2 == 0:
		return
	var tilt := float(rival["spin"]) if wrecked else clampf(float(rival["vx"]) / 480.0, -0.25, 0.25)
	if m._is_dark() and not wrecked:
		m._draw_night_headlamp_beams(x, y, m.PLAYER_W, m.PLAYER_H, tilt, ev, bool(rival["boost"]))
	if bool(rival["boost"]):
		var col := Color(0.18, 0.9, 1.0, 0.55) if ev else Color(1.0, 0.53, 0.0, 0.8)
		for side: float in [-9.0, 9.0]:
			m.draw_line(Vector2(x + side, y + 30.0), Vector2(x + side, y + 72.0), col, 4.0)
	var body: Color = RIVAL_COLORS[rival_car]
	m._draw_car_shape(x, y, m.PLAYER_W, m.PLAYER_H, body.darkened(0.45) if wrecked else body, Color("#0f172a") if ev else Color("#f8fafc"), tilt, true, ev, "cyber" if ev else "muscle", false, m._is_dark(), bool(rival["brake"]), bool(rival["boost"]))
	m._draw_life(x, y - 40.0, float(rival["hearts"]), 5)

func draw_progress(from: float, to: float, top: float) -> void:
	if not versus or rival.is_empty():
		return
	var at := rival_at()
	m.draw_rect(Rect2(lerpf(from, to, clampf(m.leg_share(at), 0.0, 1.0)) - 3.0, top, 6.0, 10.0), RIVAL_COLORS[rival_car])
	var gap := int(at - m.distance)
	if absi(gap) >= 60 and float(rival["finish"]) <= 0.0 and m.state != m.State.WIN and m.state != m.State.EMPTY: # off screen
		var up := gap > 0
		var tip := Vector2(W_MID, m._hud_h() - m.safe_top + 72.0 if up else m._vp().y - m.safe_top - 34.0) # the bar draws below the cut-out
		var d := -1.0 if up else 1.0
		m.draw_colored_polygon(PackedVector2Array([tip + Vector2(-34.0, 9.0 * d), tip + Vector2(-46.0, -5.0 * d), tip + Vector2(-22.0, -5.0 * d)]), RIVAL_COLORS[rival_car])
		m._say(tip + Vector2(-14.0, 6.0), "%d M" % absi(gap), HORIZONTAL_ALIGNMENT_LEFT, 130.0, 17, Color.WHITE, true)

const W_MID := 270.0

func result_title() -> String:
	match verdict:
		"WIN": return "YOU WIN!"
		"LOSE": return "OUT!" if knockout else "2ND"
		"ALONE": return "OUT!" if knockout else "FINISH!"
	return "PHOTO..."

func draw_lobby() -> void:
	LobbyUI.draw(self, m)
