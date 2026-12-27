extends RefCounted

# What stands beside the road. Every stop has its own land, so no two roads look the same.
# Decoration that rolls main's `fx_rng`.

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
	"gorge": {"tree": 30, "bush": 34, "baobab": 14, "rock": 22},
	"lake": {"acacia": 32, "baobab": 14, "hut": 10, "bush": 30, "rock": 14},
	"karoo": {"bush": 40, "sheep": 20, "windpump": 10, "rock": 20, "acacia": 10},
	"dunes": {"tuft": 38, "acacia": 18, "weaver": 8, "oryx": 14, "meerkat": 16, "rock": 6},
	"salt": {"umbrella": 24, "palm_small": 24, "chalkrock": 26, "bush": 26},
	"ruins": {"column": 34, "arch": 10, "cypress": 22, "bush": 24, "rock": 10},
	"medina": {"planter": 100},
	"blue": {"planter": 100},
	"pines": {"pine": 52, "column": 8, "bush": 30, "rock": 10},
	"kasbah": {"adobe": 30, "palm": 22, "cypress": 18, "bush": 30},
	"argan": {"argan": 46, "bush": 26, "rock": 18, "beach_boat": 10},
	"wrecks": {"tuft": 44, "tent": 12, "camel": 22, "rock": 22},
	"dakar": {"baobab": 26, "pirogue": 24, "kiosk": 14, "bush": 24, "palm": 12},
	"chalk": {"mushroom": 46, "chalkrock": 36, "tuft": 18},
	"pinklake": {"saltheap": 44, "pirogue": 22, "tuft": 20, "baobab": 14},
	"lion": {"tree": 34, "cotton": 12, "banana": 24, "palm": 18, "hut": 12},
	"accra": {"pirogue": 26, "kente": 18, "casket": 14, "palm": 26, "bush": 16},
	"lagos": {"danfo": 34, "stall": 28, "palm": 20, "bush": 18},
	"limbe": {"banana": 30, "tree": 28, "lava": 20, "bush": 22},
	"loango": {"tree": 26, "palm": 24, "bush": 24, "tuft": 16, "elephant": 10},
	"luna": {"cactus": 34, "baobab": 24, "bush": 24, "chalkrock": 18},
	"bones": {"whalebone": 20, "seal": 26, "tuft": 30, "rock": 24},
	"home": {"daisies": 56, "cottage": 12, "sheep": 14, "bush": 18},
	"stilts": {"stilthouse": 44, "pirogue": 26, "reeds": 30},
	"bai": {"gorilla": 30, "tree": 28, "banana": 14, "bush": 18, "elephant": 10},
	"ghost": {"ghosthouse": 46, "tuft": 32, "rock": 22},
	"deadvlei": {"deadtree": 62, "oryx": 16, "tuft": 22},
	"savanna": {"acacia": 36, "baobab": 10, "bush": 26, "zebra": 18, "giraffe": 10},
	"tunnel": {"weed": 100},
	"molten": {"lava": 60, "vent": 40},
	"dino": {"tree": 38, "fern": 34, "longneck": 14, "egg": 14},
	"kingdom": {"tower": 22, "hut": 30, "acacia": 26, "cow": 22},
	"dome": {"dome": 34, "tree": 40, "mast": 26},
	"crystal": {"crystal": 66, "orb": 34},
	"city": {"palm_small": 40, "roof": 44, "bush": 16},
	"kaap": {"planter": 100},
	"table": {"protea": 100},
	"avenue": {"planter": 100},
	"square": {"kiosk": 100},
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
		"tunnel":
			m.draw_rect(Rect2(wb.position.x, wb.position.y, m.ROAD_LEFT + 60.0 - wb.position.x, wb.size.y), pal["ocean_azure"])
			_edge(pal["ocean_deep"], m.ROAD_LEFT - 74.0, 12.0, 0.012, 0.0, wb)
			_shoal(wb, wb.position.x, m.ROAD_LEFT - 22.0, 0.0)
			_glass(pal, m.ROAD_LEFT - 16.0, wb)
		"gorge": # rock steps up to the escarpment, green on top
			for i in 3:
				_edge(pal["rock"].lerp(pal["rock_dark"], float(i) / 2.0), m.ROAD_LEFT - 48.0 - 12.0 * float(i), 9.0, 0.024 + 0.004 * float(i), float(i) * 1.9, wb)
			_edge(pal["palm_dark"], m.ROAD_LEFT - 96.0, 12.0, 0.03, 4.0, wb)
		"karoo":
			for i in 2:
				_edge(pal["sand_dune"].darkened(0.05 * float(i)), m.ROAD_LEFT - 58.0 - 40.0 * float(i), 17.0, 0.009, float(i) * 1.7, wb)
			_grass(pal, wb)
		"dunes":
			_dunes(pal, wb, -1.0)
		"chalk", "salt", "wrecks", "pinklake": # pale sand in long soft waves
			for i in 2:
				_edge((pal["sand_dune"] as Color).darkened(0.035 * float(i)), m.ROAD_LEFT - 54.0 - 38.0 * float(i), 16.0, 0.009, float(i) * 2.1, wb)
		"ruins": # a paved road that is two thousand years old
			_edge(pal["sand_dune"], m.ROAD_LEFT - 62.0, 14.0, 0.011, 1.0, wb)
			var slide: float = m.passage.slid()
			for y: float in _rows(30.0, wb):
				var odd := absi(int(roundf((y - m.coast_phase) / 30.0))) % 2
				for k in 2:
					m.draw_rect(Rect2(m.ROAD_LEFT - 36.0 + 12.0 * float(k) + m.bend_at(y + 14.0) - slide, y + 1.0 + 9.0 * float((k + odd) % 2), 10.5, 27.0), (pal["rock"] as Color).lerp(pal["sand_dune"], 0.45))
		"pines":
			for i in 3:
				_edge((pal["palm_dark"] as Color).darkened(0.08 * float(i)), m.ROAD_LEFT - 72.0 - 20.0 * float(i), 11.0, 0.05, float(i) * 2.1, wb)
		"kasbah", "argan", "dakar":
			for i in 2:
				_edge((pal["sand_dune"] as Color).darkened(0.05 * float(i)), m.ROAD_LEFT - 56.0 - 36.0 * float(i), 15.0, 0.012, float(i) * 1.7, wb)
		"medina":
			_paving(pal, wb, m.ROAD_LEFT - 26.0)
			_houses(pal, wb, WHITES)
		"blue":
			_paving(pal, wb, m.ROAD_LEFT - 26.0)
			_houses(pal, wb, BLUES)
		"lion", "limbe", "loango": # the forest comes down to the road
			for i in 3:
				_edge((pal["palm_dark"] as Color).darkened(0.09 * float(i)), m.ROAD_LEFT - 74.0 - 21.0 * float(i), 12.0, 0.046, float(i) * 2.1, wb)
		"accra", "home":
			for i in 2:
				_edge((pal["sand_dune"] as Color).darkened(0.045 * float(i)), m.ROAD_LEFT - 50.0 - 40.0 * float(i), 16.0, 0.011, float(i) * 1.7, wb)
		"lagos":
			_paving(pal, wb, m.ROAD_LEFT - 24.0)
			_edge(pal["sand_dune"], m.ROAD_LEFT - 84.0, 10.0, 0.014, 0.6, wb)
		"luna": # rain has cut the hill into ribs, and every layer has its own colour
			var layers: Array[Color] = [pal["rock"], Color("#dc9b80"), pal["rock_dark"], Color("#e8c3a4"), Color("#a9503f"), Color("#d98f72")]
			for i in layers.size():
				_edge(layers[i], m.ROAD_LEFT - 52.0 - 13.0 * float(i), 10.0, 0.029, float(i) * 0.42, wb)
		"bones":
			for i in 2:
				_edge((pal["sand_dune"] as Color).darkened(0.03 * float(i)), m.ROAD_LEFT - 60.0 - 40.0 * float(i), 18.0, 0.008, float(i) * 2.1, wb)
		"stilts": # the lake lies on this side too
			_edge(pal["water_shallow"], m.ROAD_LEFT - 16.0, 4.0, 0.02, 0.0, wb)
			_edge(pal["ocean_mid"], m.ROAD_LEFT - 27.0, 5.0, 0.02, 0.6, wb)
			_ripples(pal, wb.position.x, m.ROAD_LEFT - 44.0 - m.passage.slid(), wb)
		"bai": # a wet clearing with a stream, and the wall of the forest behind it
			_edge(pal["sand_dune"], m.ROAD_LEFT - 40.0, 12.0, 0.013, 0.4, wb)
			for i in 2:
				_edge((pal["palm_dark"] as Color).darkened(0.09 * float(i)), m.ROAD_LEFT - 118.0 - 20.0 * float(i), 11.0, 0.05, float(i) * 2.1, wb)
		"ghost":
			_dunes(pal, wb, -1.0)
		"deadvlei": # red dunes round a floor of white clay
			_dunes(pal, wb, -1.0)
			var pan := PackedVector2Array()
			var back := PackedVector2Array()
			for y: float in _rows(26.0, wb):
				var wy: float = snappedf(y - m.coast_phase, 1.0)
				pan.append(Vector2(m.ROAD_LEFT - 14.0 + m.bend_at(y) - m.passage.slid(), y))
				back.append(Vector2(m.ROAD_LEFT - 74.0 - 16.0 * sin(wy * 0.013) + m.bend_at(y) - m.passage.slid(), y))
			back.reverse()
			pan.append_array(back)
			m.draw_colored_polygon(pan, pal["rock"])
		"savanna", "lake": # dry grass in soft bands
			for i in 2:
				_edge(pal["sand_dune"].darkened(0.05 * float(i + 1)), m.ROAD_LEFT - 52.0 - 34.0 * float(i), 15.0, 0.012, float(i) * 1.7, wb)
			_grass(pal, wb)
		"molten", "crystal":
			for i in 3:
				_edge(pal["rock"].lerp(pal["rock_dark"], float(i) / 2.0), m.ROAD_LEFT - 50.0 - 26.0 * float(i), 13.0, 0.026, float(i) * 2.0, wb)
		"dino":
			for i in 3:
				_edge(pal["palm_dark"].darkened(0.1 * float(i)), m.ROAD_LEFT - 66.0 - 22.0 * float(i), 13.0, 0.042, float(i) * 2.1, wb)
		"kingdom": # a dry stone wall, laid without mortar
			for i in 2:
				_edge(pal["sand_dune"].darkened(0.05 * float(i + 1)), m.ROAD_LEFT - 62.0 - 34.0 * float(i), 15.0, 0.012, float(i) * 1.7, wb)
			m.strip(m.ROAD_LEFT - 22.0, 11.0, pal["rock_dark"], wb)
			for y: float in _rows(16.0, wb):
				var odd := absi(int(roundf((y - m.coast_phase) / 16.0))) % 2
				m.draw_rect(Rect2(m.ROAD_LEFT - 21.0 + m.bend_at(y + 7.0) + 2.0 * float(odd), y + 1.0, 8.0, 13.0), pal["rock"])
		"dome": # a clean path with a green line
			m.strip(m.ROAD_LEFT - 32.0, 20.0, pal["sand_wet"], wb)
			m.strip(m.ROAD_LEFT - 24.0, 3.0, pal["palm_leaf"], wb)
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
		"table":
			_mountain(pal, wb)
		"avenue":
			_paving(pal, wb, m.ROAD_LEFT - 26.0)
			_buildings(pal, wb, m.ROAD_LEFT - 20.0, -1.0, 0.45)
		"square":
			_paving(pal, wb, m.ROAD_LEFT - 26.0)
			_buildings(pal, wb, m.ROAD_LEFT - 20.0, -1.0, 1.0)
		"kaap":
			_paving(pal, wb, m.ROAD_LEFT - 26.0)
			_houses(pal, wb)
		"city": # promenade slabs
			var x: float = m.ROAD_LEFT - 44.0
			m.strip(x, 36.0, pal["sand_wet"], wb)
			for y: float in _rows(34.0, wb):
				m.draw_line(Vector2(x + m.bend_at(y), y), Vector2(x + 34.0 + m.bend_at(y), y), pal["sand_dune"], 2.0)

