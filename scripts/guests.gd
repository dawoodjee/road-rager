extends RefCounted

# Rare visitors on the African roads. Now and then one turns up, helps you, and leaves.
#
# Nyami Nyami, the river spirit of the Zambezi: rises beside the road, and its wave clears the road ahead.
# The lightning bird of southern African stories: circles over the road and strikes the cars in front of you.
# A time traveller: arrives in a flash, drops something useful, and is gone again.
#
# They roll their own dice, so they never change which cars and hazards a race has. Solo races only.

const Legends := preload("res://scripts/legends.gd") # the heroes and villains
const INK := Color("#1a2340")
const CREAM := Color("#fff3d6")
const CORAL := Color("#ff6b4a")
const SUN := Color("#ffc94d")
const FOAM := Color("#e9fdf8")
const NAMES := {"nyami": ["NYAMI NYAMI", "THE RIVER HELPS YOU"], "bird": ["LIGHTNING BIRD", "LOOK UP"], "time": ["TIME TRAVELLER", "WRONG CENTURY"]}
const STAY := {"nyami": 5.0, "bird": 5.2, "time": 2.6}
const ODDS := 0.55 # on each road

var m # the game
var dice := RandomNumberGenerator.new()
var legends
var who := "" # who is here now
var next := "" # who comes on this road
var at_share := 0.0
var t := 0.0 # how long the visitor has been here
var x := 0.0
var y := 0.0
var wave_y := 0.0
var hits := 0
var bolt := PackedVector2Array()
var bolt_time := 0.0
var trail: Array = [] # burning tyre tracks: {x, y, life}

func _init(game) -> void:
	m = game
	legends = Legends.new(game, dice)

func start() -> void:
	dice.seed = hash(m.rng.seed) + 19
	clear()
	plan_ahead()

func clear() -> void:
	who = ""
	next = ""
	legends.clear()
	bolt_time = 0.0
	trail.clear()

func plan_ahead() -> void:
	next = ""
	if m.level_rules.has("guest") and not m.duel.versus and not m.endless: # this road has its own
		next = str(m.level_rules["guest"])
		at_share = 0.42
		return
	if m.duel.versus or (not m.endless and m.level < 4) or dice.randf() > ODDS:
		return
	next = str(["nyami", "bird", "time", "pothole", "gravity", "spider", "toko"][dice.randi_range(0, 6)])
	at_share = dice.randf_range(0.25, 0.6)

func arrive(id: String) -> void:
	who = id
	t = 0.0
	hits = 0
	x = 270.0
	y = m.player_y
	if id == "time":
		x = m._lane_center(_free_lane())
		y = m.player_y - 330.0
		m._emit_sparks(x, y, 18, CREAM)
	if Legends.NAMES.has(id):
		legends.arrive(id)
	var words: Array = Legends.NAMES.get(id, NAMES.get(id, ["", ""]))
	m.takedown_banner_text = words[0]
	m.takedown_banner_sub = words[1]
	m.takedown_banner_timer = 1.8
	m.sfx.play_long_view()

# A lane with nobody in it ahead, or -1.
func _free_lane() -> int:
	for lane: int in [1, 2, 0, 3]:
		var free := true
		for tc: Dictionary in m.traffic:
			if absf(float(tc["x"]) - m._lane_center(lane)) < 60.0 and float(tc["y"]) < m.player_y - 60.0:
				free = false
		if free:
			return lane
	return -1

func step(delta: float, dy: float) -> void:
	if m.duel.versus:
		return
	mend()
	_fade(delta, dy)
	if who == "":
		if next != "" and m.distance / m.stage_len >= at_share and not bool(m.boss.get("active", false)) and (next != "time" or _free_lane() >= 0) and not m.sprint.busy() and not m.surprise.busy():
			arrive(next)
			next = ""
		return
	t += delta
	match who:
		"nyami": _nyami(delta)
		"bird": _bird()
		"time": _time(delta)
		_:
			if legends.step(who, t, delta):
				t = 99.0
	if t >= float(Legends.STAY.get(who, STAY.get(who, 0.0))):
		who = ""

func coast(delta: float, dy: float) -> void:
	_fade(delta, dy)
	who = ""

func _fade(delta: float, dy: float) -> void:
	legends.scroll(delta, dy)
	bolt_time = maxf(0.0, bolt_time - delta)
	for i in range(trail.size() - 1, -1, -1):
		trail[i]["y"] = float(trail[i]["y"]) + dy
		trail[i]["life"] = float(trail[i]["life"]) - delta
		if float(trail[i]["life"]) <= 0.0:
			trail.remove_at(i)

