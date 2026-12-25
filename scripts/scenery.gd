extends RefCounted

# What stands beside the road. Every stop has its own land, so no two roads look the same.
# Only decoration: it never touches the race, and rolls main's `fx_rng`.

# How often each thing turns up, out of 100.
const PROPS := {
	"beach": {"palm": 45, "bush": 23, "palm_small": 16, "rock": 10, "umbrella": 6},
	"grid": {"wire_palm": 55, "cube": 45},
	"bridge": {"water": 100},
	"meadow": {"tree": 62, "bush": 30, "rock": 8},
	"cliff": {"bush": 38, "protea": 40, "rock": 22},
	"forest": {"tree": 70, "bush": 22, "palm_small": 8},
	"hills": {"hut": 16, "cow": 34, "bush": 34, "rock": 16},
	"coconut": {"palm": 62, "palm_small": 28, "beach_boat": 10},
	"white": {"palm": 38, "makuti": 18, "umbrella": 26, "bush": 18},
	"lava": {"lava": 52, "acacia": 34, "bush": 14},
	"desert": {"rock": 34, "acacia": 20, "camel": 14, "tent": 12, "bush": 20},
	"city": {"palm_small": 40, "roof": 44, "bush": 16},
}
const INK := Color("#1a2340")

var m # the game

func _init(game) -> void:
	m = game

func land(pal: Dictionary) -> String:
	return str(pal.get("land", "beach"))

func roll(pal: Dictionary) -> String:
	var odds: Dictionary = PROPS[land(pal)]
	var n: int = m.fx_rng.randi_range(1, 100)
	for kind: String in odds:
		n -= int(odds[kind])
		if n <= 0:
			return kind
	return str(odds.keys()[0])

# ─── THE GROUND ───────────────────────────────────────────────────────────────

# Left of the road, over the plain sand and dunes.
func draw_left(pal: Dictionary, wb: Rect2) -> void:
	var top := wb.position.y
	var bot := wb.end.y
	match land(pal):
		"grid":
			_grid(pal, wb.position.x, m.ROAD_LEFT + 60.0, wb)
		"bridge":
			m.draw_rect(Rect2(wb.position.x, wb.position.y, m.ROAD_LEFT + 60.0 - wb.position.x, wb.size.y), pal["ocean_mid"])
			_ripples(pal, wb.position.x, m.ROAD_LEFT - 34.0, wb)
			_rail(pal, m.ROAD_LEFT - 13.0, wb)
		"meadow": # mown stripes
			_stripes(pal["sand_dune"], 96.0, wb, m.ROAD_LEFT + 60.0)
		"cliff": # a rock face in layers, lit from the sea
			for i in 5:
				_edge(pal["rock"].lerp(pal["rock_dark"], float(i) / 4.0), m.ROAD_LEFT - 34.0 - 17.0 * float(i), 7.0, 0.021 + 0.004 * float(i), float(i) * 1.7, wb)
		"forest": # the wood behind the first trees
			for i in 3:
				_edge(pal["palm_dark"].darkened(0.1 * float(i)), m.ROAD_LEFT - 62.0 - 20.0 * float(i), 11.0, 0.05, float(i) * 2.1, wb)
		"hills":
			for i in 3:
				_edge(pal["sand_dune"].darkened(0.06 * float(i)), m.ROAD_LEFT - 40.0 - 30.0 * float(i), 16.0, 0.011, float(i) * 1.3, wb)
		"desert":
			for i in 3:
				_edge(pal["rock"].lerp(pal["rock_dark"], float(i) / 2.0), m.ROAD_LEFT - 74.0 - 22.0 * float(i), 13.0, 0.03, float(i) * 2.6, wb)
		"lava":
			for i in 2:
				_edge(pal["rock"].lerp(pal["rock_dark"], float(i)), m.ROAD_LEFT - 60.0 - 26.0 * float(i), 14.0, 0.026, float(i) * 2.0, wb)
		"city": # promenade slabs
			var x: float = m.ROAD_LEFT - 44.0
			m.strip(x, 36.0, pal["sand_wet"], wb)
			for y: float in _rows(34.0, wb):
				m.draw_line(Vector2(x + m.bend_at(y), y), Vector2(x + 34.0 + m.bend_at(y), y), pal["sand_dune"], 2.0)