# Bo-Kaap: a row of houses down the hill, every one its own colour, with white trim and steps to the street.
const PAINT: Array[Color] = [Color("#f27d9b"), Color("#4fc4b8"), Color("#ffc94d"), Color("#8fd06a"), Color("#6fa8e8"), Color("#ff8a5c"), Color("#b58ae0")]

const WHITES: Array[Color] = [Color("#fffaf0"), Color("#f4efe4"), Color("#fdf3e0")]
const BLUES: Array[Color] = [Color("#5b9bd8"), Color("#8cc0ea"), Color("#3f7fc4"), Color("#a9d4f2"), Color("#6fb1e0")]

func _houses(pal: Dictionary, wb: Rect2, paint := PAINT) -> void:
	var gap := 74.0
	for col in 1 + int(ceilf(maxf(0.0, m._ox()) / 78.0)):
		for y: float in _rows(gap, wb):
			var id := roundf((y - m.coast_phase) / gap) + 17.0 * float(col)
			var x: float = m.ROAD_LEFT - 86.0 - 78.0 * float(col) + m.bend_at(y + gap * 0.5) - m.passage.slid()
			var jig := fposmod(sin(id * 12.9898) * 43758.5453, 1.0)
			if jig > (0.88 if col == 0 else 0.5): # a small garden
				for p: Vector2 in [Vector2(12, 14), Vector2(36, 34), Vector2(14, 44)]: # clipped hedges, square like the houses
					m.draw_rect(Rect2(Vector2(x, y) + p + Vector2(3.0, 4.0), Vector2(22.0, 20.0)), Color(0, 0, 0, 0.16))
					m.draw_rect(Rect2(Vector2(x, y) + p, Vector2(22.0, 20.0)), pal["palm_dark"])
					m.draw_rect(Rect2(Vector2(x, y) + p + Vector2(3.0, 2.0), Vector2(14.0, 11.0)), pal["palm_leaf"])
				continue
			var wall: Color = paint[absi(int(id) * 3 + int(jig * 2.0)) % paint.size()]
			var r := Rect2(x, y + 3.0, 64.0, 69.0)
			m.draw_rect(Rect2(r.position + Vector2(5.0, 6.0), r.size), Color(0, 0, 0, 0.18))
			m.draw_rect(r, wall.darkened(0.34))
			m.draw_rect(Rect2(r.position + Vector2(4.0, 4.0), Vector2(56.0, 29.0)), wall.darkened(0.2))
			m.draw_rect(Rect2(r.position + Vector2(10.0 + 26.0 * jig, 11.0), Vector2(10.0, 9.0)), wall.darkened(0.45))
			var front := Rect2(r.position.x, r.position.y + 36.0, 64.0, 33.0)
			m.draw_rect(front, wall)
			m.draw_rect(Rect2(front.position - Vector2(1.0, 3.0), Vector2(66.0, 5.0)), Color("#fffaf0"))
			for wx: float in [7.0, 45.0]:
				m.draw_rect(Rect2(front.position + Vector2(wx, 8.0), Vector2(12.0, 14.0)), Color("#fffaf0"))
				m.draw_rect(Rect2(front.position + Vector2(wx + 2.0, 10.0), Vector2(8.0, 10.0)), Color("#2f4668"))
			m.draw_rect(Rect2(front.position + Vector2(26.0, 9.0), Vector2(12.0, 24.0)), Color("#fffaf0"))
			m.draw_rect(Rect2(front.position + Vector2(28.0, 11.0), Vector2(8.0, 22.0)), Color("#7a4a34"))

# Table Mountain from above: fynbos, grey cliffs with gullies, the flat top, and the cloud that pours over its edge.
func _mountain(pal: Dictionary, wb: Rect2) -> void:
	var foot: float = m.ROAD_LEFT - 26.0
	_edge(pal["palm_dark"].lerp(pal["sand"], 0.4), foot + 5.0, 3.0, 0.03, 0.6, wb)
	_edge(pal["rock_dark"].darkened(0.2), foot - 1.0, 4.0, 0.05, 1.3, wb)
	_edge(pal["rock_dark"], foot - 6.0, 4.0, 0.05, 1.3, wb)
	_edge(pal["rock"], foot - 15.0, 6.0, 0.05, 1.3, wb)
	_edge(pal["rock"].lightened(0.2), foot - 25.0, 4.0, 0.05, 1.3, wb)
	for y: float in _rows(67.0, wb): # gullies cut into the face, dark on one side and sunlit on the other
		var jig := fposmod(sin(roundf((y - m.coast_phase) / 67.0) * 12.9898) * 43758.5453, 1.0)
		var at := Vector2(foot + m.bend_at(y), y + jig * 34.0)
		var deep := 7.0 + 9.0 * jig
		m.draw_colored_polygon(PackedVector2Array([at + Vector2(-34.0, -3.0), at + Vector2(-3.0, -deep), at + Vector2(-9.0, deep * 0.5)]), pal["rock_dark"])
		m.draw_colored_polygon(PackedVector2Array([at + Vector2(-34.0, -3.0), at + Vector2(-9.0, deep * 0.5), at + Vector2(-12.0, deep * 1.5)]), pal["rock"].lightened(0.3))
		m.draw_line(at + Vector2(-24.0, 27.0), at + Vector2(-7.0, 24.0), pal["rock_dark"], 2.0)
	_edge(pal["top"].darkened(0.3), foot - 32.0, 2.0, 0.05, 1.3, wb)
	_edge(pal["top"], foot - 36.0, 2.0, 0.05, 1.3, wb)
	# The tablecloth: one white sheet with a slow ragged hem, thin in places
	for layer in 2:
		var hem := PackedVector2Array()
		var back := PackedVector2Array()
		for y: float in _rows(13.0, wb):
			var wy: float = snappedf(y - m.coast_phase, 1.0)
			var puff := 17.0 * sin(wy * 0.0042 + 0.8) + 5.0 * absf(sin(wy * 0.06 + float(layer) * 1.1 + m.wave_time * 0.12)) + 3.0 * sin(wy * 0.021 - m.wave_time * 0.25)
			var x: float = foot - (39.0 if layer == 0 else 47.0) + m.bend_at(y)
			hem.append(Vector2(x + puff, y))
			back.append(Vector2(x - (62.0 if layer == 0 else 44.0) - 12.0 * sin(wy * 0.011) - 6.0 * absf(sin(wy * 0.045)) - puff * 0.5, y))
		back.reverse()
		hem.append_array(back)
		m.draw_colored_polygon(hem, Color(1, 1, 1, 0.55 if layer == 0 else 0.92))
	for y: float in _rows(980.0, wb): # the cable car
		var low := Vector2(m.ROAD_LEFT - 17.0 + m.bend_at(y + 60.0), y + 60.0)
		var high := Vector2(foot - 38.0 + m.bend_at(y - 70.0), y - 70.0)
		m.draw_rect(Rect2(high - Vector2(12.0, 8.0), Vector2(18.0, 16.0)), INK)
		m.draw_rect(Rect2(high - Vector2(10.0, 6.0), Vector2(14.0, 12.0)), Color("#f4ead6"))
		m.draw_line(low, high, INK, 1.6)
		m.draw_line(low + Vector2(5.0, 2.0), high + Vector2(5.0, 2.0), INK, 1.6)
		m.draw_rect(Rect2(low - Vector2(9.0, 7.0), Vector2(20.0, 16.0)), INK)
		m.draw_rect(Rect2(low - Vector2(7.0, 5.0), Vector2(16.0, 12.0)), Color("#c8553d"))
		for k in 2: # one goes up, one comes down
			var t := 0.5 + 0.36 * sin(m.wave_time * 0.32) * (1.0 if k == 0 else -1.0)
			var at := low.lerp(high, t) + Vector2(5.0, 2.0) * float(k)
			m.draw_circle(at + Vector2(3.0, 5.0), 6.5, Color(0, 0, 0, 0.16))
			m.draw_circle(at, 6.5, INK)
			m.draw_circle(at, 4.8, Color("#ff6b4a") if k == 0 else Color("#36c2b4"))
			m.draw_circle(at - Vector2(1.2, 1.2), 1.8, Color("#fff3d6"))

# Big square slabs, light and dark.
func _paving(pal: Dictionary, wb: Rect2, from: float) -> void:
	for y: float in _rows(48.0, wb):
		var row := absi(int(roundf((y - m.coast_phase) / 48.0)))
		var x: float = m.ROAD_LEFT - 24.0
		var k := row
		while x > from:
			if k % 2 == 0:
				m.draw_rect(Rect2(x + m.bend_at(y), y, 23.0, 47.0), pal["sand_dune"])
			x -= 24.0
			k += 1

# A street of tall houses: a flat roof, and below it the front with lit windows. Some carry a screen.
func _buildings(pal: Dictionary, wb: Rect2, x: float, way: float, screens: float) -> void:
	var gap := 212.0
	var wide := 74.0
	var big := land(pal) == "square" # screens from top to bottom, and the red steps
	for col in 1 + int(ceilf(maxf(0.0, m._ox()) / (wide + 6.0))):
		for y: float in _rows(gap, wb):
			var id := roundf((y - m.coast_phase) / gap) + (40.0 if way < 0.0 else 0.0) + 17.0 * float(col)
			var jig := fposmod(sin(id * 12.9898) * 43758.5453, 1.0)
			var bend: float = m.bend_at(y + gap * 0.5)
			var at: float = x + bend + (wide + 6.0) * float(col) * way + (0.0 if way > 0.0 else -wide)
			var tall := (158.0 if big and col == 0 else 88.0) + 34.0 * jig
			if big and col == 0 and way < 0.0 and posmod(int(id), 4) == 0:
				_red_steps(Rect2(maxf(at, 2.0 - m._ox()), y + 6.0, minf(wide, at + wide - 2.0 + m._ox()), gap - 18.0))
				continue
			var body := Rect2(at, y + 4.0, wide, gap - 14.0)
			var wall: Color = pal["wall"].lerp([Color("#7a5a78"), Color("#4a6a86"), Color("#86705a")][int(jig * 2.99)], 0.4).darkened(minf(0.3, 0.1 * float(col)))
			m.draw_rect(Rect2(body.position + Vector2(-5.0 if way < 0.0 else 0.0, 7.0), body.size + Vector2(5.0, 0.0)), Color(0, 0, 0, 0.22))
			m.draw_rect(body, wall.darkened(0.42))
			m.draw_rect(Rect2(body.position + Vector2(4.0, 4.0), Vector2(wide - 8.0, body.size.y - tall - 6.0)), wall.darkened(0.28))
			m.draw_rect(Rect2(body.position + Vector2(13.0 + 20.0 * jig, 15.0), Vector2(17.0, 15.0)), wall.darkened(0.5))
			var front := Rect2(at, body.end.y - tall, wide, tall)
			m.draw_rect(front, wall.darkened(0.12))
			m.draw_rect(Rect2(front.position, Vector2(wide, 3.0)), wall.lightened(0.18))
			if col == 0 and fposmod(jig * 7.0, 1.0) < screens:
				var sx: float = (x + 5.0 if way > 0.0 else x - 57.0) + bend
				_screen(Rect2(minf(sx, 478.0 + m._ox()) if way > 0.0 else maxf(sx, 3.0 - m._ox()), front.position.y + 9.0, 52.0, minf(tall - 24.0, 98.0)), absi(int(id)) % 5)
				if big: # a second one below it
					_screen(Rect2(minf(sx, 478.0 + m._ox()) if way > 0.0 else maxf(sx, 3.0 - m._ox()), front.position.y + 115.0, 52.0, tall - 124.0), -1 - absi(int(id)) % 3)
				continue
			for row in int((tall - 16.0) / 17.0):
				for k in 4:
					var lit := fposmod(sin(id * 3.1 + float(row) * 7.7 + float(k) * 13.3) * 91.7, 1.0)
					m.draw_rect(Rect2(front.position + Vector2(9.0 + 16.0 * float(k), 10.0 + 17.0 * float(row)), Vector2(8.0, 10.0)), Color("#ffd27a") if lit > 0.55 else wall.darkened(0.45))

