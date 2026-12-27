extends RefCounted

# People. Fans who wave, fruit stalls and goats beside the road, and now and then someone who crosses.
# Nobody is ever hurt: everyone jumps clear of every car. Driving straight at someone costs points.
# Bad guys cross too. Bump one and the loot is yours.
# Solo only. They roll their own dice, so they never change which cars and hazards a race has.

const INK := Color("#1a2340")
const CREAM := Color("#fff3d6")
const CORAL := Color("#ff6b4a")
const SUN := Color("#ffc94d")
const SKINS: Array[Color] = [Color("#6b4226"), Color("#8d5a3b"), Color("#4e2f1c"), Color("#c98f66")]
const SHIRTS: Array[Color] = [Color("#ff6b4a"), Color("#1fb5a8"), Color("#ffc94d"), Color("#fff3d6"), Color("#a03c8e"), Color("#3f7fd0")]
const BAD: Array[String] = ["thief", "minister"]
const CRIES := {"person": ["HEY!", "WATCH IT!", "MY FOOT!", "I WALK HERE!"], "thief": ["NOT MINE!", "MY LOOT!"], "minister": ["VOTE FOR ME!", "NO COMMENT!"]}
const FINE := 300
const LOOT := 800
const BODY := 32.0 # the least room between the middle of a car and a person
const MOST := 14

var m # the game
var dice := RandomNumberGenerator.new()
var folk: Array = [] # {kind, x, y, dir, pace, jump, to, seen, skin, shirt, age}
var next_group := 0.0
var next_cross := 0.0
var scares := 0
var caught := 0

func _init(game) -> void:
	m = game

func start() -> void:
	dice.seed = hash(m.rng.seed) + 67
	folk.clear()
	scares = 0
	caught = 0
	plan_ahead()

func plan_ahead() -> void:
	next_group = m.distance + dice.randf_range(120.0, 400.0)
	next_cross = m.distance + dice.randf_range(500.0, 900.0)

func _land_ok() -> bool:
	if m.eras.here != "":
		return false
	return not m.scenery.land(m._style()) in ["grid", "bridge", "tunnel", "karoo", "dunes", "chalk", "stilts", "bones", "ghost", "deadvlei", "bai"]

func _one(kind: String, x: float, y: float) -> Dictionary:
	var one := {"kind": kind, "x": x, "y": y, "dir": 1.0, "pace": 0.0, "jump": 0.0, "to": x, "seen": false, "skin": SKINS[dice.randi_range(0, 3)], "shirt": SHIRTS[dice.randi_range(0, 5)], "age": dice.randf_range(0.0, 3.0), "look": dice.randi_range(0, 2)}
	folk.append(one)
	return one

func group(y: float) -> void:
	var edge: float = m.ROAD_LEFT
	var who := dice.randi_range(0, 2)
	if who == 2 and m.scenery.land(m._style()) in ["avenue", "square", "medina", "blue"]: # no goats in New York
		who = 0
	match who:
		0:
			for i in 3:
				_one("fan", edge - 20.0 - 6.0 * float(i % 2), y + float(i) * 29.0)
		1:
			_one("stall", edge - 60.0, y)
			_one("fan", edge - 30.0, y + 6.0)
		2:
			for i in 2:
				_one("goat", edge - 28.0 - 20.0 * float(i), y + float(i) * 26.0)
	for item: Dictionary in m.roadside_items: # make room
		if absf(float(item["y"]) - y - 20.0) < 62.0 and str(item["kind"]) != "streetlight":
			item["offset"] = maxf(float(item["offset"]), 96.0)

func cross(y: float, kind := "") -> Dictionary:
	if kind == "":
		kind = "person" if dice.randf() < 0.6 else BAD[dice.randi_range(0, 1)]
	var one := _one(kind, 0.0, y)
	one["dir"] = 1.0 if dice.randf() < 0.5 else -1.0
	one["pace"] = 70.0 if kind == "person" else 105.0
	one["x"] = 270.0 - float(one["dir"]) * dice.randf_range(20.0, 150.0)
	return one

