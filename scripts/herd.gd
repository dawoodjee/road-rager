extends RefCounted

# Elephants crossing the road in the game park: two big ones and a calf, in a line, from the bush to the river.
# Nobody runs into an elephant. Cars brake for them, and if you do not, you are pushed aside and lose time, never life.
# There is always room to pass in front or behind.

const INK := Color("#1a2340")
const HIDE := Color("#8d8f98")
const SIZES: Array[float] = [1.0, 0.92, 0.55]
const LINE: Array[float] = [0.0, 75.0, 130.0] # how far each walks behind the first
const PACE := 46.0
const LONG := 31.0 # half an elephant, along the way it walks
const WIDE := 18.0

var m # the game
var dice := RandomNumberGenerator.new()
var herd: Array = [] # {x, y, size, age}
var next := 0.0
var bumps := 0
var crossings := 0
var toot := 0.0

func _init(game) -> void:
	m = game

func start() -> void:
	dice.seed = hash(m.rng.seed) + 131
	herd.clear()
	bumps = 0
	crossings = 0
	next = dice.randf_range(500.0, 800.0) if bool(m.level_rules.get("herd", false)) and not m.duel.versus else INF

func busy() -> bool:
	return not herd.is_empty()

func arrive(y: float) -> void:
	crossings += 1
	var x: float = m.ROAD_LEFT + dice.randf_range(20.0, 150.0)
	for i in 3:
		herd.append({"x": x - LINE[i], "y": y + (10.0 if i == 2 else 0.0), "size": SIZES[i], "age": dice.randf_range(0.0, 3.0)})

func step(delta: float, dy: float) -> void:
	mend()
	toot = maxf(0.0, toot - delta)
	if m.distance >= next:
		var top: float = m._world_bounds().position.y - 80.0
		var share: float = m.distance / m.stage_len
		var clear: bool = not bool(m.boss.get("active", false)) and absf(share - m.boss_at) > 0.09 and share < 0.93 and not m.sprint.busy() and m.guests.who == "" and m.robots.robots.is_empty()
		next = m.distance + (dice.randf_range(800.0, 1150.0) if clear else 90.0)
		if clear:
			arrive(top)
	_move(delta, dy)
	if m.state == m.State.PLAYING:
		_meet_player(delta)
	_hold_cars(delta)

func coast(delta: float, dy: float) -> void:
	_move(delta, dy)
	_hold_cars(delta)

func _move(delta: float, dy: float) -> void:
	var low: float = m._world_bounds().end.y + 90.0
	var wait := false # one waits, all wait
	for one: Dictionary in herd:
		var front := float(one["x"]) + LONG * float(one["size"])
		if absf(float(one["y"]) - m.player_y) < 70.0 and m.player_x - 18.0 > front - 6.0 and m.player_x - 18.0 < front + 12.0:
			wait = true
		for tc: Dictionary in m.traffic:
			var edge := float(tc["x"]) - float(tc["w"]) * 0.5
			if absf(float(one["y"]) - float(tc["y"])) < 24.0 + float(tc["h"]) * 0.5 and edge > front - 6.0 and edge < front + 12.0:
				wait = true
	for i in range(herd.size() - 1, -1, -1):
		var one: Dictionary = herd[i]
		one["y"] = float(one["y"]) + dy
		if not wait:
			one["age"] = float(one["age"]) + delta
			one["x"] = float(one["x"]) + PACE * delta
		if float(one["y"]) > low:
			herd.remove_at(i)

# The way round that is shorter and has room: -1 behind them, 1 in front.
func _way_round() -> float:
	var behind := INF
	var front := -INF
	for one: Dictionary in herd:
		behind = minf(behind, float(one["x"]) - LONG * float(one["size"]) - 17.0)
		front = maxf(front, float(one["x"]) + LONG * float(one["size"]) + 17.0)
	if behind < m.ROAD_LEFT + 24.0:
		return 1.0
	if front > m.ROAD_RIGHT - 24.0:
		return -1.0
	return -1.0 if m.player_x - behind < front - m.player_x else 1.0

func _meet_player(delta: float) -> void:
	for one: Dictionary in herd:
		var size := float(one["size"])
		var px: float = LONG * size + 16.0 - absf(float(one["x"]) - m.player_x)
		var py: float = WIDE * size + 30.0 - absf(float(one["y"]) - m.player_y)
		if px <= 0.0 or py <= 0.0:
			continue
		var side := _way_round()
		var out: float = 1.0 if m.player_x >= float(one["x"]) else -1.0
		m.boosting = false
		m.speed = minf(m.speed, 45.0)
		if px < py and out == side: # a brush past the end of the line
			m.player_x += side * px
		else: # head on: the bumper stops here, and the car slides round
			var push: float = py if m.player_y >= float(one["y"]) else -py
			for other: Dictionary in herd:
				other["y"] = float(other["y"]) - push
			m.player_x += side * 460.0 * delta
		m.player_x = clampf(m.player_x, m.left_limit(), m.ROAD_RIGHT - 22.0)
		m.player_vx = side * maxf(60.0, absf(m.player_vx) * 0.5)
		if toot <= 0.0:
			toot = 1.2
			bumps += 1
			m.combo = 0
			m._add_popup(float(one["x"]), float(one["y"]) - 40.0, "TOOOT!", Color("#fff3d6"), false)
			m.sfx.play_horn()
			m.shake = maxf(m.shake, 5.0)
		return