# A steel rail with posts, and its shadow on the water.
func _rail(pal: Dictionary, x: float, wb: Rect2) -> void:
	m.strip(x + 6.0, 16.0, Color(0.05, 0.1, 0.25, 0.25), wb)
	m.strip(x, 13.0, pal["sand_wet"], wb)
	for y: float in _rows(44.0, wb):
		m.draw_rect(Rect2(x + 2.0 + m.bend_at(y), y, 9.0, 5.0), pal["sand_wet"].darkened(0.3))

# Short light lines on open water.
func _ripples(pal: Dictionary, from: float, to: float, wb: Rect2) -> void:
	for y: float in _rows(58.0, wb):
		var n := absi(int(roundf((y - m.coast_phase) / 58.0))) * 37
		var at := from + fposmod(float(n) * 1.7, maxf(1.0, to - from - 24.0))
		m.draw_rect(Rect2(at, y, 22.0, 3.0), pal["water_shallow"])

# Right of the road, over the beach and the sea.
func draw_right(pal: Dictionary, wb: Rect2) -> void:
	var x: float = m.ROAD_RIGHT
	match land(pal):
		"grid": # the sea is only a signal here
			m.draw_rect(Rect2(x - 60.0, wb.position.y, wb.end.x - x + 60.0, wb.size.y), pal["ocean_deep"])
			for i in 5 + int(m._ox() / 30.0):
				var line := PackedVector2Array()
				for y: float in _rows(22.0, wb):
					var wy: float = y - m.coast_phase
					line.append(Vector2(m.bend_at(y) + x + 26.0 + 30.0 * float(i) + sin(wy * 0.022 + m.wave_time * 1.6 + float(i) * 0.8) * 9.0, y))
				if line.size() > 1:
					m.draw_polyline(line, Color(pal["water_shallow"], maxf(0.15, 0.85 - 0.16 * float(i))), 2.5)
		"bridge":
			m.draw_rect(Rect2(x - 60.0, wb.position.y, wb.end.x - x + 60.0, wb.size.y), pal["ocean_mid"])
			_ripples(pal, x + 30.0, wb.end.x, wb)
			_rail(pal, x, wb)
		"cliff", "city": # a low wall between the road and the drop
			var stone: Color = pal["wall"]
			m.strip(x - 2.0, 15.0, stone.darkened(0.45), wb)
			for y: float in _rows(32.0, wb):
				var bx: float = x + m.bend_at(y + 15.0)
				m.draw_rect(Rect2(bx + 1.0, y + 1.0, 10.0, 29.0), stone)
				m.draw_rect(Rect2(bx + 1.0, y + 1.0, 3.0, 29.0), stone.lightened(0.2))
			_blobs(pal, wb, 390.0, 34.0, 11.0, pal["rock"] if pal.has("rock") else stone, true)
		"lava":
			_blobs(pal, wb, 310.0, 40.0, 12.0, pal["rock_dark"], true)
		"desert": # reefs under clear water
			_blobs(pal, wb, 230.0, 104.0, 17.0, Color(pal["reef"], 0.55), false)
		"hills":
			_blobs(pal, wb, 520.0, 46.0, 12.0, Color("#6d6a66"), true)

func _rows(step: float, wb: Rect2) -> Array[float]:
	var out: Array[float] = []
	var y := wb.position.y - step + fposmod(m.coast_phase - wb.position.y, step)
	while y < wb.end.y + step:
		out.append(y)
		y += step
	return out

func _grid(pal: Dictionary, from_x: float, to_x: float, wb: Rect2) -> void:
	m.draw_rect(Rect2(from_x, wb.position.y, to_x - from_x, wb.size.y), pal["sand"])
	var col := Color(pal["water_shallow"], 0.34)
	for y: float in _rows(48.0, wb):
		m.draw_line(Vector2(from_x, y), Vector2(to_x, y), col, 2.0)
	var x := to_x - 28.0
	while x > from_x:
		m.draw_line(Vector2(x, wb.position.y), Vector2(x, wb.end.y), col, 2.0)
		x -= 48.0