func step(delta: float, dy: float) -> void:
	if m.duel.versus:
		return
	mend()
	var top: float = m._world_bounds().position.y
	var quiet: bool = _land_ok() and folk.size() < MOST - 3 and m.distance < m.stage_len - 160.0
	if m.distance >= next_group:
		next_group = m.distance + dice.randf_range(380.0, 720.0)
		if quiet:
			group(top - 90.0)
	if m.distance >= next_cross:
		next_cross = m.distance + dice.randf_range(620.0, 1100.0)
		if quiet and (m.endless or m.level > 0) and not bool(m.boss.get("active", false)) and not m.sprint.busy() and m.guests.who == "" and not m.herd.busy() and not m.eras.busy() and _open(top - 60.0):
			cross(top - 60.0)
	_move(delta, dy)

func coast(delta: float, dy: float) -> void:
	_move(delta, dy)

# No car near the place where someone steps onto the road.
func _open(y: float) -> bool:
	for tc: Dictionary in m.traffic:
		if absf(float(tc["y"]) - y) < 260.0:
			return false
	return true

func _move(delta: float, dy: float) -> void:
	var low: float = m._world_bounds().end.y + 80.0
	for i in range(folk.size() - 1, -1, -1):
		var one: Dictionary = folk[i]
		one["y"] = float(one["y"]) + dy
		one["age"] = float(one["age"]) + delta
		one["jump"] = maxf(0.0, float(one["jump"]) - delta)
		if float(one["y"]) > low:
			folk.remove_at(i)
			continue
		var kind := str(one["kind"])
		if kind == "stall":
			continue
		if float(one["pace"]) == 0.0: # beside the road
			if m.player_x < m.ROAD_LEFT + 8.0 and absf(float(one["y"]) - m.player_y) < 210.0:
				one["x"] = move_toward(float(one["x"]), m.ROAD_LEFT - 74.0, 260.0 * delta)
			continue
		if float(one["jump"]) > 0.0:
			one["x"] = move_toward(float(one["x"]), float(one["to"]), 460.0 * delta)
		else:
			one["x"] = float(one["x"]) + float(one["dir"]) * float(one["pace"]) * delta
		if m.state == m.State.PLAYING:
			_meet_player(one, kind)
		for tc: Dictionary in m.traffic:
			_dodge(one, float(tc["x"]), float(tc["y"]), 120.0)
		for r: Dictionary in m.robots.robots:
			_dodge(one, float(r["x"]), float(r["y"]), 120.0)

func _meet_player(one: Dictionary, kind: String) -> void:
	var ahead: float = m.player_y - float(one["y"])
	var off := absf(float(one["x"]) - m.player_x)
	if kind in BAD:
		if not bool(one["seen"]) and absf(ahead) < 52.0 and off < 34.0:
			one["seen"] = true
			caught += 1
			m.score += LOOT
			m.boost = minf(100.0, m.boost + 15.0)
			m._emit_sparks(float(one["x"]), float(one["y"]), 16, SUN)
			m._add_popup(m.player_x, m.player_y - 76.0, "+%d" % LOOT, SUN, false)
			_cry(one, kind)
			m.sfx.play_star()
	elif not bool(one["seen"]) and ahead > 0.0 and ahead < 190.0 and off < 27.0:
		one["seen"] = true
		scares += 1
		m.score = maxi(0, m.score - FINE)
		m.combo = 0
		m._add_popup(m.player_x, m.player_y - 76.0, "-%d" % FINE, CORAL, false)
		_cry(one, kind)
		m.sfx.play_horn()
	_dodge(one, m.player_x, m.player_y, 70.0 if kind in BAD else 190.0)

func _cry(one: Dictionary, kind: String) -> void:
	var words: Array = CRIES[kind]
	m._add_popup(float(one["x"]), float(one["y"]) - 30.0, str(words[dice.randi_range(0, words.size() - 1)]), CREAM, true)

