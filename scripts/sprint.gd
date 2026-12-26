extends RefCounted

# A show-off pulls up beside you, three lights, and a short sprint to a flag.
# In the EV you meet a sports car, slow away but quicker at the end. In a gas car you meet an EV, the other way round.
# Winning fills the nitro. Losing costs nothing. Braking at the lights says no.
# Solo only, at most once a road, never on a road with a time to beat. It rolls its own dice.

const INK := Color("#1a2340")
const CREAM := Color("#fff3d6")
const CORAL := Color("#ff6b4a")
const SUN := Color("#ffc94d")
const GO := Color("#58e08a")
const ODDS := 0.45
const LONG := 380.0 # metres
const HOLD := 130.0 # both roll at this speed until the lights go out
const LIGHT := 0.7 # seconds for each light
const PRIZE := 1500
const RIVALS := {
	"gas": {"name": "REV KEV", "ask": "IS THAT A TOASTER?", "lost": ["ENJOY THE CHARGER", "CUTE NOISE. OH WAIT."], "won": ["IT WAS THE WIND", "MY SHOE CAME OFF"],
		"body": Color("#ffc94d"), "accent": Color("#1a2340"), "accel": 110.0, "top": 1.12},
	"ev": {"name": "WATT PATT", "ask": "DO YOU SMELL OIL?", "lost": ["DID YOU STALL?", "OK GRANDPA"], "won": ["UPDATE INSTALLING...", "I WAS IN ECO MODE"],
		"body": Color("#1fb5a8"), "accent": Color("#fff3d6"), "accel": 190.0, "top": 0.977},
}

var m # the game
var dice := RandomNumberGenerator.new()
var at_share := 2.0 # where on the road it starts. 2 = not on this road
var phase := "" # "", wait, pull, lights, sprint, gone
var t := 0.0
var side := "gas"
var x := 0.0
var y := 0.0
var v := 0.0
var luck := 1.0
var flag := 0.0 # distance at the flag
var lit := 0
var _held := 0.0
var no := 0.0 # how long you have been braking
var won := false
var races := 0
var wins := 0

func _init(game) -> void:
	m = game

func start() -> void:
	dice.seed = hash(m.rng.seed) + 41
	races = 0
	wins = 0
	plan_ahead()

func plan_ahead() -> void:
	phase = ""
	at_share = 2.0
	if m.duel.versus or m.level_rules.is_empty() or (not m.endless and m.level < 1) or (m.level_rules.get("goal", {}) as Dictionary).has("time") or dice.randf() > ODDS:
		return
	at_share = dice.randf_range(0.2, 0.52)

# Both cars wait for the lights: no nitro yet.
func holding() -> bool:
	return phase == "lights" or (phase == "pull" and t > 0.6)

func busy() -> bool:
	return phase != "" and phase != "gone"