# The red steps of Times Square, with people resting on them. They glow from below.
func _red_steps(r: Rect2) -> void:
	m.draw_rect(r.grow(5.0), Color(1.0, 0.25, 0.2, 0.12))
	m.draw_rect(r, INK)
	var n := 11
	var h := (r.size.y - 6.0) / float(n)
	for k in n:
		var step := Rect2(r.position.x + 3.0, r.position.y + 3.0 + h * float(k), r.size.x - 6.0, h)
		m.draw_rect(step, Color("#c8322c").lightened(0.05 * float(k % 2)))
		m.draw_rect(Rect2(step.position, Vector2(step.size.x, 3.0)), Color("#ff7a63"))
		if k % 2 == 1:
			var at := step.position + Vector2(9.0 + fposmod(float(k) * 17.0, maxf(1.0, step.size.x - 18.0)), h * 0.6)
			m.draw_circle(at + Vector2(1.5, 2.5), 6.0, Color(0, 0, 0, 0.25))
			m.draw_rect(Rect2(at - Vector2(6.0, 2.0), Vector2(12.0, 7.0)), PAINT[k % PAINT.size()])
			m.draw_circle(at - Vector2(0.0, 2.0), 3.8, [Color("#5b3a29"), Color("#c98f63"), Color("#8a5a3c")][k % 3])

# Glowing screens with brands of our own world. Slow and soft: the road stays the brightest thing.
const BRANDS: Array[String] = ["ZAP", "GOAT AIR", "NAP CO", "BUZZ FM", "YOUR AD"]

func _screen(r: Rect2, brand: int) -> void:
	var t: float = m.wave_time
	if brand < 0: # only moving colour: a sunset, a wave or falling confetti
		m.draw_rect(r.grow(3.0), INK)
		var rows := int(r.size.y / 6.0)
		for k in rows:
			var line := Rect2(r.position.x, r.position.y + r.size.y * float(k) / float(rows), r.size.x, r.size.y / float(rows) + 0.5)
			var p := 0.5 + 0.5 * sin(float(k) * 0.7 - t * 0.9)
			var pair: Array = [[Color("#ff8a5c"), Color("#7a3f8f")], [Color("#58d6d0"), Color("#2a5fa8")], [Color("#ffd166"), Color("#e8553f")]][-1 - brand]
			m.draw_rect(line, (pair[0] as Color).lerp(pair[1], p))
		return
	if brand == 4: # this one is for the ad pack
		var ad: Dictionary = m.signs.for_house((1 if r.position.x > 270.0 else 0) + int(roundf((r.position.y - m.coast_phase) / 212.0)))
		if not ad.is_empty():
			m.draw_rect(r.grow(7.0), Color(1.0, 0.9, 0.7, 0.13))
			m.draw_rect(r.grow(3.0), INK)
			m.signs.show_ad(r, ad)
			return
	var back: Color = [Color("#e8553f"), Color("#3f9fc4"), Color("#4a4590"), Color("#2aa394"), Color("#e9b94a")][brand]
	m.draw_rect(r.grow(7.0), Color(back, 0.13))
	m.draw_rect(r.grow(3.0), INK)
	m.draw_rect(r, back)
	var c := r.get_center() - Vector2(0.0, 8.0)
	match brand:
		0: # a fizzy drink
			m.draw_rect(Rect2(c - Vector2(8.0, 13.0), Vector2(16.0, 27.0)), Color("#fff3d6"))
			m.draw_colored_polygon(PackedVector2Array([c + Vector2(3, -9), c + Vector2(-5, 3), c + Vector2(0, 3), c + Vector2(-2, 11), c + Vector2(5, -1), c + Vector2(0, -1)]), back)
			for k in 3:
				var up := fposmod(t * 0.35 + float(k) * 0.33, 1.0)
				m.draw_circle(c + Vector2(-17.0 + 17.0 * float(k), 14.0 - 26.0 * up), 2.0, Color(1, 1, 1, 0.8 * (1.0 - up)))
		1: # a goat that flies
			var g := c + Vector2(sin(t * 0.6) * 9.0, sin(t * 1.3) * 3.0)
			m.draw_rect(Rect2(g + Vector2(-9.0, -4.0), Vector2(17.0, 9.0)), Color("#fff3d6"))
			m.draw_rect(Rect2(g + Vector2(7.0, -10.0), Vector2(8.0, 8.0)), Color("#fff3d6"))
			m.draw_line(g + Vector2(9.0, -10.0), g + Vector2(5.0, -15.0), INK, 2.0)
			m.draw_line(g + Vector2(-3.0, 1.0), g + Vector2(-12.0, 9.0), Color("#ffd27a"), 5.0)
			for x: float in [-7.0, 5.0]:
				m.draw_line(g + Vector2(x, 5.0), g + Vector2(x - 2.0, 10.0), INK, 2.0)
		2: # a sleeping moon
			m.draw_circle(c, 13.0, Color("#ffe6a8"))
			m.draw_circle(c + Vector2(6.0, -4.0), 11.0, back)
			for k in 3:
				if fposmod(t * 0.5, 4.0) > float(k):
					m._say(c + Vector2(4.0 + 7.0 * float(k), 5.0 - 7.0 * float(k)), "Z", HORIZONTAL_ALIGNMENT_LEFT, 12.0, 8, Color("#fff3d6"))
		3: # a tune
			for k in 6:
				var h := 7.0 + 9.0 * absf(sin(t * 1.4 + float(k) * 1.1))
				m.draw_rect(Rect2(c.x - 23.0 + 8.0 * float(k), c.y + 13.0 - h, 6.0, h), Color("#fff3d6"))
		_: # free for whoever wants it
			m.draw_arc(c, 10.0, 0.0, TAU, 20, INK, 2.5)
			for x: float in [-3.5, 3.5]:
				m.draw_circle(c + Vector2(x, -2.0), 1.6, INK)
			m.draw_arc(c, 5.5, 0.3, PI - 0.3, 8, INK, 2.0)
	m._say(Vector2(r.position.x + 2.0, r.end.y - 5.0), BRANDS[brand], HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 4.0, 10, INK if brand == 4 else Color("#fff3d6"))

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
	if m.passage.inland() > 0.0:
		_far_side(pal, wb)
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
		"tunnel":
			m.draw_rect(Rect2(x - 60.0, wb.position.y, wb.end.x - x + 60.0, wb.size.y), pal["ocean_azure"])
			_shoal(wb, x + 22.0, wb.end.x, 5.0)
			_glass(pal, x + 2.0, wb)
		"gorge":
			_blobs(pal, wb, 210.0, 44.0, 13.0, pal["rock"], true)
		"savanna":
			_hippos(pal, wb)
		"lake":
			_drowned(wb)
		"molten", "crystal":
			_blobs(pal, wb, 260.0, 44.0, 13.0, pal["rock_dark"], true)
		"dino":
			_blobs(pal, wb, 380.0, 44.0, 12.0, pal["rock"], true)
		"avenue", "square":
			m.draw_rect(Rect2(x - 60.0, wb.position.y, wb.end.x - x + 60.0, wb.size.y), pal["sand"])
			m.strip(x, 20.0, pal["sand_wet"], wb)
			for y: float in _rows(34.0, wb):
				m.draw_line(Vector2(x + m.bend_at(y), y), Vector2(x + 18.0 + m.bend_at(y), y), pal["sand_dune"], 2.0)
			_buildings(pal, wb, x + 18.0, 1.0, 1.0 if land(pal) == "square" else 0.45)
		"cliff", "city", "kaap", "table", "medina", "pines", "kasbah", "lagos": # a low wall between the road and the drop
			var stone: Color = pal["wall"]
			m.strip(x - 2.0, 15.0, stone.darkened(0.45), wb)
			for y: float in _rows(32.0, wb):
				var bx: float = x + m.bend_at(y + 15.0)
				m.draw_rect(Rect2(bx + 1.0, y + 1.0, 10.0, 29.0), stone)
				m.draw_rect(Rect2(bx + 1.0, y + 1.0, 3.0, 29.0), stone.lightened(0.2))
			_blobs(pal, wb, 390.0, 34.0, 11.0, pal["rock"] if pal.has("rock") else stone, true)
		"wrecks":
			_ships(pal, wb)
		"bones":
			_blobs(pal, wb, 700.0, 40.0, 11.0, pal["rock"], true)
			_ships(pal, wb, 2100.0)
		"loango":
			_hippos(pal, wb)
		"lion", "limbe":
			_blobs(pal, wb, 300.0, 42.0, 13.0, pal["rock"], true)
		"luna":
			_blobs(pal, wb, 420.0, 42.0, 12.0, pal["rock_dark"], true)
		"home": # round granite, with cormorants
			_blobs(pal, wb, 360.0, 42.0, 14.0, pal["rock"], true)
		"stilts" when m.passage.inland() <= 0.0:
			_town(pal, wb)
		"ruins", "argan":
			_blobs(pal, wb, 330.0, 42.0, 12.0, pal["rock_dark"], true)
		"dakar":
			_blobs(pal, wb, 340.0, 38.0, 12.0, pal["rock"], true)
			_island(pal, wb)
		"lava":
			_blobs(pal, wb, 310.0, 40.0, 12.0, pal["rock_dark"], true)
		"desert": # reefs under clear water
			_blobs(pal, wb, 230.0, 104.0, 17.0, Color(pal["reef"], 0.55), false)
		"hills" when m.passage.inland() <= 0.0:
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

# The other side of the road when there is no sea: it comes in as the water falls back.
func _far_side(pal: Dictionary, wb: Rect2) -> void:
	var late: float = (1.0 - m.passage.inland()) * (wb.end.x - m.ROAD_RIGHT + 60.0)
	m.strip(m.ROAD_RIGHT - 2.0, 12.0, Color(pal["sand_wet"], m.passage.inland()), wb)
	if land(pal) in ["dunes", "ghost", "deadvlei"]:
		_dunes(pal, wb, 1.0, late)
		return
	if land(pal) in ["forest", "bai"]: # trees on this side as well
		for i in 3:
			_edge((pal["palm_dark"] as Color).darkened(0.08 * float(i)), m.ROAD_RIGHT + 34.0 + 20.0 * float(i) + late, 11.0, 0.05, float(i) * 1.7, wb, 1.0)
		return
	if land(pal) == "blue": # the mountains behind the town
		for i in 3:
			_edge((pal["palm_dark"] as Color).lerp(pal["sand_dune"], 0.55 - 0.2 * float(i)), m.ROAD_RIGHT + 30.0 + 20.0 * float(i) + late, 10.0, 0.024, float(i) * 1.7, wb, 1.0)
		return
	for i in 2:
		_edge(pal["sand_dune"].darkened(0.05 * float(i)), m.ROAD_RIGHT + 56.0 + 40.0 * float(i) + late, 17.0, 0.009, 3.0 + float(i) * 1.7, wb, 1.0)

# Long red dunes side by side, each with a sunlit crest and a shaded slope behind it.
func _dunes(pal: Dictionary, wb: Rect2, side: float, late := 0.0) -> void:
	var foot: float = m.ROAD_LEFT if side < 0.0 else m.ROAD_RIGHT
	for i in 3 + int(m._ox() / 60.0):
		var x := foot + side * (46.0 + 44.0 * float(i) + late)
		var deep: Color = (pal["sand_dune"] as Color).darkened(0.035 * float(i))
		_edge(deep, x, 15.0, 0.0068 + 0.0011 * float(i), float(i) * 2.3 + side, wb, side)
		_edge((pal["sand"] as Color).lightened(0.13), x + side * 13.0, 15.0, 0.0068 + 0.0011 * float(i), float(i) * 2.3 + side, wb, side)
		_edge((pal["sand"] as Color).lerp(deep, 0.35), x + side * 17.0, 15.0, 0.0068 + 0.0011 * float(i), float(i) * 2.3 + side, wb, side)

# Fills everything left of a wavy line that moves with the road, or right of it.
func _edge(col: Color, x: float, wide: float, freq: float, shift: float, wb: Rect2, side := -1.0) -> void:
	x += side * m.passage.slid()
	var out := wb.position.x - 90.0 if side < 0.0 else wb.end.x + 90.0
	if (out - x) * side < 60.0: # slid off the screen
		return
	var shape := PackedVector2Array([Vector2(out, wb.position.y - 30.0)])
	for y: float in _rows(26.0, wb):
		var wy: float = snappedf(y - m.coast_phase, 1.0)
		shape.append(Vector2(m.bend_at(y) + x + (sin(wy * freq + shift) + 0.6 * sin(wy * freq * 2.7 + shift * 3.0)) * wide, y))
	shape.append(Vector2(out, wb.end.y + 60.0))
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

