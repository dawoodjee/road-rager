extends RefCounted

# Time travel. From stop 10 on, a glowing gate sometimes stands on the road. Drive through it and the same race goes on
# in another time for a while: other land, other sea, and other traffic. Miss it and nothing happens.
# Only the looks change. Every car keeps its size, speed and strength, so the race stays fair.
# Solo only, with its own dice.

const INK := Color("#1a2340")
const CREAM := Color("#fff3d6")
const CORAL := Color("#ff6b4a")
const SUN := Color("#ffc94d")
const TIMES := {
	"MOLTEN": ["BIRTH OF THE EARTH", "MIND THE FLOOR"],
	"DINO": ["DINOSAURS", "THEY HAVE RIGHT OF WAY"],
	"KINGDOM": ["OLD KINGDOMS", "THE YEAR 1350"],
	"Y2050": ["THE YEAR 2050", "NOBODY PARKS ANY MORE"],
	"CRYSTAL": ["A MILLION YEARS ON", "STILL NO EXIT LANE"],
}
const LANDS: Array[String] = ["molten", "dino", "kingdom", "dome", "crystal"]
const ODDS := 0.6
const STAY := 25.0
const HALF := 58.0 # half the width of the gate
const GIFT := 500

var m # the game
var dice := RandomNumberGenerator.new()
var next := "" # which time this road leads to
var at_share := 2.0
var gate := {} # {x, y, age}
var here := "" # the time you are in, or "" for today
var home := "" # the look of today's road
var t := 0.0
var trips := 0

func _init(game) -> void:
	m = game

func start() -> void:
	dice.seed = hash(m.rng.seed) + 211
	trips = 0
	plan_ahead()

func clear() -> void:
	here = ""
	next = ""
	gate = {}
	t = 0.0

func plan_ahead() -> void:
	clear()
	if m.duel.versus or m.level_rules.is_empty() or m.level_rules.has("guest") or m.level_rules.has("herd"):
		return
	if (m.leg < 2 if m.endless else m.level < 9) or dice.randf() > ODDS:
		return
	next = str(TIMES.keys()[dice.randi_range(0, TIMES.size() - 1)])
	at_share = dice.randf_range(0.1, 0.16) if m.endless else dice.randf_range(0.16, 0.36)
	m.guests.next = "" # one wonder is enough for one road

func busy() -> bool:
	return here != "" or not gate.is_empty()

func _too_late() -> bool:
	return bool(m.boss.get("active", false)) or m.leg_share(m.distance) > m.boss_at - 0.05

func open_gate(id: String) -> void:
	next = ""
	gate = {"id": id, "x": 270.0 + dice.randf_range(-110.0, 110.0), "y": m._world_bounds().position.y - 80.0, "age": 0.0}

func step(delta: float, dy: float) -> void:
	mend()
	if next != "" and m.leg_share(m.distance) >= at_share:
		if _too_late():
			next = ""
		elif not m.sprint.busy() and m.guests.who == "":
			open_gate(next)
	if not gate.is_empty():
		gate["age"] = float(gate["age"]) + delta
		var before := float(gate["y"])
		gate["y"] = before + dy
		if m.state == m.State.PLAYING and before < m.player_y and float(gate["y"]) >= m.player_y and absf(float(gate["x"]) - m.player_x) < HALF:
			go(str(gate["id"]))
		elif float(gate["y"]) > m._world_bounds().end.y + 80.0:
			gate = {}
	if here != "":
		t += delta
		if t >= STAY or _too_late():
			come_back()

func go(id: String) -> void:
	gate = {}
	home = m.style_mode
	here = id
	t = 0.0
	trips += 1
	m.score += GIFT
	_change(id)
	_banner(TIMES[id][0], TIMES[id][1])

func come_back() -> void:
	here = ""
	_change(home if m.GameData.STYLES.has(home) else str(m._road()["look"]))
	_banner("BACK TO TODAY", "NOBODY NOTICED")

func _change(look: String) -> void:
	m.style_mode = look
	m.flash = 1.0
	m.folk.folk.clear()
	m.emergency_scenes.clear()
	m._seed_roadside()
	m.sfx.play_long_view()

func _banner(a: String, b: String) -> void:
	m.takedown_banner_text = a
	m.takedown_banner_sub = b
	m.takedown_banner_timer = 2.2

func mend() -> void:
	if not is_finite(t + at_share) or (here != "" and not TIMES.has(here)) or (next != "" and not TIMES.has(next)):
		if here != "":
			come_back()
		clear()
		at_share = 2.0
	if not gate.is_empty() and (not gate.has_all(["id", "x", "y", "age"]) or not TIMES.has(gate["id"]) or not is_finite(float(gate["x"]) + float(gate["y"]) + float(gate["age"]))):
		gate = {}