func _nyami(delta: float) -> void:
	y = m.player_y - 150.0 + sin(t * 1.6) * 26.0
	x = minf(m.ROAD_RIGHT + 56.0, m.W + m._ox() - maxf(m.bend_at(y), m.bend_at(y + 200.0)) - 34.0) # all of it on the screen
	if t < 1.6:
		wave_y = m.player_y - 60.0
		return
	if hits == 0:
		hits = 1
		m.sfx.play_boost(true)
	wave_y -= 520.0 * delta # the wave runs up the road ahead of you
	for i in range(m.hazards.size() - 1, -1, -1):
		var hz: Dictionary = m.hazards[i]
		if absf(float(hz["y"]) - wave_y) < 40.0:
			m._emit_smoke(float(hz["x"]), float(hz["y"]), 2, 8.0)
			m.hazards.remove_at(i)
			m.score += 50

func _bird() -> void:
	x = 270.0 + sin(t * 1.9 - 1.2) * 150.0
	y = m.player_y - 330.0 + cos(t * 3.1) * 34.0 + maxf(0.0, t - 4.3) * -700.0 + maxf(0.0, 0.7 - t) * 700.0
	if hits < 3 and t > 1.3 + float(hits) * 1.0:
		hits += 1
		var best := {}
		var near := 520.0
		for tc: Dictionary in m.traffic:
			var ahead: float = m.player_y - float(tc["y"])
			if ahead > 70.0 and ahead < near and not bool(tc["wrecked"]) and not m.GameData.spared(tc):
				near = ahead
				best = tc
		if best.is_empty():
			return
		var to := Vector2(float(best["x"]), float(best["y"]))
		bolt.clear()
		for i in 7:
			var p := Vector2(x, y).lerp(to, float(i) / 6.0)
			bolt.append(p + (Vector2(dice.randf_range(-15.0, 15.0), 0.0) if i > 0 and i < 6 else Vector2.ZERO))
		bolt_time = 0.22
		m._damage_traffic(best, 9, "STRUCK!")

func _time(delta: float) -> void:
	y -= 40.0 * delta if t < 0.9 else (40.0 + 900.0 * (t - 0.9)) * delta
	if hits == 0 and t > 0.8:
		hits = 1
		var kind := "repair" if m.hearts < 3.5 else ("energy" if m.energy < 50.0 else "nitro")
		m.pickups.append({"kind": kind, "x": x, "y": y + 60.0, "is_ev": m._is_ev(), "w": 46.0, "h": 52.0, "pulse": 0.0})
	if t > 0.9 and trail.size() < 80:
		for side: float in [-11.0, 11.0]:
			trail.append({"x": x + side, "y": y + 30.0, "life": 1.3})

# Strange numbers never stay.
func mend() -> void:
	legends.mend()
	if not is_finite(t + x + y + wave_y + bolt_time + at_share) or (who != "" and not NAMES.has(who) and not Legends.NAMES.has(who)):
		clear()
		t = 0.0
		x = 0.0
		y = 0.0
		wave_y = 0.0
		at_share = 0.0

# ─── DRAWING ──────────────────────────────────────────────────────────────────

func draw_ground() -> void:
	legends.draw_ground()
	for one: Dictionary in trail:
		m._on_bend(float(one["y"]))
		var life := clampf(float(one["life"]), 0.0, 1.0)
		var wide := 3.0 + 6.0 * life
		var at := Vector2(float(one["x"]) - wide * 0.5, float(one["y"]))
		m.draw_rect(Rect2(at, Vector2(wide, 21.0)), Color(CORAL, 0.75 * life))
		m.draw_rect(Rect2(at + Vector2(wide * 0.28, 0.0), Vector2(wide * 0.44, 21.0)), Color(SUN, life))
	if who == "nyami":
		_draw_wave()
		_draw_nyami()
	m._off_bend()

func _draw_wave() -> void:
	if t < 1.6 or wave_y < m._world_bounds().position.y - 60.0:
		return
	m._on_bend(wave_y)
	for k in 3: # curling foam, in three thin bands
		var line := PackedVector2Array()
		for i in 24:
			var wx: float = m.ROAD_LEFT + float(i) * m.ROAD_W / 23.0
			line.append(Vector2(wx, wave_y + float(k) * 11.0 + sin(wx * 0.045 + t * 7.0 + float(k)) * 6.0))
		m.draw_polyline(line, Color(FOAM, 0.85 - 0.25 * float(k)), 6.0 - 1.5 * float(k))