# Out of the way of a car, to the side that is nearer. Never under it.
func _dodge(one: Dictionary, cx: float, cy: float, reach: float) -> void:
	var off := float(one["x"]) - cx
	var gap := absf(float(one["y"]) - cy)
	if gap > reach or absf(off) > 44.0:
		return
	var way := 1.0 if off >= 0.0 else -1.0
	if cx + way * 60.0 > m.ROAD_RIGHT + 24.0:
		way = -1.0
	if float(one["jump"]) <= 0.0:
		one["jump"] = 0.45
		one["dir"] = way
		one["to"] = cx + way * 62.0
	if gap < 50.0 and absf(off) < BODY:
		one["x"] = cx + way * BODY

func mend() -> void:
	for i in range(folk.size() - 1, -1, -1):
		var one: Variant = folk[i]
		if typeof(one) != TYPE_DICTIONARY or not one.has_all(["kind", "x", "y", "dir", "pace", "jump", "to", "seen", "skin", "shirt", "age", "look"]) or not is_finite(float(one["x"]) + float(one["y"]) + float(one["to"]) + float(one["jump"]) + float(one["age"])):
			folk.remove_at(i)
	if folk.size() > MOST:
		folk.resize(MOST)
	if not is_finite(next_group + next_cross) or next_cross > m.distance + 5000.0 or next_group > m.distance + 5000.0:
		plan_ahead()

# ─── DRAWING ──────────────────────────────────────────────────────────────────

func draw() -> void:
	for one: Dictionary in folk:
		m._on_bend(float(one["y"]))
		var at := Vector2(float(one["x"]), float(one["y"]))
		match str(one["kind"]):
			"stall": _stall(at, one["shirt"])
			"goat": _goat(at, one)
			_: _person(at, one)
	m._off_bend()

# Seen from above, like the cars: shoulders, head, and what they carry.
func _person(at: Vector2, one: Dictionary) -> void:
	var kind := str(one["kind"])
	var age := float(one["age"])
	var air := sin(clampf(float(one["jump"]) / 0.45, 0.0, 1.0) * PI) * 9.0
	var shirt: Color = one["shirt"]
	var skin: Color = one["skin"]
	if kind == "thief":
		shirt = Color("#f1efe6")
	elif kind == "minister":
		shirt = Color("#2b3350")
	m.draw_rect(Rect2(at.x - 8.0 + air * 0.5, at.y - 3.0 + air, 18.0, 10.0), Color(0, 0, 0, 0.2))
	var c := at - Vector2(0.0, air)
	var walk := sin(age * 11.0) * 4.0 if float(one["pace"]) > 0.0 else 0.0
	if walk != 0.0 or air > 0.0: # shoes
		m.draw_rect(Rect2(c.x - 6.0, c.y - 3.0 + walk, 5.0, 7.0), INK)
		m.draw_rect(Rect2(c.x + 1.0, c.y - 3.0 - walk, 5.0, 7.0), INK)
	if kind == "fan" or air > 0.0: # arms in the air
		var wave := sin(age * 9.0) * 3.0
		m.draw_rect(Rect2(c.x - 14.0, c.y - 14.0 + wave, 5.0, 12.0), skin)
		m.draw_rect(Rect2(c.x + 9.0, c.y - 14.0 - wave, 5.0, 12.0), skin)
	m.draw_rect(Rect2(c.x - 13.0, c.y - 7.0, 26.0, 14.0), INK)
	m.draw_rect(Rect2(c.x - 11.0, c.y - 5.0, 22.0, 10.0), shirt)
	if kind == "thief":
		for k in 4:
			m.draw_rect(Rect2(c.x - 10.0 + float(k) * 6.0, c.y - 5.0, 3.0, 10.0), INK)
	elif kind == "minister":
		m.draw_rect(Rect2(c.x - 2.0, c.y - 4.0, 4.0, 8.0), CORAL)
	var head := c - Vector2(0.0, 1.0)
	var look := 0 if kind in BAD else int(one["look"])
	if look == 1: # a straw hat
		m.draw_circle(head, 9.5, INK)
		m.draw_circle(head, 8.0, Color("#e6c06a"))
		m.draw_circle(head, 4.6, Color("#c99a45"))
	elif look == 2: # a headscarf
		var scarf := CORAL if shirt != CORAL else SUN
		m.draw_circle(head, 7.6, INK)
		m.draw_circle(head, 6.0, scarf)
		m.draw_rect(Rect2(head.x - 2.0, head.y + 3.0, 4.0, 6.0), scarf.darkened(0.2))
	else:
		m.draw_circle(head, 7.2, INK)
		m.draw_circle(head, 5.6, Color("#241a1f") if kind != "minister" else skin)
	if kind == "thief": # the mask
		m.draw_rect(Rect2(c.x - 5.0, c.y - 5.0, 10.0, 3.0), CORAL)
	elif kind == "minister": # what is left of his hair
		m.draw_arc(c - Vector2(0.0, 1.0), 4.6, 0.3, PI - 0.3, 8, Color("#d8dbe2"), 2.4)
	elif look != 1:
		m.draw_rect(Rect2(c.x - 3.5, c.y - 7.0, 7.0, 3.0), skin)
	if kind in BAD and not bool(one["seen"]): # the sack
		m.draw_circle(c + Vector2(-13.0 * float(one["dir"]), 2.0), 9.5, INK)
		m.draw_circle(c + Vector2(-13.0 * float(one["dir"]), 2.0), 7.6, SUN)
		m.draw_rect(Rect2(c.x - 13.0 * float(one["dir"]) - 2.0, c.y - 2.0, 4.0, 8.0), Color("#a8741f"))