# Nouadhibou: old ships left in the shallows, every one a different rust.
func _ships(pal: Dictionary, wb: Rect2, gap := 610.0) -> void:
	for y: float in _rows(gap, wb):
		var id := roundf((y - m.coast_phase) / gap)
		var jig := fposmod(sin(id * 12.9898) * 43758.5453, 1.0)
		var at := Vector2(m.ROAD_RIGHT + 92.0 + 22.0 * jig, y + jig * 170.0)
		at.x += m.bend_at(at.y)
		var turn := Transform2D(-0.34 + 0.68 * fposmod(jig * 7.0, 1.0), at)
		var rust: Color = [Color("#9a4b2c"), Color("#7d4a3a"), Color("#a8623a")][absi(int(id)) % 3]
		var hull := PackedVector2Array([Vector2(0, -92), Vector2(17, -62), Vector2(23, -18), Vector2(23, 62), Vector2(14, 80), Vector2(-14, 80), Vector2(-23, 62), Vector2(-23, -18), Vector2(-17, -62)])
		var foam := PackedVector2Array()
		for p in hull:
			foam.append(turn * (p * (1.09 + 0.02 * sin(m.wave_time * 1.4 + id))))
		m.draw_colored_polygon(foam, Color(pal["foam"], 0.5))
		m.draw_colored_polygon(turn * hull, rust.darkened(0.35))
		var deck := PackedVector2Array()
		for p in hull:
			deck.append(turn * (p * Vector2(0.8, 0.92)))
		m.draw_colored_polygon(deck, rust)
		_box(turn, Rect2(-13.0, 26.0, 26.0, 34.0), Color("#e2d3b8")) # the bridge, windows out
		_box(turn, Rect2(-10.0, 30.0, 20.0, 5.0), INK)
		m.draw_circle(turn * Vector2(0.0, 50.0), 6.5, INK)
		m.draw_circle(turn * Vector2(0.0, 50.0), 4.6, rust.lightened(0.15))
		for k in 3: # holds with the sea in them
			_box(turn, Rect2(-11.0, -56.0 + 26.0 * float(k), 22.0, 17.0), INK)
			_box(turn, Rect2(-9.0, -54.0 + 26.0 * float(k), 18.0, 13.0), pal["ocean_azure"] if k != 1 else rust.darkened(0.5))
		if absi(int(id)) % 2 == 0: # a gull has moved in
			m.draw_circle(turn * Vector2(5.0, 20.0), 2.6, Color("#fffaf0"))

# Ganvie: houses on legs out in the lake, and people who paddle to the neighbours.
func _town(pal: Dictionary, wb: Rect2) -> void:
	for y: float in _rows(128.0, wb):
		var id := roundf((y - m.coast_phase) / 128.0)
		var jig := fposmod(sin(id * 12.9898) * 43758.5453, 1.0)
		var at := Vector2(m.ROAD_RIGHT + 74.0 + jig * 34.0 + m.bend_at(y), y + jig * 30.0)
		if absi(int(id)) % 3 == 2:
			_canoe(at + Vector2(0.0, sin(m.wave_time * 0.8 + id) * 5.0), 0.9, 0.5 - jig, pal)
		else:
			_on_legs(at, 0.95, int(id), pal)

func _on_legs(at: Vector2, sc: float, id: int, pal: Dictionary) -> void:
	var wall: Color = [Color("#e0875a"), Color("#58b0a8"), Color("#e6c264"), Color("#c96a6a")][absi(id) % 4]
	m.draw_rect(Rect2(at + Vector2(-19.0, -13.0) * sc, Vector2(48.0, 42.0) * sc), Color(0.05, 0.15, 0.18, 0.22))
	for p: Vector2 in [Vector2(-21, -19), Vector2(21, -19), Vector2(-21, 21), Vector2(21, 21)]:
		m.draw_arc(at + p * sc, 4.5 * sc + sin(m.wave_time * 1.5 + float(id)), 0.0, TAU, 12, Color(pal["foam"], 0.5), 1.4)
		m.draw_circle(at + p * sc, 2.6 * sc, INK)
	m.draw_rect(Rect2(at + Vector2(-22.0, -20.0) * sc, Vector2(44.0, 42.0) * sc), Color("#8a6446")) # the deck
	m.draw_rect(Rect2(at + Vector2(-17.0, -17.0) * sc, Vector2(34.0, 29.0) * sc), wall.darkened(0.3))
	m.draw_rect(Rect2(at + Vector2(-17.0, -17.0) * sc, Vector2(34.0, 13.0) * sc), Color("#b9a184"))
	m.draw_rect(Rect2(at + Vector2(-17.0, -4.0) * sc, Vector2(34.0, 13.0) * sc), Color("#9c8264"))
	for k in 5:
		m.draw_line(at + Vector2(-14.0 + 7.0 * float(k), -16.0) * sc, at + Vector2(-14.0 + 7.0 * float(k), 8.0) * sc, Color("#86704f"), 1.4)
	m.draw_rect(Rect2(at + Vector2(-17.0, 9.0) * sc, Vector2(34.0, 5.0) * sc), wall)

func _canoe(at: Vector2, sc: float, turned: float, pal: Dictionary) -> void:
	var turn := Transform2D(turned, at)
	m.draw_arc(at, 26.0 * sc, 0.4, 2.7, 12, Color(pal["foam"], 0.35), 2.0)
	m.draw_colored_polygon(turn * PackedVector2Array([Vector2(0, -27) * sc, Vector2(5.5, -12) * sc, Vector2(5.5, 12) * sc, Vector2(0, 26) * sc, Vector2(-5.5, 12) * sc, Vector2(-5.5, -12) * sc]), Color("#5a3d2c"))
	for k in 3: # tomatoes, greens and the one who paddles
		_box(turn, Rect2(-3.6 * sc, (-14.0 + 9.0 * float(k)) * sc, 7.2 * sc, 6.0 * sc), [Color("#d8443a"), Color("#6aa84a"), Color("#e8b04a")][k])
	m.draw_circle(turn * (Vector2(0.0, 16.0) * sc), 6.4 * sc, Color("#e8cf96"))
	m.draw_circle(turn * (Vector2(0.0, 16.0) * sc), 2.4 * sc, Color("#c4a060"))
	var dip := sin(m.wave_time * 2.2) * 5.0
	m.draw_line(turn * (Vector2(3.0, 15.0) * sc), turn * (Vector2(15.0, 12.0 + dip) * sc), Color("#8a6446"), 2.0)

# Goree, across the water from Dakar. Nothing here is a joke.
func _island(pal: Dictionary, wb: Rect2) -> void:
	for y: float in _rows(14000.0, wb):
		var at := Vector2(m.ROAD_RIGHT + 128.0 + m.bend_at(y), y)
		for r: Array in [[1.1, Color(pal["foam"], 0.6)], [1.0, pal["rock_dark"]], [0.88, pal["sand_dune"]]]:
			var land_of := PackedVector2Array()
			for k in 22:
				var a := TAU * float(k) / 22.0
				land_of.append(at + Vector2(cos(a) * 62.0, sin(a) * 210.0) * float(r[0]) * (1.0 + 0.06 * sin(float(k) * 2.4)))
			m.draw_colored_polygon(land_of, r[1])
		m.draw_circle(at + Vector2(-18.0, -150.0), 25.0, pal["rock_dark"]) # the round fort
		m.draw_circle(at + Vector2(-18.0, -150.0), 21.0, Color("#c98f6a"))
		m.draw_circle(at + Vector2(-18.0, -150.0), 11.0, pal["sand"])
		for k in 7: # houses in warm old colours
			var r := Rect2(at + Vector2(-46.0 + 6.0 * absf(float(k) - 3.0), -106.0 + 38.0 * float(k)), Vector2(30.0, 27.0))
			var wall: Color = [Color("#e8a05c"), Color("#e07a5a"), Color("#f0c87a"), Color("#d9695a")][k % 4]
			m.draw_rect(Rect2(r.position + Vector2(4.0, 5.0), r.size), Color(0, 0, 0, 0.2))
			m.draw_rect(r, wall.darkened(0.25))
			m.draw_rect(r.grow(-3.0), wall)
			m.draw_rect(Rect2(r.position + Vector2(3.0, 19.0), Vector2(24.0, 4.0)), Color("#8a4a3a"))
		for p: Vector2 in [Vector2(2, -88), Vector2(8, 10), Vector2(0, 96), Vector2(-22, 176)]:
			m.draw_circle(at + p, 13.0, pal["palm_dark"])
			m.draw_circle(at + p - Vector2(2.0, 2.0), 8.5, pal["palm_leaf"])

# Tufts on the plain.
func _grass(pal: Dictionary, wb: Rect2) -> void:
	for y: float in _rows(47.0, wb):
		var id := roundf((y - m.coast_phase) / 47.0)
		var jig := fposmod(sin(id * 12.9898) * 43758.5453, 1.0)
		var at := Vector2(m.ROAD_LEFT - 30.0 - jig * 120.0 + m.bend_at(y), y)
		for k: float in [-4.0, 0.0, 4.0]:
			m.draw_line(at + Vector2(k * 0.5, 5.0), at + Vector2(k * 1.5, -5.0), pal["palm_leaf"], 2.0)

# Hippos in the river: eyes, ears and a yawn now and then.
func _hippos(pal: Dictionary, wb: Rect2) -> void:
	for y: float in _rows(430.0, wb):
		var id := roundf((y - m.coast_phase) / 430.0)
		var jig := fposmod(sin(id * 12.9898) * 43758.5453, 1.0)
		for k in 1 + int(jig * 2.9):
			var at := Vector2(m.ROAD_RIGHT + 78.0 + 24.0 * float(k % 2) + jig * 16.0, y + 38.0 * float(k) + sin(m.wave_time * 1.1 + id + float(k)) * 2.0)
			at.x += m.bend_at(at.y)
			m.draw_circle(at, 17.0 + sin(m.wave_time * 1.6 + float(k)) * 1.5, Color(pal["foam"], 0.3))
			m.draw_circle(at + Vector2(0.0, 5.0), 11.0, Color("#6d5660"))
			m.draw_circle(at - Vector2(0.0, 6.0), 8.5, Color("#7d6470"))
			var yawn := maxf(0.0, sin(m.wave_time * 0.7 + id * 2.0 + float(k)) - 0.6) * 12.0
			if yawn > 0.0:
				m.draw_circle(at - Vector2(0.0, 9.0), yawn, Color("#e88f9a"))
			for side: float in [-1.0, 1.0]:
				m.draw_circle(at + Vector2(side * 7.5, 0.0), 2.8, Color("#5a4650"))
				m.draw_circle(at + Vector2(side * 4.0, -12.0), 1.6, INK)

# The trees that stood here before the dam, bare and grey, up to their knees in the lake.
func _drowned(wb: Rect2) -> void:
	for y: float in _rows(170.0, wb):
		var id := roundf((y - m.coast_phase) / 170.0)
		var jig := fposmod(sin(id * 12.9898) * 43758.5453, 1.0)
		var at := Vector2(m.ROAD_RIGHT + 66.0 + jig * 58.0, y + jig * 60.0)
		at.x += m.bend_at(at.y)
		m.draw_arc(at, 9.0 + sin(m.wave_time * 1.4 + id) * 1.5, 0.0, TAU, 16, Color(1, 1, 1, 0.4), 1.8)
		var wood := Color("#6b6059")
		var top := at + Vector2(6.0, -24.0)
		m.draw_line(at + Vector2(3.0, 2.0), at + Vector2(26.0, 12.0), Color(0, 0, 0, 0.13), 4.0)
		m.draw_line(at, top, wood, 4.5)
		for p: Vector2 in [Vector2(-11, -9), Vector2(10, -8), Vector2(1, -13)]:
			m.draw_line(top, top + p, wood, 2.6)
			m.draw_line(top + p * 0.6, top + p * 0.6 + Vector2(p.y, p.x) * 0.45, wood, 1.8)