# ─── DRAWING ──────────────────────────────────────────────────────────────────

# Two posts and light that turns between them.
func draw_ground() -> void:
	if gate.is_empty():
		return
	var y := float(gate["y"])
	var age := float(gate["age"])
	m._on_bend(y)
	var at := Vector2(float(gate["x"]), y)
	for k in 5:
		var r := fposmod(age * 0.7 + float(k) * 0.2, 1.0)
		var col: Color = [SUN, CORAL, Color("#b06ad6"), Color("#5fd6e8"), CREAM][k]
		_oval(at, Vector2(HALF * r, 30.0 * r), Color(col, 0.75 * (1.0 - r * 0.6)), 5.0)
	_oval(at, Vector2(HALF, 30.0), INK, 9.0)
	_oval(at, Vector2(HALF, 30.0), CREAM, 4.0)
	for side: float in [-1.0, 1.0]:
		var p := at + Vector2(side * (HALF + 5.0), 0.0)
		m.draw_circle(p + Vector2(4.0, 5.0), 10.0, Color(0, 0, 0, 0.2))
		m.draw_circle(p, 10.0, INK)
		m.draw_circle(p, 7.0, SUN)
		m.draw_circle(p, 3.0 + sin(age * 9.0), CREAM)
	for k in 6: # sparks drawn in
		var a := age * 2.0 + TAU * float(k) / 6.0
		var r := 1.5 - fposmod(age * 0.9 + float(k) * 0.37, 1.0) * 0.9
		m.draw_rect(Rect2(at + Vector2(cos(a) * HALF * r, sin(a) * 34.0 * r) - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), CREAM)
	m._off_bend()

func _oval(at: Vector2, r: Vector2, col: Color, wide: float) -> void:
	var line := PackedVector2Array()
	for k in 25:
		line.append(at + Vector2.from_angle(TAU * float(k) / 24.0) * r)
	m.draw_polyline(line, col, wide)