func _stripes(col: Color, step: float, wb: Rect2, to_x: float) -> void:
	for y: float in _rows(step * 2.0, wb):
		m.draw_rect(Rect2(wb.position.x, y, to_x - wb.position.x, step), col)

# Fills everything left of a wavy line that moves with the road.
func _edge(col: Color, x: float, wide: float, freq: float, shift: float, wb: Rect2) -> void:
	var shape := PackedVector2Array([Vector2(wb.position.x - 90.0, wb.position.y - 30.0)])
	for y: float in _rows(26.0, wb):
		var wy: float = snappedf(y - m.coast_phase, 1.0)
		shape.append(Vector2(m.bend_at(y) + x + (sin(wy * freq + shift) + 0.6 * sin(wy * freq * 2.7 + shift * 3.0)) * wide, y))
	shape.append(Vector2(wb.position.x - 90.0, wb.end.y + 60.0))
	m.draw_colored_polygon(shape, col)

# Rocks with foam around them, or reefs.
func _blobs(pal: Dictionary, wb: Rect2, gap: float, off: float, r: float, col: Color, foam: bool) -> void:
	for y: float in _rows(gap, wb):
		var id := roundf((y - m.coast_phase) / gap)
		var jig := fposmod(sin(id * 12.9898) * 43758.5453, 1.0)
		var at := Vector2(m.ROAD_RIGHT + off + jig * 34.0, y + jig * gap * 0.5)
		at.x += m.bend_at(at.y)
		for b: Vector3 in [Vector3(0, 0, 1.0), Vector3(0.9, 0.8, 0.7), Vector3(-0.7, 1.1, 0.6)]:
			var c := at + Vector2(b.x, b.y) * r
			if foam:
				m.draw_circle(c, r * b.z + 3.5 + sin(m.wave_time * 2.0 + id) * 1.2, Color(pal["foam"], 0.75))
		for b: Vector3 in [Vector3(0, 0, 1.0), Vector3(0.9, 0.8, 0.7), Vector3(-0.7, 1.1, 0.6)]:
			var c := at + Vector2(b.x, b.y) * r
			m.draw_circle(c, r * b.z, col)
			if foam:
				m.draw_circle(c - Vector2(2.0, 2.0), r * b.z * 0.55, col.lightened(0.15))

# ─── THINGS ───────────────────────────────────────────────────────────────────