# After cars have pushed each other about: still nobody under an elephant.
func keep_out() -> void:
	for one: Dictionary in herd:
		for tc: Dictionary in m.traffic:
			if bool(tc.get("mirror", false)):
				continue
			var room := WIDE * float(one["size"]) + float(tc["h"]) * 0.5 + 4.0
			var gap := float(tc["y"]) - float(one["y"])
			if absf(gap) < room and absf(float(tc["x"]) - float(one["x"])) < LONG * float(one["size"]) + float(tc["w"]) * 0.5:
				tc["y"] = float(one["y"]) + (room if gap > -room * 0.5 else -room)

# Cars see them early and brake. None ever gets past the bumper.
func _hold_cars(delta: float) -> void:
	for tc: Dictionary in m.traffic:
		if bool(tc.get("mirror", false)):
			continue
		var held := false
		for one: Dictionary in herd:
			var size := float(one["size"])
			var room := WIDE * size + float(tc["h"]) * 0.5 + 4.0
			var gap := float(tc["y"]) - float(one["y"])
			var near := absf(float(tc["x"]) - float(one["x"])) < LONG * size + float(tc["w"]) * 0.5 + 6.0
			var soon := float(one["x"]) < float(tc["x"]) and float(tc["x"]) - float(one["x"]) < LONG * size + float(tc["w"]) * 0.5 + 60.0
			if near and gap <= -room * 0.5 and gap > -room: # it was shoved, and is already past
				tc["y"] = float(one["y"]) - room
				continue
			if gap <= -room * 0.5 or gap > 420.0 or not (near or soon):
				continue
			if gap >= room - 1.0 or not near:
				held = held or gap > room * 0.5
			if near and gap < room:
				tc["y"] = float(one["y"]) + room
				tc["spd"] = 0.0
				held = true
		if held and not bool(tc["wrecked"]):
			if not tc.has("cruise"):
				tc["cruise"] = maxf(120.0, float(tc["spd"]))
			tc["spd"] = move_toward(float(tc["spd"]), 0.0, 330.0 * delta)
			tc["brake_flash"] = 0.2
		elif tc.has("cruise"):
			tc["spd"] = move_toward(float(tc["spd"]), float(tc["cruise"]), 160.0 * delta)
			if float(tc["spd"]) >= float(tc["cruise"]) - 1.0:
				tc.erase("cruise")

func mend() -> void:
	for i in range(herd.size() - 1, -1, -1):
		if typeof(herd[i]) != TYPE_DICTIONARY or not herd[i].has_all(["x", "y", "size", "age"]) or not is_finite(float(herd[i]["x"]) + float(herd[i]["y"]) + float(herd[i]["age"])):
			herd.remove_at(i)
	if herd.size() > 6:
		herd.resize(6)
	if is_nan(next) or not is_finite(toot):
		next = m.distance + 500.0
		toot = 0.0

func draw() -> void:
	for one: Dictionary in herd:
		m._on_bend(float(one["y"]))
		draw_one(Vector2(float(one["x"]), float(one["y"])), float(one["size"]) * 1.12, float(one["age"]))
	m._off_bend()

# From above, walking to the right.
func draw_one(at: Vector2, s: float, age: float) -> void:
	var sway := sin(age * 3.4)
	m.draw_circle(at + Vector2(-3.0, 9.0) * s, 21.0 * s, Color(0, 0, 0, 0.18))
	for k in 4: # feet
		var foot := Vector2(-17.0 if k < 2 else 9.0, -15.0 if k % 2 == 0 else 15.0) + Vector2((sway if k in [0, 3] else -sway) * 4.0, 0.0)
		m.draw_circle(at + foot * s, 6.0 * s, INK)
	m.draw_line(at + Vector2(-24.0, 0.0) * s, at + Vector2(-35.0, sway * 5.0) * s, INK, 3.0 * s) # tail
	m.draw_circle(at + Vector2(-10.0, 0.0) * s, 18.0 * s, INK)
	m.draw_circle(at + Vector2(4.0, 0.0) * s, 17.0 * s, INK)
	m.draw_circle(at + Vector2(-10.0, 0.0) * s, 15.5 * s, HIDE)
	m.draw_circle(at + Vector2(4.0, 0.0) * s, 14.5 * s, HIDE)
	m.draw_line(at + Vector2(-20.0, 0.0) * s, at + Vector2(6.0, 0.0) * s, HIDE.lightened(0.14), 6.0 * s)
	for side: float in [-1.0, 1.0]: # ears that flap
		var ear := PackedVector2Array()
		for p: Vector2 in [Vector2(20, 5), Vector2(15, 14), Vector2(6, 21 + sway * 2.0), Vector2(4, 13), Vector2(10, 5)]:
			ear.append(at + Vector2(p.x, p.y * side) * s)
		m.draw_colored_polygon(ear, HIDE.darkened(0.2))
		ear.append(ear[0])
		m.draw_polyline(ear, INK, 2.0)
		m.draw_line(at + Vector2(27.0, 5.0 * side) * s, at + Vector2(37.0, 7.0 * side) * s, Color("#fff3d6"), 3.0 * s) # tusks
	m.draw_circle(at + Vector2(20.0, 0.0) * s, 11.5 * s, INK)
	m.draw_circle(at + Vector2(20.0, 0.0) * s, 9.5 * s, HIDE.lightened(0.06))
	var trunk := PackedVector2Array([at + Vector2(27.0, 0.0) * s, at + Vector2(37.0, sway * 2.0) * s, at + Vector2(45.0, sway * 7.0) * s])
	m.draw_polyline(trunk, INK, 8.0 * s)
	m.draw_polyline(trunk, HIDE, 5.0 * s)