const FISH: Array[Color] = [Color("#ffc94d"), Color("#ff8a5c"), Color("#d8f3f7"), Color("#8fe0b0")]

func _fish(at: Vector2, way: float, s: float, col: Color, wag: float) -> void:
	var out := PackedVector2Array()
	for p: Vector2 in [Vector2(12, 0), Vector2(5, -5), Vector2(-5, -3.5), Vector2(-8, 0), Vector2(-5, 3.5), Vector2(5, 5)]:
		out.append(at + Vector2(p.x * way, p.y) * s)
	m.draw_colored_polygon(out, col)
	m.draw_colored_polygon(PackedVector2Array([at + Vector2(-6.0 * way, 0.0) * s, at + Vector2(-14.0 * way, -5.0 + wag) * s, at + Vector2(-14.0 * way, 5.0 + wag) * s]), col.darkened(0.12))
	m.draw_circle(at + Vector2(7.0 * way, -1.0) * s, 1.3 * s, INK)

# Small schools beside the tunnel, and a stream of bubbles.
func _shoal(wb: Rect2, from: float, to: float, shift: float) -> void:
	var room := maxf(30.0, to - from)
	for y: float in _rows(150.0, wb):
		var id := roundf((y - m.coast_phase) / 150.0) + shift
		var jig := fposmod(sin(id * 12.9898) * 43758.5453, 1.0)
		var way := 1.0 if jig > 0.5 else -1.0
		var x := fposmod(jig * 900.0 + way * m.wave_time * (14.0 + 16.0 * jig), room + 60.0) - 30.0
		for k in 3:
			var at := Vector2(from + x - way * 17.0 * float(k), y + 40.0 * jig + (9.0 if k == 1 else 0.0) + sin(m.wave_time * 2.0 + id + float(k)) * 2.0)
			if at.x > from + 14.0 and at.x < to - 14.0:
				_fish(at, way, 0.9 + 0.5 * jig, FISH[int(jig * 3.99)], sin(m.wave_time * 9.0 + float(k)) * 2.0)
		m.draw_arc(Vector2(from + room * jig, y - 40.0 - fposmod(m.wave_time * 30.0, 60.0)), 3.0 + 2.0 * jig, 0.0, TAU, 10, Color(1, 1, 1, 0.35), 1.5)

# The foot of the glass wall.
func _glass(pal: Dictionary, x: float, wb: Rect2) -> void:
	m.strip(x, 14.0, Color("#2b3a4c"), wb)
	m.strip(x + 3.0, 3.0, Color(pal["sand_wet"], 0.9), wb)

# What is above the cars: the glass roof of the tunnel, and what swims over it.
func draw_over(pal: Dictionary, wb: Rect2) -> void:
	if pal.has("fog") and not m.state in [m.State.TITLE, m.State.MAP, m.State.LOBBY]:
		_fog(wb)
	if land(pal) != "tunnel" or m.state == m.State.TITLE or m.state == m.State.MAP or m.state == m.State.LOBBY:
		return
	var a: float = m.ROAD_LEFT - 12.0
	var b: float = m.ROAD_RIGHT + 12.0
	for y: float in _rows(300.0, wb): # steel ribs
		var x: float = m.bend_at(y)
		var rib := PackedVector2Array()
		for k in 13:
			var t := float(k) / 12.0
			rib.append(Vector2(lerpf(a, b, t) + x, y - sin(t * PI) * 26.0))
		m.draw_polyline(rib, Color(0.05, 0.12, 0.2, 0.20), 9.0)
		m.draw_polyline(rib, Color(pal["sand_wet"], 0.42), 4.0)
	m.strip(m.ROAD_LEFT + 60.0, 12.0, Color(1, 1, 1, 0.045), wb) # shine on the glass
	m.strip(m.ROAD_LEFT + 80.0, 4.0, Color(1, 1, 1, 0.045), wb)
	for y: float in _rows(1500.0, wb): # now and then a big one, just a shadow
		var id := roundf((y - m.coast_phase) / 1500.0)
		var at := Vector2(fposmod(m.wave_time * 46.0 + id * 260.0, 900.0) - 180.0, y + 60.0)
		_shade_fish(at, 5.4)

# The morning fog comes in from the sea in soft banks. It is thin over the road, so that you always see who is coming.
func _fog(wb: Rect2) -> void:
	var here: float = 1.0 - m.passage.inland()
	for y: float in _rows(210.0, wb):
		var id := roundf((y - m.coast_phase) / 210.0)
		var jig := fposmod(sin(id * 12.9898) * 43758.5453, 1.0)
		var x: float = m.ROAD_RIGHT + 96.0 + 26.0 * sin(m.wave_time * 0.25 + id) - 40.0 * jig
		m.draw_set_transform(Vector2(x + m.bend_at(y), y + jig * 60.0), 0.0, Vector2(1.0, 0.5))
		for k in 9: # many thin layers, so that no edge shows
			m.draw_circle(Vector2.ZERO, 236.0 - 22.0 * float(k), Color(0.93, 0.95, 0.95, 0.026 * here))
		m.draw_set_transform(Vector2.ZERO)

func _shade_fish(at: Vector2, s: float) -> void:
	var out := PackedVector2Array()
	for p: Vector2 in [Vector2(13, 0), Vector2(6, -5), Vector2(-5, -3), Vector2(-9, -1), Vector2(-15, -5), Vector2(-13, 0), Vector2(-15, 5), Vector2(-9, 1), Vector2(-5, 3), Vector2(6, 5)]:
		out.append(at + p * s)
	m.draw_colored_polygon(out, Color(0.02, 0.1, 0.2, 0.17))

# ─── THINGS ───────────────────────────────────────────────────────────────────