# A long body that rolls through the water, with the head of a fish.
func _draw_nyami() -> void:
	var up := clampf(minf(t * 1.6, (float(STAY["nyami"]) - t) * 1.6), 0.0, 1.0)
	if up <= 0.08: # too small to draw
		return
	var scale := Color("#1f7a6d")
	for i in range(15, -1, -1):
		var by := y + 16.0 + float(i) * 13.0
		var roll := sin(t * 4.2 - float(i) * 0.62)
		var r := lerpf(12.0, 4.0, float(i) / 15.0) * up
		m._on_bend(by)
		var c := Vector2(x + roll * 11.0, by)
		if roll < -0.72: # this part is under water
			m.draw_arc(c, r + 3.0, 0.0, TAU, 14, Color(FOAM, 0.4 * up), 1.5)
			continue
		m.draw_circle(c + Vector2(0.0, 3.0), r + 2.0, Color(INK, 0.35 * up))
		m.draw_circle(c, r + 2.0, INK)
		m.draw_circle(c, r, scale if i % 2 == 0 else scale.lightened(0.16))
		m.draw_circle(c + Vector2(-r * 0.3, 0.0), r * 0.34, SUN)
	m._on_bend(y)
	var h := Vector2(x + sin(t * 4.2) * 9.0, y)
	var shape := func(pts: Array[Vector2], col: Color) -> void:
		var poly := PackedVector2Array()
		for p in pts:
			poly.append(h + p * up)
		m.draw_colored_polygon(poly, col)
	shape.call([Vector2(-26, 14), Vector2(-12, -2), Vector2(-10, 16)] as Array[Vector2], CORAL) # fins
	shape.call([Vector2(26, 14), Vector2(12, -2), Vector2(10, 16)] as Array[Vector2], CORAL)
	shape.call([Vector2(-16, 14), Vector2(-17, -4), Vector2(-9, -24), Vector2(9, -24), Vector2(17, -4), Vector2(16, 14), Vector2(0, 20)] as Array[Vector2], INK)
	shape.call([Vector2(-13, 12), Vector2(-14, -4), Vector2(-7, -21), Vector2(7, -21), Vector2(14, -4), Vector2(13, 12), Vector2(0, 17)] as Array[Vector2], scale)
	shape.call([Vector2(-6, -21), Vector2(6, -21), Vector2(4, -15), Vector2(-4, -15)] as Array[Vector2], CREAM)
	for side: float in [-1.0, 1.0]:
		m.draw_circle(h + Vector2(8.0 * side, -5.0) * up, 4.2 * up, CREAM)
		m.draw_circle(h + Vector2(8.5 * side, -6.0) * up, 2.0 * up, INK)

func draw_air() -> void:
	legends.draw_air(who, t)
	if who == "bird":
		m._on_bend(y)
		_draw_bird()
	elif who == "time":
		m._on_bend(y)
		m._draw_car_shape(x, y, 36.0, 64.0, Color("#c3ccd9"), Color("#22304f"), 0.0, true, true, "sport", false, false, false, t > 0.9)
		if t < 0.35 or t > 2.2: # the flash it travels in
			var glow := clampf(1.0 - (t / 0.35 if t < 0.35 else (2.6 - t) / 0.4), 0.0, 1.0)
			m.draw_circle(Vector2(x, y), 20.0 + 34.0 * glow, Color(0.75, 0.95, 1.0, 0.45 * glow))
	if bolt_time > 0.0 and bolt.size() > 1:
		m._off_bend()
		m.draw_polyline(m.bent(bolt), INK, 9.0)
		m.draw_polyline(m.bent(bolt), SUN, 5.0)
		m.draw_polyline(m.bent(bolt), CREAM, 2.0)
	m._off_bend()

# Black and white, wings beating, seen from above.
func _draw_bird() -> void:
	var beat := 0.86 + 0.14 * sin(t * 6.0)
	var at := Vector2(x, y)
	var lean := cos(t * 1.9 - 1.2) * 0.22
	var draw := func(pts: Array[Vector2], off: Vector2, col: Color, flip: float) -> void:
		var poly := PackedVector2Array()
		for p in pts:
			poly.append(at + off + Vector2(p.x * flip, p.y).rotated(lean) * 1.35)
		m.draw_colored_polygon(poly, col)
	var wing: Array[Vector2] = [Vector2(4, -12), Vector2(38 * beat, -24), Vector2(74 * beat, -8), Vector2(66 * beat, 6), Vector2(50 * beat, 2), Vector2(42 * beat, 13), Vector2(27 * beat, 8), Vector2(4, 16)]
	var patch: Array[Vector2] = [Vector2(12, -8), Vector2(38 * beat, -17), Vector2(56 * beat, -8), Vector2(34 * beat, 0), Vector2(12, 4)]
	var body: Array[Vector2] = [Vector2(0, -30), Vector2(8, -18), Vector2(9, 8), Vector2(5, 22), Vector2(0, 26)]
	var tail: Array[Vector2] = [Vector2(0, 18), Vector2(5, 20), Vector2(14, 44), Vector2(0, 38)]
	for flip: float in [-1.0, 1.0]:
		draw.call(wing, Vector2(16.0, 34.0), Color(0, 0, 0, 0.18), flip)
	for flip: float in [-1.0, 1.0]:
		draw.call(tail, Vector2.ZERO, INK, flip)
		draw.call(wing, Vector2.ZERO, INK, flip)
		draw.call(patch, Vector2.ZERO, CREAM, flip)
		draw.call(body, Vector2.ZERO, INK.lightened(0.08), flip)
		draw.call([Vector2(0, -40), Vector2(4, -28), Vector2(0, -26)] as Array[Vector2], Vector2.ZERO, CORAL, flip)
		m.draw_circle(at + Vector2(3.6 * flip, -24.0).rotated(lean) * 1.35, 2.2, SUN)