func step(delta: float, dy: float) -> void:
	if m.duel.versus:
		return
	mend()
	if phase == "":
		if m.distance / m.stage_len >= at_share:
			at_share = 2.0
			if m.distance / m.stage_len < 0.6:
				phase = "wait"
				t = 0.0
		return
	t += delta
	if busy(): # an open stretch of road
		m.spawn_timer = maxf(m.spawn_timer, 0.4)
		m.rear_spawn_timer = maxf(m.rear_spawn_timer, 0.4)
		m.hazard_timer = maxf(m.hazard_timer, 0.4)
		m.next_service_dist = maxf(m.next_service_dist, m.distance + 90.0)
		if bool(m.boss.get("active", false)) or m.flat_tire_timer > 0.0 or m.distance / m.stage_len > 0.78:
			_leave("", "")
	match phase:
		"wait":
			if _clear():
				arrive()
			elif t > 8.0:
				phase = ""
		"pull":
			v = m.speed + 40.0
			y = lerpf(y, m.player_y, minf(1.0, 4.5 * delta))
			_hold(delta)
			if t > 1.7:
				phase = "lights"
				t = 0.0
				lit = 0
		"lights":
			v = m.speed
			y = lerpf(y, m.player_y, minf(1.0, 9.0 * delta))
			_hold(delta)
			no = no + delta if m.braking_visual else 0.0
			if no > 0.35:
				_leave(RIVALS[side]["name"], "ANOTHER TIME THEN")
			elif int(t / LIGHT) != lit:
				lit = int(t / LIGHT)
				if lit < 3:
					m.sfx.play_tick()
				else:
					phase = "sprint"
					t = 0.0
					y = m.player_y
					flag = m.distance + LONG
					races += 1
					m.sfx.play_boost(side == "ev")
		"sprint":
			var car: Dictionary = RIVALS[side]
			var cap: float = float(m._current_car()["max_speed"]) * float(car["top"]) * luck
			v = move_toward(v, cap, float(car["accel"]) * luck * delta) if v < cap else cap
			y += (m.speed - v) * m.PX_SPEED * delta
			var mine: float = flag - m.distance
			var his: float = mine - (m.player_y - y) / m.PX_PER_M
			if mine <= 0.0 or his <= 0.0:
				_flag(mine <= his)
			elif t > 14.0:
				_leave("", "")
		"gone":
			y += (m.speed - v) * m.PX_SPEED * delta
			v += 60.0 * delta if not won else -80.0 * delta
			if t > 2.4 or y < -300.0 or y > m._vp().y + 300.0:
				phase = ""
	if phase != "" and phase != "wait":
		_keep_apart(delta)

func coast(_delta: float, _dy: float) -> void:
	phase = ""

# Nobody close, nothing going on.
func _clear() -> bool:
	if m.guests.who != "" or not m.robots.robots.is_empty() or m.energy < 14.0 or m.flat_tire_timer > 0.0 or m.boosting or m.oil_slip_timer > 0.0 or m.off_road():
		return false
	for tc: Dictionary in m.traffic:
		if float(tc["y"]) < m.player_y + 420.0:
			return false
	return true

func arrive() -> void:
	side = "gas" if m._is_ev() else "ev"
	phase = "pull"
	t = 0.0
	no = 0.0
	_held = 999.0
	won = false
	luck = dice.randf_range(0.965, 1.035)
	x = _beside()
	y = m._world_bounds().end.y + 90.0
	v = m.speed + 40.0
	_banner(RIVALS[side]["name"], RIVALS[side]["ask"], 1.9)
	m.sfx.play_horn()

func _hold(delta: float) -> void:
	if holding():
		m.boosting = false
		m.speed = minf(m.speed, maxf(HOLD, _held)) # eased down, then held
		_held = maxf(HOLD, minf(_held, m.speed) - 260.0 * delta)

func _flag(mine_first: bool) -> void:
	won = mine_first
	var words: Array = RIVALS[side]["won" if won else "lost"]
	if won:
		wins += 1
		m.score += PRIZE
		m.boost = 100.0
		m.sfx.play_star()
		m._add_popup(m.player_x, m.player_y - 70.0, "+%d" % PRIZE, SUN, false)
		m._emit_sparks(m.player_x, m.player_y - 30.0, 16, SUN)
	else:
		m.sfx.play_horn()
	_leave("YOU WIN!" if won else "%s WINS" % RIVALS[side]["name"], str(words[dice.randi_range(0, words.size() - 1)]))

func _leave(title: String, sub: String) -> void:
	phase = "gone"
	t = 0.0
	if title != "":
		_banner(title, sub, 2.2)

func _banner(title: String, sub: String, time: float) -> void:
	m.takedown_banner_text = title
	m.takedown_banner_sub = sub
	m.takedown_banner_timer = time

# The nearest lane that leaves room between you.
func _beside() -> float:
	var best := 270.0
	var near := INF
	for lane in 4:
		var lx: float = m._lane_center(lane)
		var gap := absf(lx - m.player_x)
		if gap > 66.0 and gap + absf(lx - x) * 0.3 < near:
			near = gap + absf(lx - x) * 0.3
			best = lx
	return best

