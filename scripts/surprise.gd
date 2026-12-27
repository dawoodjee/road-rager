extends RefCounted

# One big moment on every road, somewhere before the boss.
# LEAP: a herd of impalas bounds across, right over the cars and over you. Nobody gets hurt.
# MELONS: a truck ahead loses its load. Smash them, they are ripe.
# BALL: a giant beach ball comes bouncing down the road. Punt it into the cars ahead.
# None of it costs life. Solo races only, with its own dice, so the traffic of a race stays what it was until you touch something.

const INK := Color("#1a2340")
const CREAM := Color("#fff3d6")
const LEAPERS := 11
const MELONS := 14
const LEAP_LANDS: Array[String] = ["savanna", "gorge", "forest", "hills", "meadow", "desert", "kaap", "table", "karoo", "dunes", "ruins", "pines", "argan", "chalk", "luna", "home", "bai", "deadvlei"]
const BALL_LANDS: Array[String] = ["beach", "white", "coconut", "salt", "pinklake", "accra", "limbe", "lion"]

var m # the game
var dice := RandomNumberGenerator.new()
var kind := "" # what is here now
var plan := "" # what this road will have
var at := INF # metres
var things: Array = [] # LEAP {x,y,age,pace,done}, MELONS {x,y,vx,spd,rot}, BALL {x,y,vx,spd,rot,age,punt}
var truck := {} # {x, y, left, wait}
var smashed := 0
var age := 0.0

func _init(game) -> void:
	m = game

func start() -> void:
	clear()
	dice.seed = hash(m.rng.seed) + 733
	smashed = 0
	plan_ahead()

func clear() -> void:
	kind = ""
	things.clear()
	truck = {}
	age = 0.0

func plan_ahead() -> void:
	at = INF
	if m.duel.versus or m.level_rules.is_empty() or bool(m.level_rules.get("herd", false)):
		return
	var land: String = m.scenery.land(m._style())
	var could: Array[String] = ["melons"]
	if land in LEAP_LANDS:
		could = ["leap", "leap", "melons"]
	elif land in BALL_LANDS:
		could = ["ball", "melons"]
	plan = could[dice.randi_range(0, could.size() - 1)]
	at = m.distance + (m.stage_len - m.distance) * dice.randf_range(0.26, 0.44)

func busy() -> bool:
	return kind != ""

func _clear_road() -> bool:
	return not bool(m.boss.get("active", false)) and m.distance / m.stage_len < m.boss_at - 0.1 and not m.sprint.busy() and m.guests.who == "" and not m.herd.busy() and not m.eras.busy() and not is_finite(m.gate_y)

# The top of what you can see now.
func _top() -> float:
	return -20.0 if m.world_zoom > 0.95 else m._world_bounds().position.y

func arrive(what: String) -> void:
	clear()
	kind = what
	var top := _top()
	match what:
		"leap":
			for i in LEAPERS:
				things.append({"x": m.ROAD_LEFT - 60.0 - 62.0 * float(i) - dice.randf_range(0.0, 30.0), "y": m.player_y - 60.0 - dice.randf_range(0.0, 330.0), "age": dice.randf_range(0.0, 1.0), "pace": dice.randf_range(250.0, 300.0), "done": false})
			things[4]["y"] = m.player_y - 10.0 # this one goes over your roof
			m.sfx.play_horn()
		"melons":
			truck = {"x": m._lane_center(dice.randi_range(1, 2)), "y": top - 110.0, "left": MELONS, "wait": 0.5}
		"ball":
			things.append({"x": m._lane_center(dice.randi_range(0, 3)), "y": top - 60.0, "vx": 95.0 if dice.randf() < 0.5 else -95.0, "spd": 40.0, "rot": 0.0, "age": 0.0, "punt": 0})

func step(delta: float, dy: float) -> void:
	mend()
	if kind == "" and m.distance >= at:
		if _clear_road():
			at = INF
			arrive(plan)
		elif m.distance / m.stage_len > m.boss_at - 0.1:
			at = INF # too late on this road
		else:
			at = m.distance + 40.0
	_move(delta, dy, m.state == m.State.PLAYING)

func coast(delta: float, dy: float) -> void:
	_move(delta, dy, false)