func draw_prop(kind: String, at: Vector2, sc: float, item: Dictionary, pal: Dictionary) -> void:
	var shade := Color(0, 0, 0, 0.17)
	var leaf: Color = pal["palm_leaf"]
	var dark: Color = pal["palm_dark"]
	match kind:
		"tree":
			m.draw_circle(at + Vector2(7.0, 8.0) * sc, 19.0 * sc, shade)
			m.draw_circle(at, 18.5 * sc, dark)
			for b: Vector3 in [Vector3(-6, -4, 11), Vector3(6, 2, 10), Vector3(-2, 7, 9)]:
				m.draw_circle(at + Vector2(b.x, b.y) * sc, b.z * sc, leaf)
			m.draw_circle(at + Vector2(-6.0, -6.0) * sc, 5.0 * sc, leaf.lightened(0.18))
		"protea":
			m.draw_circle(at + Vector2(3.0, 4.0) * sc, 10.0 * sc, shade)
			m.draw_circle(at, 9.5 * sc, dark)
			for p: Vector2 in [Vector2(-4, -2), Vector2(4, 1), Vector2(-1, 5)]:
				m.draw_circle(at + p * sc, 3.6 * sc, Color("#f28aa5"))
				m.draw_circle(at + p * sc, 1.5 * sc, Color("#fff0dc"))
		"cow":
			var hide := Color("#8a4b2f") if int(item["fronds"]) == 6 else Color("#f4ece0")
			var turn := Transform2D(float(item["rot"]), at)
			_box(turn, Rect2(-9.0 * sc + 2.0, -5.0 * sc + 3.0, 18.0 * sc, 10.0 * sc), shade)
			_box(turn, Rect2(-9.0 * sc, -5.0 * sc, 18.0 * sc, 10.0 * sc), hide)
			_box(turn, Rect2(9.0 * sc, -3.0 * sc, 6.0 * sc, 6.0 * sc), hide.darkened(0.15))
			_box(turn, Rect2(-4.0 * sc, -5.0 * sc, 6.0 * sc, 5.0 * sc), Color("#3a2a24"))
			for side: float in [-1.0, 1.0]:
				m.draw_line(turn * (Vector2(11.0, side * 3.0) * sc), turn * (Vector2(13.0, side * 7.5) * sc), Color("#fff3d6"), 1.8)
		"camel":
			var turn := Transform2D(float(item["rot"]), at)
			_box(turn, Rect2(-11.0 * sc + 3.0, -4.0 * sc + 4.0, 22.0 * sc, 9.0 * sc), shade)
			_box(turn, Rect2(-11.0 * sc, -4.5 * sc, 20.0 * sc, 9.0 * sc), Color("#b98045"))
			m.draw_circle(turn * (Vector2(-1.0, 0.0) * sc), 4.6 * sc, Color("#d49a5b"))
			m.draw_line(turn * (Vector2(8.0, 0.0) * sc), turn * (Vector2(17.0, 0.0) * sc), Color("#b98045"), 4.0 * sc)
			_box(turn, Rect2(15.0 * sc, -2.5 * sc, 6.0 * sc, 5.0 * sc), Color("#9c6a37"))
		"hut": # a round Xhosa house: thatch from above, painted wall just showing
			m.draw_circle(at + Vector2(6.0, 7.0) * sc, 19.0 * sc, shade)
			m.draw_circle(at + Vector2(0.0, 2.0) * sc, 18.0 * sc, Color("#7fd0c4") if int(item["fronds"]) == 6 else Color("#f3b6a0"))
			_thatch(at, 17.0 * sc)
		"makuti": # a beach house roof of palm leaves
			var r := Rect2(at - Vector2(20.0, 15.0) * sc, Vector2(40.0, 30.0) * sc)
			m.draw_rect(Rect2(r.position + Vector2(5.0, 6.0), r.size), shade)
			m.draw_rect(r, Color("#8d6538"))
			m.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5)), Color("#b3854c"))
			for k in 6:
				var x := r.position.x + r.size.x * (float(k) + 0.5) / 6.0
				m.draw_line(Vector2(x, r.position.y + 2.0), Vector2(x, r.end.y - 2.0), Color("#6f4d29"), 1.4)
			m.draw_line(Vector2(r.position.x, at.y), Vector2(r.end.x, at.y), Color("#d9ae74"), 2.6)
		"tent":
			m.draw_colored_polygon(_shape(at + Vector2(4.0, 5.0), sc, [Vector2(-17, -11), Vector2(17, -11), Vector2(17, 11), Vector2(-17, 11)]), shade)
			m.draw_colored_polygon(_shape(at, sc, [Vector2(-17, -11), Vector2(17, -11), Vector2(17, 0), Vector2(-17, 0)]), Color("#5a4038"))
			m.draw_colored_polygon(_shape(at, sc, [Vector2(-17, 0), Vector2(17, 0), Vector2(17, 11), Vector2(-17, 11)]), Color("#40302e"))
			for x: float in [-8.0, 8.0]:
				m.draw_line(at + Vector2(x, -11.0) * sc, at + Vector2(x, 11.0) * sc, Color("#c8553d"), 2.4)
		"acacia": # flat and wide, more shade than tree
			m.draw_circle(at + Vector2(11.0, 13.0) * sc, 17.0 * sc, shade)
			m.draw_line(at + Vector2(6.0, 14.0) * sc, at, pal["palm_trunk"], 3.4 * sc)
			for b: Vector3 in [Vector3(-9, 1, 9), Vector3(0, -4, 11), Vector3(10, 1, 9)]:
				m.draw_circle(at + Vector2(b.x, b.y) * sc, b.z * sc, dark)
				m.draw_circle(at + Vector2(b.x - 1.0, b.y - 2.0) * sc, b.z * 0.7 * sc, leaf)
		"lava":
			var pts: Array[Vector2] = []
			for k in 7:
				var a := TAU * float(k) / 7.0 + float(item["rot"])
				pts.append(Vector2.from_angle(a) * (13.0 + 4.0 * sin(float(k) * 2.3 + float(item["rot"]) * 5.0)))
			m.draw_colored_polygon(_shape(at + Vector2(4.0, 5.0), sc, pts), shade)
			m.draw_colored_polygon(_shape(at, sc, pts), pal["rock_dark"])
			m.draw_colored_polygon(_shape(at - Vector2(2.0, 2.0) * sc, sc * 0.55, pts), pal["rock"].lightened(0.12))
		"beach_boat":
			var turn := Transform2D(float(item["rot"]) * 0.2 + 0.4, at)
			for layer: Array in [[Vector2(4, 5), 1.0, shade], [Vector2.ZERO, 1.0, Color("#2f6f9f")], [Vector2.ZERO, 0.66, Color("#f4e6c8")]]:
				var out := PackedVector2Array()
				for p: Vector2 in [Vector2(0, -21), Vector2(6, -9), Vector2(6, 12), Vector2(-6, 12), Vector2(-6, -9)]:
					out.append(turn * (p * sc * float(layer[1])) + (layer[0] as Vector2))
				m.draw_colored_polygon(out, layer[2])
		"roof": # a flat roof with lit windows along the street
			var r := Rect2(at - Vector2(24.0, 21.0) * sc, Vector2(40.0, 42.0) * sc)
			m.draw_rect(Rect2(r.position + Vector2(5.0, 6.0), r.size), shade)
			m.draw_rect(r, pal["wall"].darkened(0.35))
			m.draw_rect(r.grow(-3.0), pal["wall"].darkened(0.2))
			m.draw_rect(Rect2(r.position + Vector2(8.0, 8.0) * sc, Vector2(9.0, 9.0) * sc), pal["wall"].darkened(0.5))
			for k in 4:
				if (k + int(item["fronds"])) % 3 != 0:
					m.draw_rect(Rect2(r.end.x - 1.0, r.position.y + (5.0 + 9.5 * float(k)) * sc, 3.0, 5.0 * sc), Color("#ffd27a"))
		"wire_palm":
			var top := at + Vector2(float(item["lean"]) * 0.6, -16.0 * sc)
			m.draw_line(at + Vector2(0.0, 10.0 * sc), top, leaf, 2.4)
			for k in int(item["fronds"]):
				var a := TAU * float(k) / float(item["fronds"]) + float(item["rot"])
				m.draw_polyline(PackedVector2Array([top, top + Vector2.from_angle(a - 0.25) * 12.0 * sc, top + Vector2.from_angle(a) * 24.0 * sc, top + Vector2.from_angle(a + 0.25) * 12.0 * sc, top]), leaf, 1.6)
		"cube":
			var h := (7.0 + 2.0 * sin(m.wave_time * 1.5 + float(item["rot"]))) * sc
			var a := _shape(at, sc, [Vector2(-10, -10), Vector2(10, -10), Vector2(10, 10), Vector2(-10, 10), Vector2(-10, -10)])
			var b := PackedVector2Array()
			for p in a:
				b.append(p + Vector2(-h, -h))
			m.draw_polyline(a, dark, 1.6)
			for k in 4:
				m.draw_line(a[k], b[k], dark, 1.6)
			m.draw_polyline(b, leaf, 2.0)

func _box(turn: Transform2D, r: Rect2, col: Color) -> void:
	m.draw_colored_polygon(turn * PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), col)

func _shape(at: Vector2, sc: float, pts: Array[Vector2]) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(at + p * sc)
	return out

func _thatch(at: Vector2, r: float) -> void:
	m.draw_circle(at, r, Color("#a67b45"))
	for k in 12:
		var a := TAU * float(k) / 12.0
		m.draw_line(at + Vector2.from_angle(a) * r * 0.3, at + Vector2.from_angle(a) * r * 0.96, Color("#86602f"), 1.6)
	m.draw_circle(at, r * 0.3, Color("#cfa468"))