func _goat(at: Vector2, one: Dictionary) -> void:
	var nod := sin(float(one["age"]) * 3.0) * 1.5
	var coat := Color("#f4ece0") if one["shirt"] == SHIRTS[0] or one["shirt"] == SHIRTS[3] else Color("#9a6a45")
	m.draw_rect(Rect2(at.x - 5.0, at.y - 7.0, 14.0, 20.0), Color(0, 0, 0, 0.18))
	m.draw_rect(Rect2(at.x - 7.0, at.y - 10.0, 14.0, 20.0), INK)
	m.draw_rect(Rect2(at.x - 5.0, at.y - 8.0, 10.0, 16.0), coat)
	m.draw_rect(Rect2(at.x - 5.0, at.y - 18.0 + nod, 10.0, 11.0), INK)
	m.draw_rect(Rect2(at.x - 3.0, at.y - 16.0 + nod, 6.0, 8.0), coat.darkened(0.12))
	for side: float in [-6.0, 4.0]:
		m.draw_rect(Rect2(at.x + side, at.y - 14.0 + nod, 2.0, 6.0), Color("#5a4632"))

# A striped roof, with fruit in front.
func _stall(at: Vector2, col: Color) -> void:
	m.draw_rect(Rect2(at.x - 18.0, at.y - 16.0, 44.0, 44.0), Color(0, 0, 0, 0.18))
	m.draw_rect(Rect2(at.x - 22.0, at.y - 22.0, 44.0, 44.0), INK)
	for k in 5:
		m.draw_rect(Rect2(at.x - 20.0 + float(k) * 8.0, at.y - 20.0, 8.0, 30.0), col if k % 2 == 0 else (CREAM if col != CREAM else CORAL))
	m.draw_rect(Rect2(at.x - 20.0, at.y + 10.0, 40.0, 10.0), Color("#8d6538"))
	for k in 5:
		m.draw_circle(Vector2(at.x - 16.0 + float(k) * 8.0, at.y + 15.0), 3.4, [Color("#ff9d3d"), Color("#e2483d"), Color("#7bbf4a")][k % 3])