func _move(delta: float, dy: float, touch: bool) -> void:
	if kind == "":
		return
	age += delta
	var low: float = m._world_bounds().end.y + 80.0
	var ground: float = dy / maxf(delta, 0.0001) # pixels a second the road goes by
	match kind:
		"leap":
			for i in range(things.size() - 1, -1, -1):
				var one: Dictionary = things[i]
				one["age"] = float(one["age"]) + delta * 1.7
				one["x"] = float(one["x"]) + float(one["pace"]) * delta
				if touch and not one["done"] and absf(float(one["x"]) - m.player_x) < 26.0 and absf(float(one["y"]) - m.player_y) < 46.0:
					one["done"] = true
					m.score += 150
					m.fill_rage(12.0)
					m._add_popup(m.player_x, m.player_y - 56.0, "HOP! +150", Color("#ffc94d"), false)
					m.sfx.play_near_miss(true)
				if float(one["x"]) > m.W + m._ox() + 60.0:
					things.remove_at(i)
		"melons":
			if not truck.is_empty():
				truck["y"] = move_toward(float(truck["y"]), m.player_y - 430.0, 240.0 * delta) if int(truck["left"]) > 0 else float(truck["y"]) - 260.0 * delta
				truck["wait"] = float(truck["wait"]) - delta
				if int(truck["left"]) > 0 and float(truck["wait"]) <= 0.0 and float(truck["y"]) > _top() + 60.0:
					truck["wait"] = 0.17
					truck["left"] = int(truck["left"]) - 1
					things.append({"x": float(truck["x"]) + dice.randf_range(-12.0, 12.0), "y": float(truck["y"]) + 52.0, "vx": dice.randf_range(-120.0, 120.0), "spd": dice.randf_range(0.45, 0.62), "rot": dice.randf_range(0.0, TAU)})
				elif float(truck["y"]) < m._world_bounds().position.y - 130.0 and int(truck["left"]) <= 0:
					truck = {}
			for i in range(things.size() - 1, -1, -1):
				var one: Dictionary = things[i]
				one["y"] = float(one["y"]) + ground * float(one["spd"]) * delta
				_bounce(one, delta, 12.0)
				one["rot"] = float(one["rot"]) + delta * 9.0
				if touch and absf(float(one["x"]) - m.player_x) < 31.0 and absf(float(one["y"]) - m.player_y) < 44.0:
					_splash(one)
					smashed += 1
					m.score += 100
					m.fill_rage(5.0)
					m._add_popup(float(one["x"]), float(one["y"]) - 30.0, "+100", Color("#ff6b6b"), false)
					m.sfx.play_pickup(false)
					things.remove_at(i)
				elif float(one["y"]) > low:
					things.remove_at(i)
		"ball":
			for i in range(things.size() - 1, -1, -1):
				var one: Dictionary = things[i]
				one["age"] = float(one["age"]) + delta
				one["spd"] = lerpf(float(one["spd"]), 40.0, minf(1.0, 0.7 * delta))
				one["y"] = float(one["y"]) + (ground * 0.35 - float(one["spd"])) * delta
				_bounce(one, delta, 32.0)
				one["rot"] = float(one["rot"]) + delta * 3.0
				if touch and float(one["spd"]) < 420.0 and absf(float(one["x"]) - m.player_x) < 48.0 and absf(float(one["y"]) - m.player_y) < 64.0:
					one["spd"] = 1150.0
					one["punt"] = int(one["punt"]) + 1
					one["vx"] = clampf((float(one["x"]) - m.player_x) * 7.0, -240.0, 240.0)
					m.score += 200
					m.fill_rage(10.0)
					m.shake = maxf(m.shake, 6.0)
					m._add_popup(float(one["x"]), float(one["y"]) - 46.0, "BOING!", Color("#ffc94d"), false)
					m.sfx.play_shunt()
				if touch and float(one["spd"]) > 420.0:
					for tc: Dictionary in m.traffic:
						if not bool(tc["wrecked"]) and not bool(tc.get("mirror", false)) and absf(float(tc["x"]) - float(one["x"])) < 46.0 and absf(float(tc["y"]) - float(one["y"])) < 62.0:
							tc["vx"] = 420.0 if float(tc["x"]) >= float(one["x"]) else -420.0
							tc["spin_vel"] = 9.0
							m._damage_traffic(tc, 9, "BALL KO")
							one["spd"] = maxf(440.0, float(one["spd"]) * 0.8)
				if float(one["y"]) > low + 40.0 or float(one["y"]) < m._world_bounds().position.y - 260.0 or float(one["age"]) > 25.0:
					things.remove_at(i)
	if (things.is_empty() and truck.is_empty()) or age > 40.0:
		clear()