# What drives here in this time, in the size of the car it stands for. False: draw the car as always.
func draw_car(tc: Dictionary, col: Color) -> bool:
	if here == "" or bool(tc["wrecked"]) or tc.has("service") or tc.has("elite") or tc.has("gift"):
		return false
	var turn := Transform2D(float(tc["spin"]), Vector2(float(tc["x"]), float(tc["y"])))
	var w := float(tc["w"]) * 0.5
	var h := float(tc["h"]) * 0.5
	var run: float = sin(m.wave_time * 12.0 + float(tc["w"]) + float(tc["target_x"]))
	_blob(turn.translated(Vector2(5.0, 6.0)), Vector2(w, h), Color(0, 0, 0, 0.2))
	match here:
		"MOLTEN": # a rolling boulder with fire in the cracks
			_blob(turn, Vector2(w + 2.0, h), Color("#ffb45a"))
			_blob(turn, Vector2(w - 1.0, h - 3.0), Color("#86605c"))
			for k in 4:
				var a := fposmod(m.wave_time * 1.6 + float(k) * 0.25, 1.0) * 2.0 - 1.0
				var half := w * 0.8 * sqrt(maxf(0.0, 1.0 - a * a))
				m.draw_line(turn * Vector2(-half, -a * h * 0.85), turn * Vector2(half, -a * h * 0.85 + 5.0), Color("#ff9d3d"), 3.0)
		"DINO":
			var hide := col.lerp(Color("#5f9a4a"), 0.55)
			for k in 4: # legs
				_blob(turn * Transform2D(0.0, Vector2(-w if k % 2 else w, (-0.35 if k < 2 else 0.4) * h + run * (4.0 if k in [0, 3] else -4.0))), Vector2(6.0, 8.0), INK)
			_tail(turn, w, h, hide, run)
			_blob(turn, Vector2(w, h * 0.68), INK)
			_blob(turn, Vector2(w - 2.5, h * 0.68 - 2.5), hide)
			for k in 4:
				_blob(turn * Transform2D(0.0, Vector2(0.0, (-0.36 + 0.24 * float(k)) * h)), Vector2(4.0, 3.0), hide.darkened(0.3))
			_blob(turn * Transform2D(0.0, Vector2(0.0, -h * 0.66)), Vector2(w * 0.95, h * 0.2), INK) # the frill
			_blob(turn * Transform2D(0.0, Vector2(0.0, -h * 0.66)), Vector2(w * 0.95 - 2.5, h * 0.2 - 2.5), CORAL.lerp(hide, 0.3))
			_blob(turn * Transform2D(0.0, Vector2(0.0, -h * 0.82)), Vector2(w * 0.5, h * 0.18), hide.lightened(0.12))
			for side: float in [-1.0, 1.0]:
				m.draw_line(turn * Vector2(side * w * 0.4, -h * 0.78), turn * Vector2(side * w * 0.55, -h * 1.02), CREAM, 3.5)
		"KINGDOM": # an ox cart with a striped cloth
			for side: float in [-1.0, 1.0]:
				_slab(turn, Rect2(side * w - 3.0, h * 0.1, 6.0, h * 0.62), INK)
			_slab(turn, Rect2(-w + 3.0, -h * 0.12, w * 2.0 - 6.0, h * 1.08), INK)
			_slab(turn, Rect2(-w + 5.0, -h * 0.12 + 2.0, w * 2.0 - 10.0, h * 1.08 - 4.0), Color("#9a6a3c"))
			for k in 3:
				_slab(turn, Rect2(-w + 7.0, h * (0.04 + 0.28 * float(k)), w * 2.0 - 14.0, h * 0.15), col if k % 2 == 0 else CREAM)
			for side: float in [-1.0, 1.0]:
				var ox := turn * Transform2D(0.0, Vector2(side * w * 0.46, -h * 0.5 + run * side * 1.5))
				_blob(ox, Vector2(w * 0.42, h * 0.36), INK)
				_blob(ox, Vector2(w * 0.42 - 2.0, h * 0.36 - 2.0), Color("#8a4b2f") if side < 0.0 else Color("#e9dcc6"))
				m.draw_line(ox * Vector2(-w * 0.42, -h * 0.38), ox * Vector2(w * 0.42, -h * 0.38), CREAM, 3.0)
		"Y2050": # a quiet pod that floats
			_blob(turn, Vector2(w + 3.0, h + 2.0), Color(0.4, 1.0, 0.9, 0.22 + 0.06 * run))
			_blob(turn, Vector2(w, h), INK)
			_blob(turn, Vector2(w - 2.5, h - 2.5), Color("#f4f8fb"))
			_blob(turn * Transform2D(0.0, Vector2(0.0, -h * 0.18)), Vector2(w * 0.68, h * 0.5), Color("#27506e"))
			_blob(turn * Transform2D(0.0, Vector2(-w * 0.2, -h * 0.34)), Vector2(w * 0.22, h * 0.2), Color("#7fc3dc"))
			_slab(turn, Rect2(-w * 0.6, h * 0.55, w * 1.2, 5.0), col)
		"CRYSTAL": # whoever they are, they glow
			_blob(turn, Vector2(w + 6.0, h + 4.0) * (1.0 + 0.03 * run), Color(col.lightened(0.3), 0.25))
			var gem := PackedVector2Array()
			for p: Vector2 in [Vector2(0, -1), Vector2(0.9, -0.35), Vector2(0.8, 0.5), Vector2(0, 1), Vector2(-0.8, 0.5), Vector2(-0.9, -0.35)]:
				gem.append(turn * (p * Vector2(w, h)))
			m.draw_colored_polygon(gem, col.lightened(0.15))
			m.draw_colored_polygon(PackedVector2Array([gem[0], gem[1], turn.origin]), col.lightened(0.6))
			m.draw_colored_polygon(PackedVector2Array([gem[3], gem[4], turn.origin]), col.darkened(0.25))
			gem.append(gem[0])
			m.draw_polyline(gem, INK, 2.5)
	return true

func _tail(turn: Transform2D, w: float, h: float, col: Color, run: float) -> void:
	var tip := Vector2(run * 7.0, h * 1.02)
	m.draw_colored_polygon(turn * PackedVector2Array([Vector2(-w * 0.6, h * 0.4), Vector2(w * 0.6, h * 0.4), tip + Vector2(0.0, 3.0)]), INK)
	m.draw_colored_polygon(turn * PackedVector2Array([Vector2(-w * 0.42, h * 0.4), Vector2(w * 0.42, h * 0.4), tip - Vector2(0.0, 3.0)]), col)

func _slab(turn: Transform2D, r: Rect2, col: Color) -> void:
	m.draw_colored_polygon(turn * PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), col)

func _blob(turn: Transform2D, r: Vector2, col: Color) -> void:
	r = r.max(Vector2(1.0, 1.0))
	var out := PackedVector2Array()
	for k in 14:
		out.append(turn * (Vector2.from_angle(TAU * float(k) / 14.0) * r))
	m.draw_colored_polygon(out, col)