# It makes room for you and for others. Two cars are never in the same place.
func _keep_apart(delta: float) -> void:
	var to := _beside() if absf(y - m.player_y) < 170.0 else x
	for tc: Dictionary in m.traffic: # someone in the way
		if absf(float(tc["x"]) - to) < 50.0 and absf(float(tc["y"]) - y) < 190.0:
			for lane in 4:
				var lx: float = m._lane_center(lane)
				if absf(float(tc["x"]) - lx) > 60.0 and (absf(y - m.player_y) > 130.0 or absf(m.player_x - lx) > 60.0):
					to = lx
					break
	x = move_toward(x, to, 330.0 * delta)
	if absf(y - m.player_y) < 74.0 and absf(x - m.player_x) < 42.0:
		var way := 1.0 if x >= m.player_x else -1.0
		x = clampf(m.player_x + way * 42.0, m.ROAD_LEFT + 22.0, m.ROAD_RIGHT - 22.0)
		if absf(x - m.player_x) < 42.0: # against the edge: you give way
			m.player_x = x - way * 42.0
			m.player_vx = 0.0
	for tc: Dictionary in m.traffic:
		if absf(float(tc["y"]) - y) < 74.0 and absf(float(tc["x"]) - x) < 40.0 and absf(y - m.player_y) > 90.0:
			y = float(tc["y"]) + (76.0 if y > float(tc["y"]) else -76.0)

func mend() -> void:
	if not is_finite(t + x + y + v + flag + luck + at_share + no) or not is_finite(_held) or not RIVALS.has(side):
		phase = ""
		side = "gas"
		at_share = 2.0
		for id: String in ["t", "x", "y", "v", "flag", "no", "_held"]:
			set(id, 0.0)
		luck = 1.0

# ─── DRAWING ──────────────────────────────────────────────────────────────────

func draw() -> void:
	if phase == "" or phase == "wait":
		return
	if phase == "sprint" or (phase == "gone" and flag > 0.0 and t < 1.5):
		_draw_flag(m.player_y - (flag - m.distance) * m.PX_PER_M)
	m._on_bend(y)
	var car: Dictionary = RIVALS[side]
	m._draw_car_shape(x, y, 38.0, 68.0, car["body"], car["accent"], 0.0, false, side == "ev", "sport", false, false, phase == "lights")
	m._off_bend()

func _draw_flag(fy: float) -> void:
	if fy < m._world_bounds().position.y - 40.0 or fy > m._world_bounds().end.y + 40.0:
		return
	m._on_bend(fy)
	var dot: float = m.ROAD_W / 16.0
	for i in 16:
		for r in 2:
			m.draw_rect(Rect2(m.ROAD_LEFT + float(i) * dot, fy + float(r) * 12.0, dot, 12.0), CREAM if (i + r) % 2 else INK)

# Three lamps, then GO. While you race: how far to the flag.
func draw_lights() -> void:
	if phase == "lights" or (phase == "sprint" and t < 0.8):
		var top: float = m._hud_h() + 74.0
		m._pixel_box(Rect2(180.0, top, 180.0, 64.0), INK, CREAM)
		for i in 3:
			var col := Color("#46527a")
			if phase == "sprint":
				col = GO
			elif i <= lit:
				col = CORAL
			m.draw_circle(Vector2(214.0 + 56.0 * float(i), top + 32.0), 19.0, INK)
			m.draw_circle(Vector2(214.0 + 56.0 * float(i), top + 32.0), 16.0, col)
	elif phase == "sprint":
		m._say(Vector2(0.0, m._hud_h() + 100.0), "%d M" % maxi(0, int(flag - m.distance)), HORIZONTAL_ALIGNMENT_CENTER, 540.0, 26, CREAM, true)