func _bounce(one: Dictionary, delta: float, r: float) -> void:
	one["x"] = float(one["x"]) + float(one["vx"]) * delta
	if float(one["x"]) < m.ROAD_LEFT + r or float(one["x"]) > m.ROAD_RIGHT - r:
		one["x"] = clampf(float(one["x"]), m.ROAD_LEFT + r, m.ROAD_RIGHT - r)
		one["vx"] = -float(one["vx"])

func _splash(one: Dictionary) -> void:
	m._emit_sparks(float(one["x"]), float(one["y"]), 9, Color("#ff5a5f"))
	m._emit_sparks(float(one["x"]), float(one["y"]), 4, Color("#3f9b4f"))

func mend() -> void:
	for i in range(things.size() - 1, -1, -1):
		if typeof(things[i]) != TYPE_DICTIONARY or not things[i].has_all(["x", "y"]) or not is_finite(float(things[i]["x"]) + float(things[i]["y"]) + float(things[i].get("vx", 0.0)) + float(things[i].get("spd", 0.0)) + float(things[i].get("age", 0.0))):
			things.remove_at(i)
	if not truck.is_empty() and not is_finite(float(truck.get("x", NAN)) + float(truck.get("y", NAN)) + float(truck.get("wait", NAN))):
		truck = {}
	if is_nan(at):
		at = INF
	if not is_finite(age):
		age = 0.0
	if things.size() > 30:
		things.resize(30)

# ─── DRAWING ──────────────────────────────────────────────────────────────────

func draw_ground() -> void:
	if kind == "melons":
		for one: Dictionary in things:
			m._on_bend(float(one["y"]))
			_melon(Vector2(float(one["x"]), float(one["y"])), float(one["rot"]), 11.0)
		if not truck.is_empty():
			m._on_bend(float(truck["y"]))
			_truck(Vector2(float(truck["x"]), float(truck["y"])))
		m._off_bend()

# Over the cars: impalas in the air, and the ball.
func draw_air() -> void:
	for one: Dictionary in things:
		if kind == "leap":
			m._on_bend(float(one["y"]))
			_impala(Vector2(float(one["x"]), float(one["y"])), float(one["age"]))
		elif kind == "ball":
			m._on_bend(float(one["y"]))
			_ball(Vector2(float(one["x"]), float(one["y"])), float(one["rot"]), absf(sin(float(one["age"]) * 5.0)))
	m._off_bend()

func _melon(at_: Vector2, rot: float, r: float) -> void:
	m.draw_circle(at_ + Vector2(3.0, 5.0), r, Color(0, 0, 0, 0.22))
	m.draw_circle(at_, r + 1.8, INK)
	m.draw_circle(at_, r, Color("#4fa35a"))
	for k in 3:
		var x := sin(rot + float(k) * TAU / 3.0) * r * 0.75
		var h := sqrt(maxf(0.0, r * r - x * x)) * 0.9
		m.draw_line(at_ + Vector2(x, -h), at_ + Vector2(x, h), Color("#2c6e3b"), 2.6)
	m.draw_circle(at_ + Vector2(-3.5, -4.0), 2.2, Color(1, 1, 1, 0.45))