func draw_prop(kind: String, at: Vector2, sc: float, item: Dictionary, pal: Dictionary) -> void:
	var shade := Color(0, 0, 0, 0.17)
	var leaf: Color = pal["palm_leaf"]
	var dark: Color = pal["palm_dark"]
	if land(pal) in ["kaap", "table", "avenue", "square", "medina", "blue"] and kind == "planter": # only a narrow kerb is free here
		if fposmod(float(item["rot"]) * 10.0, 1.0) > 170.0 / (170.0 + maxf(0.0, m._ox())): # wide screens roll more things
			return
		at.x = m.ROAD_LEFT - 13.0
		sc *= 0.72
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
		"zebra":
			var turn := Transform2D(float(item["rot"]), at)
			_box(turn, Rect2(-9.0 * sc + 2.0, -4.5 * sc + 3.0, 18.0 * sc, 9.0 * sc), shade)
			_box(turn, Rect2(-9.0 * sc, -4.5 * sc, 18.0 * sc, 9.0 * sc), Color("#f7f1e4"))
			for k in 4:
				_box(turn, Rect2((-7.5 + 4.2 * float(k)) * sc, -4.5 * sc, 2.0 * sc, 9.0 * sc), INK)
			_box(turn, Rect2(9.0 * sc, -2.5 * sc, 7.0 * sc, 5.0 * sc), Color("#f7f1e4"))
			_box(turn, Rect2(14.0 * sc, -2.5 * sc, 3.0 * sc, 5.0 * sc), INK)
			_box(turn, Rect2(4.0 * sc, -1.0 * sc, 9.0 * sc, 2.0 * sc), INK) # mane
		"sheep":
			var turn := Transform2D(float(item["rot"]), at)
			m.draw_circle(at + Vector2(2.0, 3.0) * sc, 7.5 * sc, shade)
			for p: Vector2 in [Vector2(-3, -2), Vector2(3, -2), Vector2(0, 2)]:
				m.draw_circle(turn * (p * sc), 5.0 * sc, Color("#f7f1e4"))
			_box(turn, Rect2(6.0 * sc, -2.4 * sc, 5.0 * sc, 4.8 * sc), Color("#3a2f33"))
		"oryx": # long straight horns, black and white face
			var turn := Transform2D(float(item["rot"]), at)
			_box(turn, Rect2(-10.0 * sc + 2.0, -5.0 * sc + 3.0, 20.0 * sc, 10.0 * sc), shade)
			_box(turn, Rect2(-10.0 * sc, -5.0 * sc, 20.0 * sc, 10.0 * sc), Color("#b99a86"))
			_box(turn, Rect2(-10.0 * sc, -1.0 * sc, 20.0 * sc, 2.0 * sc), INK)
			_box(turn, Rect2(-14.0 * sc, -1.0 * sc, 4.0 * sc, 2.0 * sc), INK)
			_box(turn, Rect2(10.0 * sc, -2.6 * sc, 7.0 * sc, 5.2 * sc), Color("#fff3d6"))
			_box(turn, Rect2(12.0 * sc, -2.6 * sc, 2.4 * sc, 5.2 * sc), INK)
			for side: float in [-1.0, 1.0]:
				m.draw_line(turn * (Vector2(11.0, side * 1.8) * sc), turn * (Vector2(-3.0, side * 5.6) * sc), INK, 1.8)
		"meerkat": # a family on the look-out. They duck when you come near, and pop up again behind you
			m.draw_circle(at, 13.0 * sc, (pal["sand_wet"] as Color).darkened(0.1))
			m.draw_circle(at, 9.5 * sc, (pal["sand"] as Color).lightened(0.08))
			var up := clampf((absf(at.y - m.player_y + 40.0) - 120.0) / 60.0, 0.0, 1.0)
			for k in 3:
				var spot := at + Vector2(-9.0 + 9.0 * float(k), 2.0 + 4.0 * float(k % 2)) * sc
				m.draw_circle(spot, 3.8 * sc, Color("#5a3326"))
				var tall := 15.0 * sc * clampf(up * 1.4 - 0.2 * float(k), 0.0, 1.0)
				if tall < 1.5:
					continue
				var look := sin(m.wave_time * 1.3 + float(k) * 2.1 + float(item["rot"]))
				m.draw_line(spot + Vector2(3.0, 2.0) * sc, spot + Vector2(3.0 + tall * 0.5, 2.0), shade, 4.0 * sc)
				m.draw_line(spot, spot + Vector2(0.0, -tall), INK, 7.4 * sc)
				m.draw_line(spot, spot + Vector2(0.0, -tall), Color("#d9b083"), 5.0 * sc)
				m.draw_line(spot + Vector2(0.0, -tall * 0.2), spot + Vector2(0.0, -tall * 0.7), Color("#f6e2c0"), 2.4 * sc)
				var head := spot + Vector2(look * 1.4 * sc, -tall)
				m.draw_circle(head, 4.6 * sc, INK)
				m.draw_circle(head, 3.5 * sc, Color("#e6c296"))
				for side: float in [-1.0, 1.0]:
					m.draw_circle(head + Vector2(side * 1.7 + look, -0.3) * sc, 1.2 * sc, INK)
		"tuft": # dry grass on the sand
			for k in 7:
				var a := -PI * 0.5 + (float(k) - 3.0) * 0.27 + sin(m.wave_time * 0.8 + float(item["rot"])) * 0.06
				m.draw_line(at + Vector2(float(k) - 3.0, 3.0) * sc, at + Vector2(float(k) - 3.0, 3.0) * sc + Vector2.from_angle(a) * 14.0 * sc, leaf if k % 2 else leaf.lightened(0.22), 1.8)
		"weaver": # a camel thorn with a whole village of birds in it
			draw_prop("acacia", at, sc * 1.25, item, pal)
			m.draw_circle(at + Vector2(3.0, 4.0) * sc, 11.0 * sc, INK)
			m.draw_circle(at + Vector2(3.0, 4.0) * sc, 9.6 * sc, Color("#c99a55"))
			for k in 6:
				m.draw_circle(at + Vector2(3.0, 4.0) * sc + Vector2.from_angle(TAU * float(k) / 6.0) * 5.4 * sc, 1.5 * sc, Color("#6b4427"))
			for k in 2: # two of them are out
				var fly := at + Vector2.from_angle(m.wave_time * (1.1 + 0.3 * float(k)) + PI * float(k)) * 25.0 * sc
				m.draw_circle(fly, 1.9 * sc, INK)
		"windpump": # a wind pump and its round dam
			m.draw_circle(at + Vector2(16.0, 10.0) * sc, 11.0 * sc, INK)
			m.draw_circle(at + Vector2(16.0, 10.0) * sc, 9.0 * sc, Color("#6fb7c4"))
			m.draw_line(at + Vector2(6.0, 8.0) * sc, at, shade, 4.0)
			for k in 10:
				var a: float = m.wave_time * 0.9 + TAU * float(k) / 10.0
				m.draw_line(at + Vector2.from_angle(a) * 3.0 * sc, at + Vector2.from_angle(a) * 14.0 * sc, Color("#dfe6ee") if k % 2 else Color("#aab6c6"), 3.4 * sc)
			m.draw_colored_polygon(_shape(at, sc, [Vector2(0, -2), Vector2(-20, -7), Vector2(-20, 5), Vector2(0, 2)]), Color("#d8343f"))
			m.draw_circle(at, 3.0 * sc, INK)
		"giraffe":
			var turn := Transform2D(float(item["rot"]), at)
			_box(turn, Rect2(-9.0 * sc + 5.0, -4.5 * sc + 6.0, 34.0 * sc, 8.0 * sc), shade)
			_box(turn, Rect2(-10.0 * sc, -5.0 * sc, 19.0 * sc, 10.0 * sc), Color("#e9b658"))
			_box(turn, Rect2(9.0 * sc, -2.2 * sc, 18.0 * sc, 4.4 * sc), Color("#e9b658"))
			_box(turn, Rect2(26.0 * sc, -3.0 * sc, 8.0 * sc, 6.0 * sc), Color("#d79c45"))
			for p: Vector2 in [Vector2(-7, -3), Vector2(-2, 1), Vector2(-7, 2), Vector2(3, -3), Vector2(5, 2), Vector2(12, -1), Vector2(18, 0)]:
				_box(turn, Rect2(p * sc, Vector2(3.4, 2.6) * sc), Color("#9a5b2e"))
		"column": # some still stand, some have had enough
			if int(item["fronds"]) == 6:
				m.draw_circle(at + Vector2(6.0, 8.0) * sc, 11.0 * sc, shade)
				m.draw_circle(at, 11.0 * sc, pal["rock_dark"])
				m.draw_circle(at, 9.0 * sc, pal["rock"])
				for k in 8:
					m.draw_circle(at + Vector2.from_angle(TAU * float(k) / 8.0) * 8.6 * sc, 1.7 * sc, pal["rock_dark"])
				m.draw_circle(at, 5.5 * sc, (pal["rock"] as Color).lightened(0.3))
			else:
				var turn := Transform2D(float(item["rot"]), at)
				for k in 3:
					var r := Rect2((-22.0 + 16.0 * float(k)) * sc, (-6.0 + 1.5 * float(k % 2)) * sc, 13.0 * sc, 12.0 * sc)
					_box(turn, Rect2(r.position + Vector2(3.0, 4.0), r.size), shade)
					_box(turn, r, pal["rock_dark"])
					_box(turn, Rect2(r.position + Vector2(0.0, 1.5) * sc, Vector2(13.0, 6.0) * sc), pal["rock"])
		"arch": # an emperor drove through here once
			var r := Rect2(at - Vector2(25.0, 11.0) * sc, Vector2(50.0, 22.0) * sc)
			m.draw_rect(Rect2(r.position + Vector2(6.0, 9.0), r.size), shade)
			m.draw_rect(r, pal["rock_dark"])
			m.draw_rect(r.grow(-2.5 * sc), pal["rock"])
			m.draw_rect(Rect2(at - Vector2(9.0, 11.0) * sc, Vector2(18.0, 22.0) * sc), (pal["rock_dark"] as Color).darkened(0.35))
			for x: float in [-18.0, 18.0]:
				m.draw_circle(at + Vector2(x, 0.0) * sc, 5.0 * sc, (pal["rock"] as Color).lightened(0.3))
		"cypress":
			m.draw_circle(at + Vector2(7.0, 9.0) * sc, 9.0 * sc, shade)
			m.draw_circle(at, 9.0 * sc, dark)
			m.draw_circle(at - Vector2(1.5, 1.5) * sc, 6.0 * sc, leaf.lerp(dark, 0.4))
			m.draw_circle(at - Vector2(2.5, 2.5) * sc, 2.8 * sc, leaf)
		"pine": # an umbrella of needles
			m.draw_circle(at + Vector2(12.0, 14.0) * sc, 20.0 * sc, shade)
			m.draw_circle(at, 21.0 * sc, dark)
			for k in 7:
				m.draw_circle(at + Vector2.from_angle(TAU * float(k) / 7.0 + float(item["rot"])) * 12.0 * sc, 7.5 * sc, leaf.lerp(dark, 0.35))
			m.draw_circle(at - Vector2(2.0, 3.0) * sc, 9.0 * sc, leaf)
			m.draw_circle(at - Vector2(4.0, 5.0) * sc, 4.0 * sc, leaf.lightened(0.2))
		"argan": # the goats are up there for the fruit
			m.draw_circle(at + Vector2(9.0, 11.0) * sc, 21.0 * sc, shade)
			for b: Vector3 in [Vector3(-9, -3, 13), Vector3(9, -2, 13), Vector3(0, 7, 13), Vector3(0, -8, 12)]:
				m.draw_circle(at + Vector2(b.x, b.y) * sc, b.z * sc, dark)
			for b: Vector3 in [Vector3(-9, -5, 9), Vector3(8, -4, 9), Vector3(-1, 5, 9)]:
				m.draw_circle(at + Vector2(b.x, b.y) * sc, b.z * sc, leaf)
			for k in 3:
				var hide: Color = [Color("#fff3d6"), Color("#5a4038"), Color("#c98f5a")][k]
				var hop := maxf(0.0, sin(m.wave_time * 1.7 + float(k) * 2.1 + float(item["rot"]))) * 1.6
				var g := at + ([Vector2(-10, -6), Vector2(9, -1), Vector2(-1, 9)][k] as Vector2) * sc - Vector2(0.0, hop)
				var way := -1.0 if k == 1 else 1.0
				m.draw_rect(Rect2(g - Vector2(5.5, 3.5) * sc, Vector2(11.0, 7.0) * sc), INK)
				m.draw_rect(Rect2(g - Vector2(4.5, 2.5) * sc, Vector2(9.0, 5.0) * sc), hide)
				m.draw_rect(Rect2(g + Vector2(way * 6.0 - 2.5, -5.5) * sc, Vector2(5.0, 5.0) * sc), hide)
				m.draw_line(g + Vector2(way * 6.0, -5.5) * sc, g + Vector2(way * 3.5, -10.0) * sc, INK, 1.6)
		"adobe": # a flat roof with a stair and washing on the line
			var r := Rect2(at - Vector2(20.0, 17.0) * sc, Vector2(38.0, 34.0) * sc)
			var wall: Color = (pal["wall"] as Color).lerp(Color("#d98f62"), 0.35 if int(item["fronds"]) == 6 else 0.0)
			m.draw_rect(Rect2(r.position + Vector2(5.0, 6.0), r.size), shade)
			m.draw_rect(r, wall.darkened(0.3))
			m.draw_rect(r.grow(-3.0 * sc), wall)
			m.draw_rect(Rect2(r.position + Vector2(6.0, 6.0) * sc, Vector2(11.0, 9.0) * sc), wall.darkened(0.42))
			for k in 3:
				m.draw_rect(Rect2(r.position + Vector2(8.0 + 8.0 * float(k), 22.0 + sin(m.wave_time * 1.6 + float(k))) * sc, Vector2(5.5, 7.0) * sc), [Color("#fff3d6"), Color("#ff6b4a"), Color("#36c2b4")][k])
		"pirogue": # a long fishing boat, painted all over
			var turn := Transform2D(float(item["rot"]) * 0.12 + 0.3, at)
			var hull := PackedVector2Array([Vector2(0, -33) * sc, Vector2(6.5, -17) * sc, Vector2(7.5, 10) * sc, Vector2(0, 31) * sc, Vector2(-7.5, 10) * sc, Vector2(-6.5, -17) * sc])
			m.draw_colored_polygon(Transform2D(turn.get_rotation(), at + Vector2(5.0, 6.0)) * hull, shade)
			m.draw_colored_polygon(turn * hull, Color("#fff3d6"))
			for k in 4:
				_box(turn, Rect2(-7.0 * sc, (-15.0 + 9.0 * float(k)) * sc, 14.0 * sc, 4.6 * sc), [Color("#2f9e6e"), Color("#ffc94d"), Color("#d8343f"), Color("#2f6fc4")][(k + int(item["fronds"])) % 4])
			m.draw_colored_polygon(turn * PackedVector2Array([Vector2(0, -20) * sc, Vector2(4, -10) * sc, Vector2(4.4, 9) * sc, Vector2(0, 19) * sc, Vector2(-4.4, 9) * sc, Vector2(-4, -10) * sc]), Color("#6b4630"))
		"chalkrock":
			var pts: Array[Vector2] = []
			for k in 7:
				pts.append(Vector2.from_angle(TAU * float(k) / 7.0 + float(item["rot"])) * (10.0 + 3.0 * sin(float(k) * 2.3 + float(item["rot"]) * 5.0)))
			m.draw_colored_polygon(_shape(at + Vector2(4.0, 5.0), sc, pts), shade)
			m.draw_colored_polygon(_shape(at, sc, pts), pal["rock_dark"])
			m.draw_colored_polygon(_shape(at - Vector2(2.0, 2.0) * sc, sc * 0.74, pts), pal["rock"])
		"mushroom": # the wind has eaten the foot away
			m.draw_circle(at + Vector2(13.0, 17.0) * sc, 15.0 * sc, shade)
			m.draw_circle(at + Vector2(3.0, 9.0) * sc, 8.0 * sc, (pal["rock_dark"] as Color).darkened(0.18))
			m.draw_circle(at, 17.5 * sc, pal["rock_dark"])
			m.draw_circle(at - Vector2(1.5, 1.5) * sc, 15.5 * sc, pal["rock"])
			m.draw_arc(at - Vector2(1.0, 1.0) * sc, 10.0 * sc, 0.2, 2.2, 10, pal["rock_dark"], 1.6)
			m.draw_arc(at - Vector2(3.0, 2.0) * sc, 5.5 * sc, 3.2, 5.2, 8, pal["rock_dark"], 1.4)
		"saltheap": # white hills with a name-board each
			for b: Vector3 in [Vector3(-10, 5, 9), Vector3(9, 7, 8), Vector3(0, -3, 13)]:
				m.draw_circle(at + Vector2(b.x + 4.0, b.y + 5.0) * sc, b.z * sc, shade)
			for b: Vector3 in [Vector3(-10, 5, 9), Vector3(9, 7, 8), Vector3(0, -3, 13)]:
				m.draw_circle(at + Vector2(b.x, b.y) * sc, b.z * sc, Color("#d9cfd6"))
				m.draw_circle(at + Vector2(b.x - 1.5, b.y - 1.5) * sc, b.z * 0.74 * sc, Color("#ffffff"))
			m.draw_rect(Rect2(at + Vector2(-6.0, 11.0) * sc, Vector2(12.0, 6.0) * sc), Color("#8a5a3c"))
		"cotton": # a giant cotton tree, older than the town
			m.draw_circle(at + Vector2(14.0, 17.0) * sc, 27.0 * sc, shade)
			m.draw_circle(at, 28.0 * sc, dark)
			for k in 8:
				m.draw_circle(at + Vector2.from_angle(TAU * float(k) / 8.0 + float(item["rot"])) * 18.0 * sc, 9.5 * sc, leaf.lerp(dark, 0.45 if k % 2 else 0.2))
			m.draw_circle(at - Vector2(3.0, 4.0) * sc, 12.0 * sc, leaf)
			m.draw_circle(at - Vector2(6.0, 7.0) * sc, 5.5 * sc, leaf.lightened(0.18))
		"banana": # big torn leaves, and a bunch
			m.draw_circle(at + Vector2(5.0, 7.0) * sc, 15.0 * sc, shade)
			for k in 7:
				var way := Vector2.from_angle(TAU * float(k) / 7.0 + float(item["rot"]) + sin(m.wave_time * 0.9 + float(k)) * 0.03)
				var side := way.orthogonal()
				m.draw_colored_polygon(PackedVector2Array([at, at + (way * 11.0 + side * 5.5) * sc, at + way * 24.0 * sc, at + (way * 11.0 - side * 5.5) * sc]), leaf if k % 2 else leaf.lerp(dark, 0.5))
				m.draw_line(at, at + way * 21.0 * sc, leaf.lightened(0.28), 1.5)
			for p: Vector2 in [Vector2(2, 1), Vector2(-2, 3), Vector2(1, 5)]:
				m.draw_circle(at + p * sc, 2.6 * sc, Color("#ffd84a"))
		"kente": # cloth drying on a line
			for k in 2:
				var r := Rect2(at + Vector2(-23.0 + 24.0 * float(k), -13.0 + sin(m.wave_time * 1.5 + float(k) * 1.4) * 1.5) * sc, Vector2(21.0, 26.0) * sc)
				m.draw_rect(Rect2(r.position + Vector2(4.0, 5.0), r.size), shade)
				m.draw_rect(r, [Color("#e8a21f"), Color("#c8372f")][(k + int(item["fronds"])) % 2])
				for i in 3:
					for j in 2:
						m.draw_rect(Rect2(r.position + Vector2(2.0 + 10.0 * float(j), 2.0 + 8.4 * float(i)) * sc, Vector2(7.0, 5.4) * sc), [Color("#1f7a45"), INK, Color("#ffd84a")][(i + j + k) % 3])
			m.draw_line(at + Vector2(-27.0, -13.5) * sc, at + Vector2(27.0, -13.5) * sc, INK, 1.8)
		"casket": # a workshop that builds you a last ride in any shape you like
			m.draw_rect(Rect2(at + Vector2(-20.0, -10.0) * sc, Vector2(46.0, 28.0) * sc), shade)
			for x: float in [-15.0, 12.0]:
				m.draw_rect(Rect2(at + Vector2(x, -12.0) * sc, Vector2(4.0, 26.0) * sc), Color("#8a5a3c"))
			if int(item["fronds"]) == 6: # a fish
				m.draw_colored_polygon(_shape(at, sc, [Vector2(-24, 0), Vector2(-12, -9), Vector2(8, -8), Vector2(16, -2), Vector2(26, -9), Vector2(26, 10), Vector2(16, 3), Vector2(8, 9), Vector2(-12, 9)] as Array[Vector2]), Color("#e0572f"))
				m.draw_circle(at + Vector2(-15.0, -2.0) * sc, 3.0 * sc, Color("#fff3d6"))
				m.draw_circle(at + Vector2(-15.0, -2.0) * sc, 1.4 * sc, INK)
				for k in 3:
					m.draw_arc(at + Vector2(-5.0 + 6.0 * float(k), 0.0) * sc, 5.0 * sc, -1.1, 1.1, 6, Color("#ffd84a"), 1.8)
			else: # a racing car, of course
				m.draw_rect(Rect2(at + Vector2(-24.0, -8.0) * sc, Vector2(48.0, 17.0) * sc), Color("#2f6fc4"))
				m.draw_rect(Rect2(at + Vector2(-9.0, -5.5) * sc, Vector2(18.0, 12.0) * sc), INK)
				m.draw_rect(Rect2(at + Vector2(-24.0, -1.0) * sc, Vector2(48.0, 3.0) * sc), Color("#fff3d6"))
				for p: Vector2 in [Vector2(-17, -11), Vector2(10, -11), Vector2(-17, 8), Vector2(10, 8)]:
					m.draw_rect(Rect2(at + p * sc, Vector2(8.0, 4.0) * sc), INK)
		"danfo": # a yellow bus with two black stripes, waiting until it is full
			var turn := Transform2D(float(item["rot"]) * 0.05 - 0.12, at)
			_box(turn, Rect2(-11.0 * sc + 4.0, -22.0 * sc + 5.0, 23.0 * sc, 46.0 * sc), shade)
			_box(turn, Rect2(-12.5 * sc, -23.0 * sc, 25.0 * sc, 47.0 * sc), INK)
			_box(turn, Rect2(-10.5 * sc, -21.0 * sc, 21.0 * sc, 43.0 * sc), Color("#f7c21f"))
			for x: float in [-10.5, 7.5]:
				_box(turn, Rect2(x * sc, -21.0 * sc, 3.0 * sc, 43.0 * sc), INK)
			_box(turn, Rect2(-7.0 * sc, -17.0 * sc, 14.0 * sc, 6.0 * sc), Color("#8fd0e0"))
			for k in 3: # what does not fit inside goes on the roof
				_box(turn, Rect2((-6.0 + 2.0 * float(k % 2)) * sc, (-6.0 + 8.4 * float(k)) * sc, 10.0 * sc, 6.4 * sc), [Color("#c96a3c"), Color("#4a8fc0"), Color("#7fae4a")][(k + int(item["fronds"])) % 3])
		"stall": # a parasol with everything under it
			m.draw_circle(at + Vector2(5.0, 7.0) * sc, 19.0 * sc, shade)
			var tint: Color = [Color("#e0483a"), Color("#2f9e6e"), Color("#2f6fc4")][int(float(item["rot"]) * 10.0) % 3 if float(item["rot"]) > 0.0 else 0]
			for k in 8:
				var a := TAU * float(k) / 8.0
				m.draw_colored_polygon(PackedVector2Array([at, at + Vector2.from_angle(a) * 19.0 * sc, at + Vector2.from_angle(a + TAU / 8.0) * 19.0 * sc]), tint if k % 2 else Color("#fff3d6"))
			m.draw_circle(at, 2.6 * sc, INK)
			for k in 4:
				m.draw_circle(at + Vector2(-12.0 + 8.0 * float(k), 22.0) * sc, 3.4 * sc, [Color("#ff8a2c"), Color("#d8343f"), Color("#ffd84a"), Color("#6aa84a")][k])
		"elephant":
			m.herd.draw_one(at, 0.62 * sc, m.wave_time * 0.45 + float(item["rot"]))
		"cactus": # a candelabra tree
			m.draw_circle(at + Vector2(6.0, 8.0) * sc, 14.0 * sc, shade)
			for k in 9:
				var tip := at + Vector2.from_angle(TAU * float(k) / 9.0 + float(item["rot"])) * (10.0 + 4.0 * float(k % 2)) * sc
				m.draw_line(at, tip, dark, 5.0 * sc)
				m.draw_circle(tip, 4.0 * sc, dark)
				m.draw_circle(tip - Vector2(1.0, 1.0) * sc, 2.5 * sc, leaf.lightened(0.1))
			m.draw_circle(at, 5.0 * sc, leaf)
		"whalebone": # ribs of a whale, and its long jaw
			var turn := Transform2D(float(item["rot"]) * 0.2, at)
			m.draw_line(turn * (Vector2(0.0, -27.0) * sc), turn * (Vector2(0.0, 24.0) * sc), Color("#b9ad98"), 5.0 * sc)
			for k in 6:
				var y := (-20.0 + 8.0 * float(k)) * sc
				var w := (19.0 - absf(float(k) - 2.0) * 2.6) * sc
				for side: float in [-1.0, 1.0]:
					var rib := PackedVector2Array([turn * Vector2(0.0, y), turn * Vector2(side * w * 0.7, y - 1.0), turn * Vector2(side * w, y + 7.0 * sc)])
					m.draw_polyline(PackedVector2Array([rib[0] + Vector2(3, 4), rib[1] + Vector2(3, 4), rib[2] + Vector2(3, 4)]), shade, 3.0)
					m.draw_polyline(rib, Color("#fffaf0"), 3.4 * sc)
			m.draw_circle(turn * (Vector2(0.0, -29.0) * sc), 6.5 * sc, Color("#fffaf0"))
			m.draw_circle(turn * (Vector2(0.0, -29.0) * sc), 2.4 * sc, Color("#b9ad98"))
		"seal": # a heap of them, none in a hurry
			for k in 3:
				var turn := Transform2D(float(item["rot"]) + float(k) * 1.9, at + Vector2(-11.0 + 11.0 * float(k), 8.0 * float(k % 2)) * sc)
				var fur: Color = [Color("#5a4a44"), Color("#6f5a4e"), Color("#48403e")][k]
				m.draw_colored_polygon(turn * PackedVector2Array([Vector2(-15, 0) * sc, Vector2(-7, -6) * sc, Vector2(5, -6) * sc, Vector2(13, 0) * sc, Vector2(5, 6) * sc, Vector2(-7, 6) * sc]), INK)
				m.draw_colored_polygon(turn * PackedVector2Array([Vector2(-12, 0) * sc, Vector2(-6, -4.4) * sc, Vector2(4, -4.4) * sc, Vector2(11, 0) * sc, Vector2(4, 4.4) * sc, Vector2(-6, 4.4) * sc]), fur)
				for side: float in [-1.0, 1.0]:
					m.draw_line(turn * (Vector2(-12.0, 0.0) * sc), turn * (Vector2(-18.0, side * 4.0) * sc), INK, 2.4)
				var nod := maxf(0.0, sin(m.wave_time * 0.8 + float(k) * 2.0 + float(item["rot"]))) * 2.0
				m.draw_circle(turn * (Vector2(12.0 + nod, 0.0) * sc), 4.6 * sc, fur.lightened(0.12))
				m.draw_circle(turn * (Vector2(15.5 + nod, 0.0) * sc), 1.4 * sc, INK)
		"daisies": # a carpet of them, all looking at the sun
			var tint: Color = [Color("#ff9a3c"), Color("#fffaf0"), Color("#d77ad0"), Color("#ffd23f")][int(fposmod(float(item["rot"]) * 7.0, 4.0))]
			for k in 19:
				var a := float(k) * 2.4
				var p := at + Vector2(cos(a), sin(a) * 0.9) * 5.6 * sqrt(float(k)) * sc
				m.draw_circle(p, 3.5 * sc, tint)
				m.draw_circle(p, 1.3 * sc, Color("#7a4a1f") if k % 3 else Color("#ffd23f"))
		"cottage": # white walls, black thatch, a chimney at each end
			var r := Rect2(at - Vector2(23.0, 13.0) * sc, Vector2(46.0, 26.0) * sc)
			m.draw_rect(Rect2(r.position + Vector2(5.0, 7.0), r.size), shade)
			m.draw_rect(r, Color("#fffaf0"))
			m.draw_rect(Rect2(r.position + Vector2(4.0, 2.0) * sc, Vector2(38.0, 11.0) * sc), Color("#5a5048"))
			m.draw_rect(Rect2(r.position + Vector2(4.0, 13.0) * sc, Vector2(38.0, 9.0) * sc), Color("#463e38"))
			for x: float in [0.0, 40.0]:
				m.draw_rect(Rect2(r.position + Vector2(x, 9.0) * sc, Vector2(6.0, 8.0) * sc), Color("#e6dccb"))
			m.draw_rect(Rect2(r.position + Vector2(20.0, 22.0) * sc, Vector2(7.0, 4.0) * sc), Color("#2f7fc4"))
		"stilthouse":
			_on_legs(at, sc, int(item["fronds"]) + int(float(item["rot"]) * 3.0), pal)
		"reeds":
			for k in 7:
				var p := at + Vector2(-9.0 + 3.0 * float(k), 5.0 * float(k % 3)) * sc
				m.draw_line(p, p + Vector2(sin(m.wave_time * 1.1 + float(k)) * 2.0 + 1.0, -15.0) * sc, leaf if k % 2 else dark, 2.2)
			for p: Vector2 in [Vector2(-7, 12), Vector2(6, 14)]:
				m.draw_circle(at + p * sc, 4.6 * sc, leaf)
			m.draw_circle(at + Vector2(6.0, 14.0) * sc, 1.8 * sc, Color("#f6b6d0"))
		"gorilla": # the silverback, his wife and somebody small, having lunch
			for one: Vector3 in [Vector3(0, 0, 1.0), Vector3(-19, 11, 0.76), Vector3(13, 17, 0.46)]:
				var c := at + Vector2(one.x, one.y) * sc
				var s := one.z * sc
				var munch := sin(m.wave_time * 3.0 + one.x) * 1.3
				m.draw_circle(c + Vector2(4.0, 6.0) * s, 13.0 * s, shade)
				for side: float in [-1.0, 1.0]:
					m.draw_line(c + Vector2(side * 9.0, -3.0) * s, c + Vector2(side * 13.0, 10.0 + munch * side) * s, Color("#1f2026"), 7.0 * s)
				m.draw_circle(c, 13.0 * s, Color("#1f2026"))
				m.draw_circle(c + Vector2(0.0, -2.0) * s, 8.0 * s, Color("#a3a8ae") if one.z == 1.0 else Color("#34363e"))
				m.draw_circle(c + Vector2(0.0, 9.0) * s, 7.6 * s, Color("#1f2026"))
				m.draw_circle(c + Vector2(0.0, 11.5) * s, 4.8 * s, Color("#4a4650"))
				for side: float in [-1.0, 1.0]:
					m.draw_circle(c + Vector2(side * 2.0, 10.5) * s, 1.1 * s, Color("#fff3d6"))
			m.draw_line(at + Vector2(11.0, 11.0) * sc, at + Vector2(20.0, 4.0) * sc, leaf.lightened(0.2), 3.0)
		"ghosthouse": # sand up to the windows
			var r := Rect2(at - Vector2(23.0, 18.0) * sc, Vector2(46.0, 35.0) * sc)
			var wall: Color = [Color("#8fb8b0"), Color("#d8a28a"), Color("#c9c088")][int(fposmod(float(item["rot"]) * 5.0, 3.0))]
			m.draw_rect(Rect2(r.position + Vector2(6.0, 8.0), r.size), shade)
			m.draw_rect(r, wall.darkened(0.35))
			m.draw_rect(Rect2(r.position + Vector2(2.0, 2.0) * sc, Vector2(42.0, 15.0) * sc), Color("#9a5a44"))
			m.draw_rect(Rect2(r.position + Vector2(2.0, 17.0) * sc, Vector2(42.0, 12.0) * sc), Color("#824a3a"))
			m.draw_rect(Rect2(r.position + Vector2(25.0, 5.0) * sc, Vector2(12.0, 10.0) * sc), INK) # a hole in the roof
			m.draw_rect(Rect2(r.position + Vector2(2.0, 29.0) * sc, Vector2(42.0, 5.0) * sc), wall)
			var heap := PackedVector2Array()
			for p: Vector2 in [Vector2(-27, 20), Vector2(-25, -4), Vector2(-14, 2), Vector2(-4, 11), Vector2(8, 13), Vector2(20, 19), Vector2(26, 23)]:
				heap.append(at + p * sc)
			m.draw_colored_polygon(heap, pal["sand"])
		"deadtree": # nine hundred years dead, and still standing
			var wood := Color("#2f2624")
			for go: Vector2 in [Vector2(5, 6), Vector2.ZERO]:
				var col := shade if go != Vector2.ZERO else wood
				var foot := at + Vector2(0.0, 12.0) * sc + go
				var lean := Vector2(6.0 * sin(float(item["rot"]) * 3.0), -17.0) * sc
				m.draw_line(foot, foot + lean, col, 5.5 * sc)
				for p: Vector2 in [Vector2(-14, -10), Vector2(12, -12), Vector2(-3, -17), Vector2(16, -2)]:
					var to := foot + lean + p * sc
					m.draw_line(foot + lean, to, col, 3.2 * sc)
					m.draw_line(to.lerp(foot + lean, 0.4), to.lerp(foot + lean, 0.4) + Vector2(p.y, -absf(p.x)) * 0.5 * sc, col, 2.0 * sc)
		"baobab": # a fat trunk, roots for a crown
			m.draw_circle(at + Vector2(11.0, 13.0) * sc, 15.0 * sc, shade)
			for k in 7:
				var a := TAU * float(k) / 7.0 + float(item["rot"])
				var tip := at + Vector2.from_angle(a) * 25.0 * sc
				m.draw_line(at, tip, Color("#8d7564"), 5.0 * sc)
				m.draw_circle(tip, 6.5 * sc, dark)
				m.draw_circle(tip - Vector2(1.5, 1.5) * sc, 4.4 * sc, leaf)
			m.draw_circle(at, 11.0 * sc, Color("#7a6353"))
			m.draw_circle(at - Vector2(2.0, 2.0) * sc, 7.5 * sc, Color("#a08978"))
		"weed":
			for k in 3:
				var line := PackedVector2Array()
				for j in 5:
					line.append(at + Vector2(-8.0 + 8.0 * float(k) + sin(m.wave_time * 1.4 + float(j) * 0.8 + float(k)) * float(j) * 1.3, 12.0 - float(j) * 8.0) * sc)
				m.draw_polyline(line, dark if k % 2 else leaf, 4.0 * sc)
		"vent":
			var glow := 0.5 + 0.5 * sin(m.wave_time * 2.2 + float(item["rot"]) * 3.0)
			m.draw_circle(at, 15.0 * sc, pal["rock_dark"])
			m.draw_circle(at, (8.0 + 3.0 * glow) * sc, pal["ocean_mid"])
			m.draw_circle(at, (4.0 + 2.0 * glow) * sc, pal["foam"])
		"fern":
			m.draw_circle(at + Vector2(5.0, 6.0) * sc, 13.0 * sc, shade)
			for k in 8:
				var a := TAU * float(k) / 8.0 + float(item["rot"])
				var tip := at + Vector2.from_angle(a) * 19.0 * sc
				m.draw_line(at, tip, dark if k % 2 else leaf, 5.0 * sc)
				m.draw_circle(tip, 3.0 * sc, leaf.lightened(0.15))
		"longneck": # it only eats leaves
			var turn := Transform2D(sin(m.wave_time * 0.5 + float(item["rot"])) * 0.18 + 0.5, at)
			var hide := Color("#7d8fa3") if int(item["fronds"]) == 6 else Color("#b08a5a")
			m.draw_circle(at + Vector2(7.0, 9.0) * sc, 19.0 * sc, shade)
			m.draw_colored_polygon(turn * PackedVector2Array([Vector2(-9, 12) * sc, Vector2(9, 12) * sc, Vector2(0, 52) * sc]), hide)
			m.draw_circle(at, 18.0 * sc, INK)
			m.draw_circle(at, 16.0 * sc, hide)
			m.draw_line(turn * (Vector2(0, -10) * sc), turn * (Vector2(6, -46) * sc), INK, 12.0 * sc)
			m.draw_line(turn * (Vector2(0, -8) * sc), turn * (Vector2(6, -45) * sc), hide, 8.0 * sc)
			m.draw_circle(turn * (Vector2(6, -49) * sc), 7.5 * sc, INK)
			m.draw_circle(turn * (Vector2(6, -49) * sc), 5.6 * sc, hide.lightened(0.12))
			for k in 4:
				m.draw_circle(turn * (Vector2(-5.0 + 4.0 * float(k % 3), -7.0 + 5.0 * float(k)) * sc), 2.6 * sc, hide.darkened(0.2))
		"egg": # a nest
			m.draw_circle(at, 12.0 * sc, Color("#7a5a36"))
			m.draw_circle(at, 8.5 * sc, Color("#5a4026"))
			for p: Vector2 in [Vector2(-3, -2), Vector2(4, -1), Vector2(0, 4)]:
				m.draw_circle(at + p * sc, 3.6 * sc, Color("#fff3d6"))
		"tower": # a round stone tower, broad at the foot
			m.draw_circle(at + Vector2(8.0, 9.0) * sc, 20.0 * sc, shade)
			for k in 4:
				m.draw_circle(at, (20.0 - 4.4 * float(k)) * sc, pal["rock_dark"])
				m.draw_circle(at, (18.4 - 4.4 * float(k)) * sc, pal["rock"].lightened(0.06 * float(k)))
			for k in 14:
				m.draw_circle(at + Vector2.from_angle(TAU * float(k) / 14.0) * 16.2 * sc, 1.4 * sc, pal["rock_dark"])
		"dome":
			m.draw_circle(at + Vector2(6.0, 8.0) * sc, 20.0 * sc, shade)
			m.draw_circle(at, 20.0 * sc, Color("#ffffff"))
			m.draw_circle(at, 17.5 * sc, Color("#8fdcea"))
			for p: Vector2 in [Vector2(-6, 3), Vector2(5, 5), Vector2(1, -6)]:
				m.draw_circle(at + p * sc, 6.0 * sc, leaf)
			m.draw_arc(at, 12.0 * sc, PI * 1.05, PI * 1.5, 8, Color(1, 1, 1, 0.85), 3.0 * sc)
		"mast": # a windmill
			m.draw_line(at + Vector2(9.0, 11.0) * sc, at + Vector2(3.0, 4.0) * sc, shade, 4.0)
			for k in 3:
				m.draw_line(at, at + Vector2.from_angle(m.wave_time * 1.8 + TAU * float(k) / 3.0) * 21.0 * sc, Color("#ffffff"), 4.0 * sc)
			m.draw_circle(at, 4.0 * sc, Color("#ff6b4a"))
		"crystal":
			var tint: Color = [Color("#7fe0d8"), Color("#ff9ad0"), Color("#ffd98a")][int(item["fronds"]) % 3]
			m.draw_circle(at + Vector2(5.0, 7.0) * sc, 13.0 * sc, shade)
			for p: Vector3 in [Vector3(-9, 3, 0.7), Vector3(9, 4, 0.6), Vector3(0, 0, 1.0)]:
				var foot := at + Vector2(p.x, p.y) * sc
				var tall := 27.0 * p.z * sc
				m.draw_colored_polygon(PackedVector2Array([foot + Vector2(-6.0 * p.z * sc, 0.0), foot + Vector2(0.0, -tall), foot + Vector2(0.0, 6.0 * sc)]), tint)
				m.draw_colored_polygon(PackedVector2Array([foot + Vector2(6.0 * p.z * sc, 0.0), foot + Vector2(0.0, -tall), foot + Vector2(0.0, 6.0 * sc)]), tint.darkened(0.25))
		"orb":
			var up := sin(m.wave_time * 1.3 + float(item["rot"])) * 4.0
			m.draw_circle(at + Vector2(4.0, 14.0) * sc, 8.0 * sc, shade)
			m.draw_circle(at + Vector2(0.0, up), 14.0 * sc, Color(1.0, 0.75, 0.9, 0.25))
			m.draw_circle(at + Vector2(0.0, up), 8.0 * sc, Color("#ffe0f4"))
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
		"planter":
			m.draw_circle(at + Vector2(3.0, 4.0) * sc, 11.0 * sc, shade)
			m.draw_circle(at, 11.0 * sc, pal["sand_wet"].lightened(0.15))
			m.draw_circle(at, 8.5 * sc, dark)
			for p: Vector2 in [Vector2(-3, -2), Vector2(3, 1), Vector2(-1, 4)]:
				m.draw_circle(at + p * sc, 3.4 * sc, leaf)
		"kiosk": # a small stall with a striped roof and a warm light
			m.draw_circle(at + Vector2(0.0, 6.0) * sc, 24.0 * sc, Color(1.0, 0.82, 0.5, 0.09))
			var r := Rect2(at - Vector2(15.0, 11.0) * sc, Vector2(30.0, 20.0) * sc)
			m.draw_rect(Rect2(r.position + Vector2(3.0, 5.0), r.size), shade)
			for k in 5:
				m.draw_rect(Rect2(r.position + Vector2(6.0 * float(k), 0.0) * sc, Vector2(6.0, 20.0) * sc), Color("#e8553f") if k % 2 == 0 else Color("#fff3d6"))
			m.draw_rect(Rect2(r.position + Vector2(2.0, 20.0) * sc, Vector2(26.0, 5.0) * sc), Color("#ffd27a"))
		"bench":
			_box(Transform2D(0.0, at), Rect2(-5.0 * sc + 2.0, -13.0 * sc + 3.0, 10.0 * sc, 26.0 * sc), shade)
			for k in 3:
				_box(Transform2D(0.0, at), Rect2((-5.0 + 3.6 * float(k)) * sc, -13.0 * sc, 2.6 * sc, 26.0 * sc), Color("#a8744a"))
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