func _truck(c: Vector2) -> void:
	m.draw_rect(Rect2(c + Vector2(-17.0, -46.0), Vector2(46.0, 104.0)), Color(0, 0, 0, 0.22))
	for y: float in [-38.0, 24.0]:
		for x: float in [-25.0, 18.0]:
			m.draw_rect(Rect2(c + Vector2(x, y), Vector2(7.0, 18.0)), INK)
	m.draw_rect(Rect2(c + Vector2(-23.0, -52.0), Vector2(46.0, 104.0)), INK)
	m.draw_rect(Rect2(c + Vector2(-20.0, -49.0), Vector2(40.0, 32.0)), Color("#ffc94d"))
	m.draw_rect(Rect2(c + Vector2(-16.0, -43.0), Vector2(32.0, 11.0)), Color("#3a4668"))
	m.draw_rect(Rect2(c + Vector2(-20.0, -13.0), Vector2(40.0, 62.0)), Color("#a8703c"))
	m.draw_rect(Rect2(c + Vector2(-16.0, -9.0), Vector2(32.0, 58.0)), Color("#7d5230"))
	for i in mini(int(truck.get("left", 0)), 11):
		_melon(c + Vector2(-9.0 + 9.0 * float(i % 3), 0.0 + 11.0 * floorf(float(i) / 3.0)), float(i), 6.5)
	m.draw_rect(Rect2(c + Vector2(-20.0, 50.0), Vector2(40.0, 5.0)), Color("#8a5a32")) # the flap hangs open

# From above, running to the right: a long leap, then a short touch of the ground.
func _impala(c: Vector2, t: float) -> void:
	var hop := absf(sin(t * PI))
	var s := 1.0 + 0.34 * hop
	m.draw_circle(c + Vector2(6.0 + 10.0 * hop, 9.0 + 22.0 * hop), 13.0, Color(0, 0, 0, 0.2 - 0.08 * hop))
	c.y -= 10.0 * hop
	var reach := 8.0 + 15.0 * hop
	for side: float in [-1.0, 1.0]:
		m.draw_line(c + Vector2(11.0, 5.0 * side) * s, c + Vector2(11.0 + reach, 7.0 * side) * s, INK, 4.6)
		m.draw_line(c + Vector2(-13.0, 5.0 * side) * s, c + Vector2(-13.0 - reach, 7.0 * side) * s, INK, 4.6)
		m.draw_line(c + Vector2(11.0, 5.0 * side) * s, c + Vector2(10.0 + reach, 7.0 * side) * s, Color("#c98a4b"), 2.4)
		m.draw_line(c + Vector2(-13.0, 5.0 * side) * s, c + Vector2(-12.0 - reach, 7.0 * side) * s, Color("#c98a4b"), 2.4)
	var body := PackedVector2Array()
	for p: Vector2 in [Vector2(-18, -4), Vector2(-10, -8), Vector2(8, -7), Vector2(17, -3), Vector2(17, 3), Vector2(8, 7), Vector2(-10, 8), Vector2(-18, 4)]:
		body.append(c + p * s)
	m.draw_colored_polygon(body, Color("#c98a4b"))
	m.draw_line(c + Vector2(-15.0, 0.0) * s, c + Vector2(13.0, 0.0) * s, Color("#a4622d"), 5.0 * s)
	body.append(body[0])
	m.draw_polyline(body, INK, 2.2)
	m.draw_circle(c + Vector2(-18.0, 0.0) * s, 3.4 * s, CREAM)
	m.draw_circle(c + Vector2(22.0, 0.0) * s, 6.2 * s, INK)
	m.draw_circle(c + Vector2(22.0, 0.0) * s, 4.6 * s, Color("#d79a5a"))
	for side: float in [-1.0, 1.0]: # horns, swept back
		m.draw_polyline(PackedVector2Array([c + Vector2(21.0, 3.0 * side) * s, c + Vector2(15.0, 8.0 * side) * s, c + Vector2(8.0, 7.0 * side) * s]), INK, 2.6)

func _ball(c: Vector2, rot: float, up: float) -> void:
	var r := 30.0 + 8.0 * up
	m.draw_circle(c + Vector2(8.0 + 10.0 * up, 14.0 + 22.0 * up), r * 0.95, Color(0, 0, 0, 0.2))
	c.y -= 14.0 * up
	m.draw_circle(c, r + 2.5, INK)
	var cols: Array[Color] = [Color("#ff6b4a"), CREAM, Color("#ffc94d"), CREAM, Color("#1fb5a8"), CREAM]
	for k in 6:
		var wedge := PackedVector2Array([c])
		for j in 7:
			wedge.append(c + Vector2.from_angle(rot + (float(k) + float(j) / 6.0) * TAU / 6.0) * r)
		m.draw_colored_polygon(wedge, cols[k])
	m.draw_circle(c, r * 0.2, CREAM)
	m.draw_circle(c + Vector2(-r * 0.4, -r * 0.45), r * 0.14, Color(1, 1, 1, 0.7))
