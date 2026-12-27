extends RefCounted

# Jr's story: a drawn scene after every third road, with a few lines to tap through.
# Each one plays once, the first time you go on from that road.
# One product stands in each picture as part of the story: in the drinks machine, on the breakfast table, on the big screen, in the beach kiosk.
# It comes from the ad pack (kind "product"). "ad" is the name to show when the pack has none. No button, no link, no waiting.

const INK := Color("#1a2340")
const CREAM := Color("#fff3d6")
const CORAL := Color("#ff6b4a")
const SUN := Color("#ffc94d")
const TEAL := Color("#1fb5a8")
const MIST := Color("#9fb0d0")
const PACE := 30.0 # letters a second
const TOP := 330.0 # the picture, above and below the middle of the screen
const LOW := 120.0

const SCENES := {
	2: {"id": "lab", "ad": "MAZE-O", "pages": [
		["THE GAME WAS THE EXPERIMENT.", "THE HIGH SCORE WAS HIS PULSE."],
		["DOC: YOU ARE THE CHOSEN DRIVER.", "JR: I CHOOSE THE EXIT."],
		["THAT WAS A WALL.", "IT IS AN EXIT NOW."]]},
	5: {"id": "home", "ad": "OUCHMA RUSKS", "pages": [
		["JR WENT HOME TO MISS DEMEANOR.", "MISS DEMEANOR WAS NOT HOME."],
		["THE NOTE SAID: WE HAVE HER.", "ALSO, WE ATE YOUR RUSKS."],
		["THEY TOOK HIS BELOVED.", "THEY LEFT THE DISHES. MONSTERS."]]},
	8: {"id": "city", "ad": "M-PESKY", "pages": [
		["IN THE WICKED CITY, NO ONE", "IS INNOCENT. NOT EVEN BOB."],
		["BOB: REASON FOR DESTRUCTION?", "JR: YES."],
		["DESTRUCTION: JUSTIFIED.", "PLEASE KEEP YOUR RECEIPT."]]},
	11: {"id": "tower", "ad": "CHIPSEA", "pages": [
		["JR BEAT 12 BOSSES TO SAVE HER.", "SHE HAD ESCAPED ON TUESDAY."],
		["MISS D: VIA THE COAST? REALLY?", "JR: IT WAS SCENIC."],
		["MISS D: GET IN. I AM DRIVING.", "TO BE CONTINUED. FASTER."]]},
	20: {"id": "cafe", "ad": "BOGUS", "pages": [
		["JR: WHERE DID THE HORIZON GO?", "MISS D: EDISUN BOUGHT IT."],
		["IT COSTS 9.99 A MONTH NOW.", "THE FIRST SUNSET IS FREE."],
		["JR: NOBODY OWNS A SUNSET.", "MISS D: DRIVE. I WILL SUE."]]},
	23: {"id": "goats", "ad": "INSULTEA", "pages": [
		["THE GOATS SAW EVERYTHING.", "THEY WERE UP THE TREE."],
		["JR: WHICH WAY DID HE GO?", "GOAT: I WANT A LAWYER."],
		["MISS D: I AM A LAWYER.", "GOAT: SOUTH. VERY RUDE MAN."]]},
	25: {"id": "island", "ad": "KEY RAIN", "pages": [
		["JR PUT THE HORIZON BACK.", "IT FITTED THE FIRST TIME."],
		["THE ISLAND OVER THERE IS GOREE.", "THEY STOPPED, AND REMEMBERED."],
		["MISS D: THE COAST GOES ON.", "JR: THEN SO DO WE."]]},
	31: {"id": "toll", "ad": "FAN MELT", "pages": [
		["THE ROAD HOME HAS A TOLL NOW.", "EDISUN COLLECTS IT. HIMSELF."],
		["JR: I ONLY HAVE A SANDWICH.", "EDISUN: IS IT ELECTRIC?"],
		["MISS D: ROADS BELONG TO ALL.", "THE QUEUE: AMEN! AND HOOT!"]]},
	34: {"id": "moon", "ad": "BLUES", "pages": [
		["JR: DID WE DRIVE TO THE MOON?", "MISS D: IT IS ANGOLA."],
		["THE UFO MADE THE SAME MISTAKE.", "IT HAS BEEN HERE SINCE MAY."],
		["JR SHOWED THEM THE WAY HOME.", "KIND, FREE OF CHARGE. NO TOLL."]]},
	36: {"id": "dinner", "ad": "MRS BAWL", "pages": [
		["JR CAME HOME AT LAST.", "DINNER HAS BEEN COLD FOR AGES."],
		["MOM: DID YOU SEE AFRICA?", "JR: ALL ROUND. IT IS THE BEST."],
		["EDISUN STOOD OUTSIDE, HUNGRY.", "MOM SET A PLATE FOR HIM TOO."]]},
}

const INKS := {"H": Color("#241a1f"), "S": Color("#8d5a3b"), "E": Color("#1a2340"), "W": Color("#fff3d6"), "R": Color("#d8343f"), "Y": Color("#ffc94d"),
	"B": Color("#34508a"), "K": Color("#1a2340"), "P": Color("#a03c8e"), "T": Color("#1fb5a8"), "G": Color("#9fb0d0"), "L": Color("#e0a47c"), "N": Color("#6b7aa0"),
	"C": Color("#dfe6ee"), "D": Color("#aab6c6"), "A": Color("#7fd3ea"), "O": Color("#ff6b4a"), "V": Color("#4b9b5a")}

const JR: Array[String] = ["..HHHHHH..", ".HHHHHHHH.", ".HHHHHHHH.", ".HSSSSSSH.", "..SESSES..", "..SSSSSS..", "..SSWWSS..", "...SSSS...", ".RRRWWRRR.", "RRRRWWRRRR",
	"RRRRYYRRRR", "SRRRWWRRRS", "SRRRWWRRRS", "..BBBBBB..", "..BBBBBB..", "..BB..BB..", "..BB..BB..", ".KKK..KKK."]
const MISS_D: Array[String] = ["..HHHHHH..", ".HHHHHHHH.", "HHHHHHHHHH", "HHSSSSSSHH", "HHKKKKKKHH", "HHSKSSKSHH", ".HSSOOSSH.", "...SSSS...", ".PPPYYPPP.", "PPPPPPPPPP",
	"PPPPPPPPPP", "SPPPYYPPPS", "SPPPPPPPPS", "..KKKKKK..", "..KKKKKK..", "..KK..KK..", "..KK..KK..", ".YYY..YYY."]
const DOCTOR: Array[String] = ["..........", "..LLLLLL..", "GLLLLLLLLG", "GLLLLLLLLG", "GKKKLLKKKG", ".LKALLAKL.", "..LLLLLL..", "...LKKL...", ".WWWTTWWW.", "WWWWTTWWWW",
	"WWWWTTWWWW", "WWWWWWWWWW", "LWWWWWWWWL", ".WWWWWWWW.", ".WWWWWWWW.", "..NN..NN..", "..NN..NN..", ".KKK..KKK."]
const BOB: Array[String] = ["..........", ".VVVVVVVV.", "VVVVVVVVVV", "..LLLLLL..", "..LELLEL..", "..LLLLLL..", "..LGGGGL..", "...LLLL...", ".WWWKKWWW.", "WWWWKKWWWW", "WWWWKKWWWW", "LWWWWWWWWL"]
const COUPE: Array[String] = ["........RRRRRRRR..........", "......RRAAARAAARR.........", ".....RAAAAARAAAAAR........", ".RRRRRRRRRRRRRRRRRRRRRRR..", "ORRRRRRRRRRRRRRRRRRRRRRRRY",
	"ORRWWWWWWWWWWWWWWWWWWWRRRR", ".RRKKKKRRRRRRRRRRRKKKKRRR.", "...KGGK...........KGGK....", "...KKKK...........KKKK...."]
const WEDGE: Array[String] = ["...........CC.............", "........CCAAAACC..........", ".....CCAAAAAAAAACC........", "..CCCCAAAAAAAAAAAAACCC....", "CCCCCCCCCCCCCCCCCCCCCCCCCC",
	"ODDDDDDDDDDDDDDDDDDDDDDDDY", ".DDKKKKDDDDDDDDDDDKKKKDDD.", "...KGGK...........KGGK....", "...KKKK...........KKKK...."]
const VAN: Array[String] = [".KKKKKKKKKKKKKKKKKK.......", ".KNNNNNNNNNNNNNKAAAK......", ".KNNNNNNNNNNNNNKAAAAK.....", ".KNNNNNNNNNNNNNKKKKKKKK...", ".KNNNNNNNNNNNNNNNNNNNNNK..",
	"OKNNNNNNNNNNNNNNNNNNNNNNY.", ".KKKKKKNNNNNNNNNNNKKKKKK..", "...KGGK...........KGGK....", "...KKKK...........KKKK...."]

var m # the game
var road := -1 # the scene after this road is playing
var page := 0
var product := {} # from the ad pack
var t := 0.0 # since this page began
var age := 0.0 # since the scene began

func _init(game) -> void:
	m = game

# Is there a scene to show before going on from this road?
func due(level: int) -> bool:
	return SCENES.has(level) and not m.save.saw_scene(level)

func start(level: int) -> void:
	road = level
	page = 0
	t = 0.0
	age = 0.0
	product = m.signs.product(str(SCENES[level]["id"])) if SCENES.has(level) else {}
	if not product.is_empty():
		m.signs.saw(product["id"])
	m.save.see_scene(level)
	m.sfx.set_music(m.SoundFX.MusicMode.SCENIC)

func step(delta: float) -> void:
	t += delta
	age += delta

func _pages() -> Array:
	return (SCENES[road]["pages"] if SCENES.has(road) else [])

func _letters() -> int:
	var n := 0
	if page < _pages().size():
		for line: String in _pages()[page]:
			n += line.length() + 8
	return n

# One tap finishes the line, the next one turns the page. True when the scene is over.
func tap() -> bool:
	if t * PACE < float(_letters()) - 8.0:
		t = 100.0
		return false
	page += 1
	t = 0.0
	if page >= _pages().size():
		return true
	if (road == 2 and page == 2) or (road == 5 and page == 2):
		m.sfx.play_wreck_blast() if road == 2 else m.sfx.play_horn()
	elif road == 8 and page == 2:
		m.sfx.play_shunt()
	else:
		m.sfx.play_tick()
	return false

# ─── DRAWING ──────────────────────────────────────────────────────────────────

func draw() -> void:
	var full: Rect2 = m._full_rect()
	var cy: float = m._vp().y * 0.5
	if not SCENES.has(road):
		m.draw_rect(full, INK)
		return
	var pic := Rect2(full.position.x, cy - TOP, full.size.x, TOP + LOW)
	match str(SCENES[road]["id"]):
		"lab": _lab(pic)
		"home": _home(pic)
		"city": _city(pic)
		"tower": _tower(pic)
		"cafe": _cafe(pic)
		"goats": _goats(pic)
		"island": _shore(pic)
		"toll": _toll(pic)
		"moon": _cliffs(pic)
		"dinner": _dinner(pic)
	# Everything outside the picture is dark, so nothing spills over
	m.draw_rect(Rect2(full.position, Vector2(full.size.x, pic.position.y - full.position.y)), INK)
	m.draw_rect(Rect2(full.position.x, pic.end.y, full.size.x, full.end.y - pic.end.y), INK)
	m.draw_rect(Rect2(full.position.x, pic.position.y - 4.0, full.size.x, 4.0), CREAM)
	m.draw_rect(Rect2(full.position.x, pic.end.y, full.size.x, 4.0), CREAM)
	if page < _pages().size():
		var typed := int(t * PACE)
		for i in (_pages()[page] as Array).size():
			var line: String = _pages()[page][i]
			if typed > 0:
				m._say(Vector2(20.0, pic.end.y + 62.0 + 40.0 * float(i)), line.left(typed), HORIZONTAL_ALIGNMENT_CENTER, 500.0, 20, CREAM if i == 0 else SUN)
			typed -= line.length() + 8
		if t * PACE >= float(_letters()) - 8.0 and fmod(age, 1.0) < 0.6: # go on
			var tip := Vector2(270.0, pic.end.y + 150.0)
			m.draw_colored_polygon(PackedVector2Array([tip + Vector2(-10.0, -8.0), tip + Vector2(10.0, -8.0), tip + Vector2(0.0, 6.0)]), CREAM)
	m._draw_button("scene_skip", Rect2(390.0, pic.end.y + 176.0, 120.0, 56.0), "SKIP", m.INK_SOFT, CREAM, INK, 18)
	m.tap_buttons["scene_next"] = full # last, so that SKIP comes first

func _sprite(rows: Array[String], at: Vector2, dot: float, flip := false, swap := {}) -> void:
	for r in rows.size():
		var row := rows[r]
		var from := 0
		while from < row.length():
			var c := row[from]
			var to := from + 1
			while to < row.length() and row[to] == c:
				to += 1
			if c != ".":
				var left := row.length() - to if flip else from
				m.draw_rect(Rect2(at.x + float(left) * dot, at.y + float(r) * dot, float(to - from) * dot, dot), swap.get(c, INKS[c]))
			from = to

# Someone standing on `floor`, breathing a little.
func _person(rows: Array[String], x: float, floor_y: float, flip := false, dot := 7.0) -> void:
	var up := 2.0 if fmod(age + x * 0.01, 1.4) < 0.7 else 0.0
	m.draw_rect(Rect2(x, floor_y - 4.0, 10.0 * dot, 8.0), Color(INK, 0.35))
	_sprite(rows, Vector2(x, floor_y - float(rows.size()) * dot - up), dot, flip)

func _car(x: float, floor_y: float, flip := false) -> void:
	var rows: Array[String] = WEDGE if m._is_ev() else COUPE
	m.draw_rect(Rect2(x + 8.0, floor_y - 4.0, 166.0, 9.0), Color(INK, 0.35))
	_sprite(rows, Vector2(x, floor_y - 63.0), 7.0, flip)

func _name() -> String:
	return str(product["name"]) if str(product.get("name", "")) != "" else str(SCENES[road]["ad"])

func _sign(rect: Rect2, bg: Color, fg: Color, size := 15) -> void:
	m._pixel_box(rect, bg, INK, 3.0)
	m._say(Vector2(rect.position.x + 5.0, rect.get_center().y + float(size) * 0.47), _name(), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 10.0, size, fg)

# The product itself, standing on `foot`, or a plain parcel when there is no picture.
func _show(foot: Vector2, high: float, tint := Color.WHITE) -> void:
	var r := Rect2(foot.x - high * 0.375, foot.y - high, high * 0.75, high)
	var pic: Texture2D = m.signs._sharp(product, 90.0) if not product.is_empty() else null
	if pic != null:
		m.draw_texture_rect(pic, r, false, tint)
	else:
		m._pixel_box(Rect2(r.position + r.size * Vector2(0.1, 0.35), r.size * Vector2(0.8, 0.65)), Color("#c99a62"), INK, 2.0)

func _bands(pic: Rect2, cols: Array[Color], upto: float) -> void:
	var h := upto / float(cols.size())
	for i in cols.size():
		m.draw_rect(Rect2(pic.position.x, pic.position.y + h * float(i), pic.size.x, h + 1.0), cols[i])

# 1. The laboratory. On the last page there is a hole in the wall.
func _lab(pic: Rect2) -> void:
	var y := pic.position.y
	var ground := pic.end.y - 70.0
	m.draw_rect(pic, Color("#3f7f86"))
	for i in range(int(pic.position.x / 54.0) - 1, int(pic.end.x / 54.0) + 1): # tiles
		m.draw_rect(Rect2(float(i) * 54.0, y, 2.0, 380.0), Color("#377178"))
	for k in 7:
		m.draw_rect(Rect2(pic.position.x, y + float(k) * 54.0, pic.size.x, 2.0), Color("#377178"))
	m.draw_rect(Rect2(pic.position.x, ground - 26.0, pic.size.x, 96.0), Color("#27525c"))
	m.draw_rect(Rect2(pic.position.x, ground - 26.0, pic.size.x, 5.0), INK)
	if page < 2:
		m._pixel_box(Rect2(170.0, y + 40.0, 200.0, 130.0), INK, MIST) # the game he was playing
		m.draw_rect(Rect2(178.0, y + 48.0, 184.0, 114.0), Color("#f0d59a"))
		m.draw_rect(Rect2(218.0, y + 48.0, 92.0, 114.0), Color("#4a5163"))
		for k in 5:
			m.draw_rect(Rect2(261.0, y + 48.0 + fposmod(float(k) * 24.0 + age * 60.0, 108.0), 5.0, 10.0), CREAM)
		m.draw_rect(Rect2(277.0 + sin(age * 2.0) * 10.0, y + 128.0, 12.0, 20.0), CORAL)
		m.draw_rect(Rect2(318.0, y + 48.0, 44.0, 114.0), Color("#2f9fc4"))
		var beat := PackedVector2Array() # his pulse
		for k in 25:
			var spike := [0.0, 0.0, -16.0, 20.0, -6.0, 0.0, 0.0, 0.0][(k + int(age * 12.0)) % 8] as float
			beat.append(Vector2(390.0 + float(k) * 5.0, y + 100.0 + spike))
		m._pixel_box(Rect2(382.0, y + 64.0, 136.0, 70.0), INK, MIST, 3.0)
		m.draw_polyline(beat, TEAL, 3.0)
		m.draw_line(Vector2(270.0, y + 170.0), Vector2(250.0, ground - 126.0), INK, 5.0) # wires
		m.draw_line(Vector2(410.0, y + 134.0), Vector2(272.0, ground - 120.0), INK, 5.0)
		_person(JR, 220.0, ground + 20.0)
		m._pixel_box(Rect2(212.0, ground - 116.0, 86.0, 14.0), SUN, INK, 2.0) # the helmet
		_person(DOCTOR, 390.0 - (18.0 if page == 1 else 0.0), ground + 24.0, true)
		_person(DOCTOR, 460.0, ground + 30.0, true, 6.0)
	else:
		var hole := PackedVector2Array([Vector2(150.0, ground - 26.0), Vector2(140.0, ground - 110.0), Vector2(176.0, ground - 150.0), Vector2(210.0, ground - 214.0), Vector2(300.0, ground - 226.0),
			Vector2(352.0, ground - 160.0), Vector2(394.0, ground - 120.0), Vector2(386.0, ground - 26.0)])
		m.draw_colored_polygon(hole, Color("#8fdcf0"))
		m.draw_colored_polygon(PackedVector2Array([Vector2(150.0, ground - 26.0), Vector2(146.0, ground - 62.0), Vector2(390.0, ground - 62.0), Vector2(386.0, ground - 26.0)]), Color("#f0d59a"))
		m.draw_circle(Vector2(300.0, ground - 160.0), 22.0, SUN)
		hole.append(hole[0])
		m.draw_polyline(hole, INK, 7.0)
		var gone := clampf(t - 1.2, 0.0, 6.0)
		_car(170.0 + gone * gone * 60.0, ground + 6.0)
		for k in 9: # bricks
			var fall := minf(1.0, t * 1.8)
			m.draw_rect(Rect2(110.0 + float(k) * 38.0 + float(k % 3) * 9.0, ground - 150.0 * (1.0 - fall) + float(k % 4) * 13.0, 20.0, 11.0), Color("#c9634f") if k % 2 else Color("#a84c40"))
		_person(DOCTOR, 420.0, ground + 34.0, true)
	m.draw_rect(Rect2(20.0, ground + 14.0, 126.0, 8.0), Color(INK, 0.35))
	m._pixel_box(Rect2(14.0, ground - 200.0, 124.0, 218.0), CORAL, INK) # the drinks machine, humming
	m.draw_rect(Rect2(25.0, ground - 152.0, 102.0, 122.0), INK)
	m.draw_rect(Rect2(28.0, ground - 149.0, 96.0, 116.0), Color("#c9f0f2") if fmod(age, 3.1) > 0.08 else Color("#8fc6cf"))
	_show(Vector2(76.0, ground - 36.0), 108.0)
	m.draw_colored_polygon(PackedVector2Array([Vector2(98.0, ground - 149.0), Vector2(112.0, ground - 149.0), Vector2(72.0, ground - 33.0), Vector2(58.0, ground - 33.0)]), Color(1, 1, 1, 0.22))
	m.draw_rect(Rect2(40.0, ground - 20.0, 72.0, 22.0), INK)
	_sign(Rect2(20.0, ground - 192.0, 112.0, 32.0), CREAM, Color("#c23b26"))
	if page == 2 and t > 0.5: # the bang shakes one loose
		_show(Vector2(76.0 + minf((t - 0.5) * 60.0, 76.0), ground + 46.0 - absf(sin(minf((t - 0.5) * 5.0, PI * 2.0))) * 16.0), 50.0)

# 2. Home, by the sea, at sunset. The van leaves on the last page.
func _home(pic: Rect2) -> void:
	var y := pic.position.y
	var ground := pic.end.y - 70.0
	_bands(pic, [Color("#5b3f7a"), Color("#a5507c"), Color("#e5716a"), Color("#ffa35c"), Color("#ffd07a")], 250.0)
	m.draw_circle(Vector2(420.0, y + 238.0), 46.0, Color("#ffeeb0"))
	m.draw_rect(Rect2(pic.position.x, y + 250.0, pic.size.x, 80.0), Color("#2b6f93"))
	for k in 12:
		m.draw_rect(Rect2(pic.position.x + fposmod(float(k) * 97.0 + sin(age * 0.7 + float(k)) * 8.0, pic.size.x), y + 258.0 + float(k % 4) * 13.0, 26.0, 3.0), Color("#ffcf8a", 0.7))
	m.draw_rect(Rect2(pic.position.x, y + 306.0, pic.size.x, 200.0), Color("#5c8f4e"))
	m.draw_rect(Rect2(pic.position.x, ground - 4.0, pic.size.x, 80.0), Color("#4a5163"))
	m.draw_rect(Rect2(pic.position.x, ground - 8.0, pic.size.x, 5.0), CREAM)
	m._pixel_box(Rect2(30.0, ground - 190.0, 210.0, 184.0), Color("#f6e3bd"), INK) # the house
	m.draw_colored_polygon(PackedVector2Array([Vector2(10.0, ground - 186.0), Vector2(260.0, ground - 186.0), Vector2(216.0, ground - 256.0), Vector2(54.0, ground - 256.0)]), Color("#b8483f"))
	m.draw_polyline(PackedVector2Array([Vector2(10.0, ground - 186.0), Vector2(260.0, ground - 186.0), Vector2(216.0, ground - 256.0), Vector2(54.0, ground - 256.0), Vector2(10.0, ground - 186.0)]), INK, 4.0)
	m.draw_rect(Rect2(168.0, ground - 120.0, 50.0, 114.0), INK) # the door stands open
	m.draw_colored_polygon(PackedVector2Array([Vector2(168.0, ground - 120.0), Vector2(150.0, ground - 108.0), Vector2(150.0, ground + 2.0), Vector2(168.0, ground - 6.0)]), TEAL)
	m._pixel_box(Rect2(56.0, ground - 142.0, 78.0, 62.0), SUN, INK, 3.0) # dishes in the window
	for k in 5:
		m.draw_rect(Rect2(76.0 + float(k % 2) * 3.0, ground - 90.0 - float(k) * 7.0, 34.0, 5.0), CREAM if k % 2 else MIST)
	m.draw_rect(Rect2(372.0, ground - 58.0, 8.0, 54.0), INK) # breakfast for two, not eaten
	m.draw_rect(Rect2(490.0, ground - 58.0, 8.0, 54.0), INK)
	m._pixel_box(Rect2(356.0, ground - 74.0, 158.0, 14.0), CREAM, INK, 3.0)
	_show(Vector2(436.0, ground - 74.0), 104.0)
	for x: float in [378.0, 484.0]:
		m.draw_rect(Rect2(x - 13.0, ground - 80.0, 26.0, 5.0), INK)
		m.draw_rect(Rect2(x - 11.0, ground - 80.0, 22.0, 3.0), MIST)
	_sign(Rect2(364.0, ground - 58.0, 142.0, 32.0), CREAM, Color("#34508a"), 14)
	_person(JR, 254.0, ground + 30.0, page == 1)
	if page == 1: # the note
		m._pixel_box(Rect2(312.0, ground + 2.0, 46.0, 54.0), CREAM, INK, 2.0)
		for k in 4:
			m.draw_rect(Rect2(320.0, ground + 12.0 + float(k) * 10.0, 30.0 if k < 3 else 16.0, 3.0), INK)
	if page == 2:
		var x := 340.0 + pow(clampf(t - 1.0, 0.0, 6.0), 2.0) * 40.0
		_sprite(VAN, Vector2(x, ground - 4.0), 7.0)
		for k in 3:
			m.draw_circle(Vector2(x - 12.0 - float(k) * 20.0, ground + 48.0 - fmod(age * 20.0 + float(k) * 7.0, 22.0)), 6.0 + float(k) * 3.0, Color(CREAM, 0.4))

# 3. The wicked city, and the man with the stamp.
func _city(pic: Rect2) -> void:
	var y := pic.position.y
	var ground := pic.end.y - 70.0
	_bands(pic, [Color("#1c1636"), Color("#3a1a45"), Color("#6b2145"), Color("#a83440"), Color("#e0573c")], 320.0)
	m.draw_circle(Vector2(96.0, y + 82.0), 30.0, Color("#ffdf9a"))
	for i in range(int(pic.position.x / 62.0) - 1, int(pic.end.x / 62.0) + 1):
		var tall := 120.0 + float(posmod(i * 53, 110))
		var left := float(i) * 62.0
		m.draw_rect(Rect2(left, y + 330.0 - tall, 54.0, tall + 60.0), Color("#1f1833"))
		for k in 12:
			if posmod(i * 7 + k * 5, 4) != 0:
				m.draw_rect(Rect2(left + 9.0 + float(k % 3) * 14.0, y + 344.0 - tall + float(k / 3) * 26.0, 7.0, 11.0), Color(SUN, 0.85 if posmod(i + k, 3) else 0.35))
	m.draw_rect(Rect2(pic.position.x, y + 330.0, pic.size.x, 130.0), Color("#2a2140"))
	m.draw_rect(Rect2(pic.position.x, y + 330.0, pic.size.x, 4.0), INK)
	var glow := 1.0 if fmod(age, 2.3) > 0.12 else 0.4 # a neon dragon
	var worm := PackedVector2Array()
	for k in 30:
		worm.append(Vector2(250.0 + float(k) * 7.0, y + 76.0 + sin(float(k) * 0.55 + age * 1.5) * 16.0))
	m.draw_polyline(worm, Color(Color("#58e08a"), glow), 9.0)
	var head := worm[29]
	m.draw_colored_polygon(PackedVector2Array([head + Vector2(-4.0, -16.0), head + Vector2(34.0, -6.0), head + Vector2(16.0, 2.0), head + Vector2(32.0, 11.0), head + Vector2(-4.0, 14.0)]), Color(Color("#58e08a"), glow))
	m.draw_rect(Rect2(head + Vector2(6.0, -9.0), Vector2(5.0, 5.0)), CORAL)
	m.draw_rect(Rect2(284.0, y + 236.0, 10.0, 96.0), INK) # the big screen
	m.draw_rect(Rect2(460.0, y + 236.0, 10.0, 96.0), INK)
	m.draw_rect(Rect2(230.0, y + 98.0, 294.0, 156.0), Color(Color("#58e08a"), 0.12 * glow))
	m._pixel_box(Rect2(240.0, y + 106.0, 274.0, 138.0), Color("#123a3f"), INK, 4.0)
	_show(Vector2(296.0, y + 236.0), 122.0, Color(1, 1, 1, 0.75 + 0.25 * glow))
	var words := _name().split(" ", false)
	for k in mini(words.size(), 3):
		m._say(Vector2(346.0, y + 180.0 + (float(k) - float(mini(words.size(), 3) - 1) * 0.5) * 30.0), words[k], HORIZONTAL_ALIGNMENT_CENTER, 160.0, 20, Color(Color("#8ff0b4"), glow))
	for k in 11:
		m.draw_rect(Rect2(244.0, y + 112.0 + float(k) * 12.0, 266.0, 1.5), Color(INK, 0.16))
	if page == 0:
		_car(70.0, ground + 24.0)
	else:
		_person(JR, 110.0, ground + 34.0)
	_person(BOB, 366.0, ground - 40.0, true)
	m._pixel_box(Rect2(300.0, ground - 46.0, 200.0, 84.0), Color("#8a5a3c"), INK) # his desk
	m._say(Vector2(310.0, ground + 4.0), "BOB", HORIZONTAL_ALIGNMENT_CENTER, 180.0, 22, CREAM)
	if page == 2: # stamped
		var land := minf(1.0, t * 5.0)
		m._pixel_box(Rect2(48.0, y + 128.0, 168.0, 108.0), CREAM, INK)
		for k in 3:
			m.draw_rect(Rect2(66.0, y + 146.0 + float(k) * 12.0, 130.0 - float(k) * 24.0, 4.0), MIST)
		if land >= 1.0:
			m._pixel_box(Rect2(58.0, y + 186.0, 148.0, 38.0), CREAM, CORAL, 3.0)
			m._say(Vector2(62.0, y + 212.0), "JUSTIFIED", HORIZONTAL_ALIGNMENT_CENTER, 140.0, 16, CORAL)

# 4. The tower by the sea. She is already in the car.
func _tower(pic: Rect2) -> void:
	var y := pic.position.y
	var ground := pic.end.y - 70.0
	_bands(pic, [Color("#59b9dc"), Color("#7fd0e6"), Color("#a9e2ea"), Color("#d3f0e6")], 270.0)
	m.draw_rect(Rect2(pic.position.x, y + 262.0, pic.size.x, 70.0), Color("#1f8fb5"))
	for k in 12:
		m.draw_rect(Rect2(pic.position.x + fposmod(float(k) * 97.0 + sin(age * 0.7 + float(k)) * 8.0, pic.size.x), y + 272.0 + float(k % 4) * 13.0, 26.0, 3.0), Color(CREAM, 0.7))
	m.draw_rect(Rect2(pic.position.x, y + 318.0, pic.size.x, 160.0), Color("#ecc986"))
	m.draw_rect(Rect2(pic.position.x, ground + 14.0, pic.size.x, 80.0), Color("#4a5163"))
	var stone := Color("#e9d3a4") # the lighthouse, in three steps like the old one
	for step_box: Rect2 in [Rect2(50.0, y + 180.0, 130.0, 160.0), Rect2(72.0, y + 100.0, 86.0, 84.0), Rect2(92.0, y + 54.0, 46.0, 50.0)]:
		m._pixel_box(step_box, stone, INK)
		m.draw_rect(Rect2(step_box.end.x - 20.0, step_box.position.y + 5.0, 15.0, step_box.size.y - 9.0), stone.darkened(0.14))
	m.draw_rect(Rect2(100.0, y + 284.0, 30.0, 52.0), INK)
	m.draw_circle(Vector2(115.0, y + 44.0), 13.0 + sin(age * 6.0) * 2.0, SUN)
	for k in 7: # knotted sheets, out of the window
		m.draw_rect(Rect2(108.0 + sin(age * 1.6 + float(k) * 0.4) * float(k) * 0.8, y + 126.0 + float(k) * 22.0, 12.0, 18.0), CREAM if k % 2 else CORAL)
	m.draw_rect(Rect2(332.0, y + 336.0, 190.0, 8.0), Color(INK, 0.25)) # a kiosk on the sand
	m._pixel_box(Rect2(338.0, y + 168.0, 172.0, 172.0), Color("#5a3b3a"), INK)
	_show(Vector2(424.0, y + 292.0), 100.0)
	m._pixel_box(Rect2(332.0, y + 290.0, 184.0, 50.0), CREAM, INK)
	for k in 8:
		m.draw_rect(Rect2(326.0 + float(k) * 24.5, y + 158.0, 24.5, 30.0), CORAL if k % 2 else CREAM)
	m.draw_rect(Rect2(326.0, y + 154.0, 196.0, 5.0), INK)
	m.draw_rect(Rect2(326.0, y + 187.0, 196.0, 3.0), Color(INK, 0.5))
	_sign(Rect2(340.0, y + 298.0, 168.0, 34.0), SUN, INK)
	var off := maxf(0.0, t - 3.4) if page == 2 else 0.0
	var x := 290.0 + off * off * 90.0
	if page < 2:
		_person(JR, 172.0, ground + 40.0)
		_person(MISS_D, 262.0, ground + 34.0, true)
	else: # both in the car, her at the wheel
		_sprite(MISS_D.slice(0, 8), Vector2(x + 84.0, ground - 50.0), 5.0)
		_sprite(JR.slice(0, 8), Vector2(x + 32.0, ground - 48.0), 5.0)
	if page < 2:
		_car(400.0, ground + 52.0)
	else:
		_car(x, ground + 52.0)

func _sea(pic: Rect2, from: float, deep: float, col: Color, light: Color) -> void:
	m.draw_rect(Rect2(pic.position.x, from, pic.size.x, deep), col)
	for k in 14:
		m.draw_rect(Rect2(pic.position.x + fposmod(float(k) * 97.0 + sin(age * 0.7 + float(k)) * 8.0, pic.size.x), from + 9.0 + float(k % 5) * deep * 0.17, 26.0, 3.0), light)

# 5. A terrace above a blue and white village. Where the horizon was, there is a price tag.
func _cafe(pic: Rect2) -> void:
	var y := pic.position.y
	var ground := pic.end.y - 70.0
	_bands(pic, [Color("#6fbfe6"), Color("#96d3ec"), Color("#bfe6ee"), Color("#ffe9c4")], 250.0)
	_sea(pic, y + 240.0, 90.0, Color("#1f86c0"), Color(CREAM, 0.6))
	var gap := Rect2(262.0, y + 206.0, 200.0, 66.0) # a piece has been cut out and taken away
	m.draw_rect(gap, Color("#f3f0ea"))
	for k in 13:
		m.draw_rect(Rect2(gap.position.x + 16.0 * float(k), gap.position.y - 2.0, 8.0, 4.0), INK)
		m.draw_rect(Rect2(gap.position.x + 16.0 * float(k), gap.end.y - 2.0, 8.0, 4.0), INK)
	var sway := sin(age * 1.6) * 3.0
	m.draw_line(Vector2(305.0, y + 206.0), Vector2(305.0 + sway, y + 224.0), INK, 3.0)
	m._pixel_box(Rect2(258.0 + sway, y + 222.0, 94.0, 34.0), SUN, INK, 3.0)
	m._say(Vector2(262.0 + sway, y + 246.0), "SOLD" if page == 0 else "9.99" if page == 1 else "OURS", HORIZONTAL_ALIGNMENT_CENTER, 86.0, 18, INK if page < 2 else CORAL)
	m._pixel_box(Rect2(-14.0, y + 70.0, 196.0, 330.0), Color("#fffaf0"), INK) # the cafe
	m.draw_circle(Vector2(84.0, y + 70.0), 54.0, INK)
	m.draw_circle(Vector2(84.0, y + 70.0), 50.0, Color("#fffaf0"))
	m.draw_rect(Rect2(-10.0, y + 74.0, 188.0, 60.0), Color("#fffaf0"))
	for x: float in [18.0, 112.0]: # studded shutters
		m._pixel_box(Rect2(x, y + 128.0, 46.0, 62.0), Color("#2f7fc4"), INK, 3.0)
		m.draw_rect(Rect2(x + 21.0, y + 131.0, 4.0, 56.0), INK)
	m._pixel_box(Rect2(56.0, y + 226.0, 66.0, 118.0), Color("#2f7fc4"), INK, 4.0)
	for k in 12:
		m.draw_rect(Rect2(68.0 + 18.0 * float(k % 3), y + 242.0 + 22.0 * float(k / 3), 4.0, 4.0), SUN)
	for k in 9: # a bush in flower over the wall
		m.draw_circle(Vector2(168.0 + 9.0 * float(k % 4), y + 96.0 + 13.0 * float(k)), 13.0, Color("#d8478c") if k % 3 else Color("#3f7a45"))
	m.draw_rect(Rect2(pic.position.x, ground - 26.0, pic.size.x, 100.0), Color("#e8dcc6"))
	m.draw_rect(Rect2(pic.position.x, ground - 40.0, pic.size.x, 16.0), Color("#fffaf0"))
	m.draw_rect(Rect2(pic.position.x, ground - 26.0, pic.size.x, 4.0), INK)
	m.draw_rect(Rect2(392.0, ground - 40.0, 8.0, 64.0), INK) # the table
	m._pixel_box(Rect2(336.0, ground - 54.0, 122.0, 14.0), Color("#2f7fc4"), INK, 3.0)
	_show(Vector2(397.0, ground - 54.0), 100.0)
	_sign(Rect2(340.0, ground - 36.0, 114.0, 30.0), CREAM, Color("#2f6fc4"), 14)
	_person(JR, 218.0, ground + 34.0)
	_person(MISS_D, 466.0, ground + 34.0, true)

# 6. The witnesses.
func _goats(pic: Rect2) -> void:
	var y := pic.position.y
	var ground := pic.end.y - 70.0
	_bands(pic, [Color("#7cc4e4"), Color("#a8d8e6"), Color("#f7dfae"), Color("#f5c68a")], 280.0)
	_sea(pic, y + 262.0, 46.0, Color("#2f84a4"), Color(CREAM, 0.6))
	m.draw_rect(Rect2(pic.position.x, y + 304.0, pic.size.x, 200.0), Color("#d9b27a"))
	m.draw_rect(Rect2(pic.position.x, ground + 14.0, pic.size.x, 80.0), Color("#4a5163"))
	for side: float in [-1.0, 1.0]: # an old thorny trunk
		m.draw_line(Vector2(158.0, ground - 6.0), Vector2(158.0 + side * 52.0, y + 180.0), INK, 24.0)
		m.draw_line(Vector2(158.0, ground - 8.0), Vector2(158.0 + side * 52.0, y + 180.0), Color("#8a6446"), 16.0)
	for b: Vector3 in [Vector3(70, 150, 52), Vector3(248, 150, 52), Vector3(112, 98, 52), Vector3(208, 98, 54), Vector3(160, 148, 56)]:
		m.draw_circle(Vector2(b.x, y + b.y), b.z + 4.0, INK)
	for b: Vector3 in [Vector3(70, 150, 52), Vector3(248, 150, 52), Vector3(112, 98, 52), Vector3(208, 98, 54), Vector3(160, 148, 56)]:
		m.draw_circle(Vector2(b.x, y + b.y), b.z, Color("#5d7237"))
	for b: Vector3 in [Vector3(64, 138, 34), Vector3(240, 136, 34), Vector3(108, 84, 34), Vector3(204, 82, 34)]:
		m.draw_circle(Vector2(b.x, y + b.y), b.z, Color("#8fa350"))
	var hides: Array[Color] = [CREAM, Color("#7a5038"), Color("#e0a05a"), Color("#55474a")]
	var spots: Array[Vector2] = [Vector2(32, 116), Vector2(112, 42), Vector2(204, 62), Vector2(232, 146)]
	for k in 4:
		var talks := page > 0 and k == 2 and t * PACE < float(_letters()) and fmod(age, 0.3) < 0.15
		_goat(Vector2(spots[k].x, y + spots[k].y - (2.0 if fmod(age + float(k) * 0.4, 1.6) < 0.8 else 0.0)), hides[k], talks)
	m._pixel_box(Rect2(392.0, ground - 116.0, 130.0, 128.0), Color("#a4502f"), INK) # a tea stall
	_show(Vector2(457.0, ground - 40.0), 74.0)
	_sign(Rect2(398.0, ground - 36.0, 118.0, 34.0), CREAM, Color("#2f7a45"), 14)
	for k in 6:
		m.draw_rect(Rect2(384.0 + 24.4 * float(k), ground - 132.0, 24.4, 24.0), Color("#2f9e6e") if k % 2 else CREAM)
	m.draw_rect(Rect2(384.0, ground - 135.0, 146.0, 4.0), INK)
	_person(JR, 268.0 if page < 2 else 236.0, ground + 40.0, true)
	if page == 2:
		_person(MISS_D, 314.0, ground + 42.0, true)

func _goat(at: Vector2, hide: Color, talks: bool) -> void:
	for x: float in [2.0, 12.0, 32.0, 42.0]:
		m.draw_rect(Rect2(at.x + x, at.y + 24.0, 5.0, 16.0), INK)
	m.draw_rect(Rect2(at.x - 3.0, at.y + 1.0, 54.0, 28.0), INK)
	m.draw_rect(Rect2(at.x, at.y + 4.0, 48.0, 22.0), hide)
	m.draw_rect(Rect2(at.x + 39.0, at.y - 19.0, 28.0, 28.0), INK)
	m.draw_rect(Rect2(at.x + 42.0, at.y - 16.0, 22.0, 22.0), hide)
	m.draw_rect(Rect2(at.x + 56.0, at.y - 10.0, 4.0, 6.0), INK)
	for x: float in [44.0, 52.0]:
		m.draw_line(Vector2(at.x + x, at.y - 18.0), Vector2(at.x + x - 7.0, at.y - 31.0), INK, 4.0)
	m.draw_rect(Rect2(at.x + 54.0, at.y + 5.0, 7.0, 10.0), INK) # the beard
	if talks:
		m.draw_rect(Rect2(at.x + 58.0, at.y - 1.0, 9.0, 6.0), Color("#c23b4a"))

# The same person looking away from us: hair, and a plain back.
func _behind(rows: Array[String], coat: String) -> Array[String]:
	var out: Array[String] = []
	for r in rows.size():
		var row := rows[r]
		if r < 7:
			for c: String in ["S", "E", "K", "W", "O"]:
				row = row.replace(c, "H")
		elif r < 13:
			row = row.replace("W", coat).replace("Y", coat)
		out.append(row)
	return out

# 7. The far west. The sunset is back, and the island lies across the water. Quiet on purpose.
func _shore(pic: Rect2) -> void:
	var y := pic.position.y
	var ground := pic.end.y - 70.0
	_bands(pic, [Color("#4a3f78"), Color("#8a4f86"), Color("#d4687a"), Color("#f79a62"), Color("#ffd07a")], 244.0)
	var low := 214.0 if page > 0 else 214.0 - 40.0 * maxf(0.0, 1.0 - t * 0.6)
	m.draw_circle(Vector2(392.0, y + low), 52.0, Color("#fff0b8"))
	_sea(pic, y + 240.0, 100.0, Color("#3a5f92"), Color("#ffcf8a", 0.75))
	for k in 5:
		m.draw_rect(Rect2(366.0 - 5.0 * float(k) + sin(age + float(k)) * 5.0, y + 248.0 + 15.0 * float(k), 52.0 + 10.0 * float(k), 4.0), Color("#fff0b8", 0.8))
	m.draw_rect(Rect2(66.0, y + 228.0, 196.0, 16.0), Color("#4b4244")) # the island: the round fort, old houses, palms
	m.draw_rect(Rect2(74.0, y + 200.0, 52.0, 32.0), Color("#8a5a4c"))
	m.draw_rect(Rect2(74.0, y + 196.0, 52.0, 6.0), Color("#b57a5e"))
	for k in 5:
		var tall := 22.0 + 7.0 * float((k * 2) % 3)
		m.draw_rect(Rect2(134.0 + 23.0 * float(k), y + 230.0 - tall, 21.0, tall), [Color("#c97a54"), Color("#b5594c"), Color("#d99a62"), Color("#a8505a"), Color("#c98a5c")][k])
		m.draw_rect(Rect2(142.0 + 23.0 * float(k), y + 238.0 - tall, 5.0, 7.0), Color("#ffdf9a"))
	for x: float in [130.0, 204.0, 254.0]:
		m.draw_line(Vector2(x, y + 230.0), Vector2(x + 3.0, y + 190.0), INK, 3.0)
		for k in 5:
			m.draw_line(Vector2(x + 3.0, y + 190.0), Vector2(x + 3.0, y + 190.0) + Vector2.from_angle(-2.9 + 0.65 * float(k)) * 15.0 + Vector2(0.0, 4.0), INK, 3.0)
	m.draw_rect(Rect2(pic.position.x, y + 326.0, pic.size.x, 170.0), Color("#c98f62"))
	m.draw_rect(Rect2(pic.position.x, ground + 26.0, pic.size.x, 80.0), Color("#4a5163"))
	if page != 1: # nothing for sale while they look at the island
		m._pixel_box(Rect2(26.0, ground - 88.0, 122.0, 96.0), Color("#34508a"), INK)
		_show(Vector2(87.0, ground - 22.0), 62.0)
		_sign(Rect2(32.0, ground - 22.0, 110.0, 26.0), CREAM, Color("#34508a"), 13)
	_person(JR if page != 1 else _behind(JR, "R"), 210.0, ground + 34.0)
	_person(MISS_D if page != 1 else _behind(MISS_D, "P"), 288.0, ground + 34.0, true)
	if page != 1:
		_car(372.0, ground + 54.0)

# The man who buys everything: a sharp suit and a shiny head.
const EDISUN: Array[String] = ["..........", "..HHHHH...", ".HHLLLLH..", ".HLLLLLL..", "..LELLEL..", "..LLLLLL..", "..LLKKLL..", "...LLLL...", ".KKKWWKKK.", "KKKKWOKKKK",
	"KKKKWOKKKK", "LKKKWOKKKL", "LKKKKKKKKL", "..KKKKKK..", "..NN..NN..", "..NN..NN..", "..NN..NN..", ".KKK..KKK."]

func _danfo(at: Vector2, w: float) -> void:
	m._pixel_box(Rect2(at.x, at.y - 74.0, w, 62.0), Color("#f7c21f"), INK)
	m.draw_rect(Rect2(at.x + 4.0, at.y - 40.0, w - 8.0, 5.0), INK)
	m.draw_rect(Rect2(at.x + 4.0, at.y - 30.0, w - 8.0, 5.0), INK)
	for k in 3:
		m.draw_rect(Rect2(at.x + 10.0 + (w - 14.0) / 3.0 * float(k), at.y - 66.0, (w - 38.0) / 3.0, 20.0), Color("#8fd0e0"))
		m.draw_rect(Rect2(at.x + 16.0 + (w - 14.0) / 3.0 * float(k), at.y - 58.0, 12.0, 12.0), Color("#6d4430"))
	for x: float in [at.x + 22.0, at.x + w - 24.0]:
		m.draw_circle(Vector2(x, at.y - 10.0), 13.0, INK)
		m.draw_circle(Vector2(x, at.y - 10.0), 5.0, MIST)

# 8. A gate across the only road, and everybody behind it.
func _toll(pic: Rect2) -> void:
	var y := pic.position.y
	var ground := pic.end.y - 70.0
	_bands(pic, [Color("#f0b878"), Color("#f5c98a"), Color("#f9dca4"), Color("#fdebc0")], 262.0)
	for k in 9: # the city
		var tall := 60.0 + 34.0 * float((k * 5) % 4)
		var x := pic.position.x + pic.size.x / 9.0 * float(k)
		m.draw_rect(Rect2(x, y + 262.0 - tall, pic.size.x / 9.0 + 1.0, tall), Color("#c98f6e") if k % 2 else Color("#d9a27c"))
		for i in 3:
			m.draw_rect(Rect2(x + 12.0, y + 274.0 - tall + 18.0 * float(i), 24.0, 6.0), Color("#f5d49a"))
	m.draw_rect(Rect2(pic.position.x, y + 260.0, pic.size.x, 44.0), Color("#4c9fa0"))
	m.draw_rect(Rect2(pic.position.x, y + 300.0, pic.size.x, 200.0), Color("#c9b590"))
	m.draw_rect(Rect2(pic.position.x, ground - 34.0, pic.size.x, 130.0), Color("#4a5163"))
	var hoot := sin(age * 34.0) * 1.6 if page == 2 else 0.0
	_danfo(Vector2(-70.0, ground - 22.0 + hoot), 178.0)
	_danfo(Vector2(-30.0, ground + 22.0 - hoot), 178.0)
	if page == 2:
		for k in 3:
			m.draw_arc(Vector2(152.0, ground - 40.0), 12.0 + 10.0 * float(k), -0.8, 0.8, 8, INK, 3.0)
	m._pixel_box(Rect2(424.0, ground - 180.0, 100.0, 172.0), Color("#2f3f6e"), INK) # his booth
	m._pixel_box(Rect2(436.0, ground - 158.0, 76.0, 66.0), Color("#fff0b8"), INK, 3.0)
	m._pixel_box(Rect2(410.0, ground - 212.0, 126.0, 38.0), CORAL, INK, 3.0)
	m._say(Vector2(414.0, ground - 184.0), "TOLL", HORIZONTAL_ALIGNMENT_CENTER, 118.0, 24, CREAM)
	var up := clampf(t - 1.6, 0.0, 1.0) * 1.15 if page == 2 else 0.0 # the bar opens in the end
	var hinge := Vector2(414.0, ground - 66.0)
	var tip := hinge + Vector2.from_angle(PI + up) * 200.0
	m.draw_line(hinge, tip, INK, 16.0)
	for k in 8:
		m.draw_line(hinge.lerp(tip, float(k) / 8.0), hinge.lerp(tip, float(k + 1) / 8.0), CORAL if k % 2 else CREAM, 9.0)
	_person(EDISUN, 350.0, ground + 34.0, false)
	_person(JR, 168.0, ground + 40.0)
	if page == 2:
		_person(MISS_D, 252.0, ground + 42.0)
	else: # sold between the cars
		_show(Vector2(296.0, ground + 32.0), 72.0)
		_sign(Rect2(248.0, ground + 34.0, 98.0, 26.0), CREAM, Color("#2f6fc4"), 12)
	if page == 1: # what he has
		m._pixel_box(Rect2(236.0, ground - 66.0, 34.0, 22.0), Color("#e8c07a"), INK, 3.0)
		m.draw_rect(Rect2(240.0, ground - 57.0, 26.0, 5.0), Color("#4b9b5a"))

# 9. Red and white ribs of rock, a low sun, and someone who parked badly.
func _cliffs(pic: Rect2) -> void:
	var y := pic.position.y
	var ground := pic.end.y - 70.0
	_bands(pic, [Color("#33305e"), Color("#5f447a"), Color("#a05a80"), Color("#e0806c"), Color("#f8b878")], 280.0)
	for k in 16:
		m.draw_rect(Rect2(pic.position.x + fposmod(float(k) * 71.0, pic.size.x), y + 12.0 + float((k * 37) % 120), 3.0, 3.0), Color(CREAM, 0.8 if fmod(age + float(k) * 0.3, 2.0) < 1.6 else 0.3))
	var layers: Array[Color] = [Color("#8a4a52"), Color("#c2664e"), Color("#e8b89a"), Color("#d08066"), Color("#f2d9c4")]
	for i in layers.size():
		var hill := PackedVector2Array([Vector2(pic.position.x, pic.end.y)])
		var x := pic.position.x
		while x < pic.end.x + 24.0:
			var spike := absf(fposmod(x * 0.021 + float(i) * 0.37, 1.0) - 0.5) * 2.0
			hill.append(Vector2(x, y + 176.0 + 34.0 * float(i) - 46.0 * spike - 14.0 * sin(x * 0.01 + float(i))))
			x += 12.0
		hill.append(Vector2(pic.end.x + 24.0, pic.end.y))
		m.draw_colored_polygon(hill, layers[i])
	m.draw_rect(Rect2(pic.position.x, ground - 20.0, pic.size.x, 120.0), Color("#d9a283"))
	m.draw_rect(Rect2(pic.position.x, ground + 26.0, pic.size.x, 80.0), Color("#4a5163"))
	var lift := pow(clampf(t - 1.2, 0.0, 4.0), 2.0) * 34.0 if page == 2 else 0.0
	var at := Vector2(378.0, ground - 62.0 - lift + sin(age * 1.8) * (4.0 if page == 2 else 0.0))
	if page == 2:
		m.draw_colored_polygon(PackedVector2Array([at + Vector2(-34.0, 24.0), at + Vector2(34.0, 24.0), at + Vector2(66.0, 110.0 + lift * 0.4), at + Vector2(-66.0, 110.0 + lift * 0.4)]), Color(0.56, 0.94, 0.7, 0.3))
	else:
		for x: float in [-58.0, 58.0]:
			m.draw_line(at + Vector2(x * 0.7, 16.0), at + Vector2(x, 62.0), INK, 6.0)
	m.draw_circle(at + Vector2(0.0, -20.0), 44.0, INK)
	m.draw_circle(at + Vector2(0.0, -20.0), 39.0, Color("#a9e2f7"))
	for k in 2: # two of them, tired
		var c := at + Vector2(-15.0 + 30.0 * float(k), -24.0)
		m.draw_circle(c, 11.0, Color("#6fc46a"))
		for side: float in [-4.0, 4.0]:
			m.draw_rect(Rect2(c + Vector2(side - 2.0, -4.0), Vector2(4.0, 6.0 if fmod(age + float(k), 2.6) > 0.2 else 1.5)), INK)
	m._pixel_box(Rect2(at + Vector2(-104.0, -8.0), Vector2(208.0, 28.0)), MIST, INK)
	for k in 6:
		m.draw_circle(at + Vector2(-82.0 + 33.0 * float(k), 6.0), 5.0, SUN if int(age * 3.0) % 6 == k else CORAL)
	m._pixel_box(Rect2(26.0, ground - 22.0, 104.0, 52.0), Color("#2f6fd0"), INK) # a cool box
	_show(Vector2(78.0, ground - 20.0), 66.0)
	_sign(Rect2(32.0, ground - 8.0, 92.0, 26.0), CREAM, Color("#2f6fd0"), 13)
	_person(JR, 156.0, ground + 40.0)
	_person(MISS_D, 232.0, ground + 40.0, page == 0)

# 10. Home. A long table outside, a warm window, the mountain behind it, and one chair too many. Or not.
func _dinner(pic: Rect2) -> void:
	var y := pic.position.y
	var ground := pic.end.y - 70.0
	_bands(pic, [Color("#2f2c5a"), Color("#4d3a70"), Color("#8a4f7c"), Color("#cf6d72"), Color("#f2a469")], 260.0)
	m.draw_colored_polygon(PackedVector2Array([Vector2(pic.position.x, y + 262.0), Vector2(200.0, y + 236.0), Vector2(238.0, y + 150.0), Vector2(258.0, y + 142.0), Vector2(452.0, y + 142.0), Vector2(478.0, y + 162.0), Vector2(pic.end.x, y + 246.0), Vector2(pic.end.x, y + 270.0)]), Color("#3d355f"))
	m.draw_rect(Rect2(pic.position.x, y + 256.0, pic.size.x, 260.0), Color("#5c7a44"))
	for k in 34: # flowers up to the door
		var p := Vector2(pic.position.x + fposmod(float(k) * 83.0, pic.size.x), y + 268.0 + float((k * 29) % 90))
		m.draw_rect(Rect2(p, Vector2(6.0, 6.0)), [Color("#ff9a3c"), CREAM, Color("#d77ad0")][k % 3])
	m._pixel_box(Rect2(14.0, ground - 200.0, 170.0, 196.0), Color("#f6e3bd"), INK) # the house from the first story
	m.draw_colored_polygon(PackedVector2Array([Vector2(-6.0, ground - 196.0), Vector2(204.0, ground - 196.0), Vector2(166.0, ground - 262.0), Vector2(32.0, ground - 262.0)]), Color("#b8483f"))
	m.draw_polyline(PackedVector2Array([Vector2(-6.0, ground - 196.0), Vector2(204.0, ground - 196.0), Vector2(166.0, ground - 262.0), Vector2(32.0, ground - 262.0), Vector2(-6.0, ground - 196.0)]), INK, 4.0)
	m._pixel_box(Rect2(34.0, ground - 152.0, 62.0, 56.0), SUN, INK, 3.0)
	m.draw_rect(Rect2(122.0, ground - 126.0, 44.0, 122.0), SUN)
	m.draw_rect(Rect2(pic.position.x, ground - 4.0, pic.size.x, 90.0), Color("#6d5a4a"))
	for k in 9: # lights on a string
		var x := 190.0 + 40.0 * float(k)
		m.draw_line(Vector2(x - 20.0, y + 206.0 + 8.0 * sin(float(k) * 1.4)), Vector2(x + 20.0, y + 206.0 + 8.0 * sin(float(k + 1) * 1.4)), INK, 2.0)
		m.draw_circle(Vector2(x, y + 214.0 + 8.0 * sin(float(k) * 1.4 + 0.7)), 5.0, Color("#ffe9a0") if fmod(age + float(k) * 0.7, 3.0) > 0.3 else SUN)
	_person(MOM, 180.0, ground + 6.0)
	_person(JR, 262.0, ground + 6.0, page == 1)
	if page == 2:
		_person(EDISUN, 440.0 - 16.0 * clampf(t - 1.5, 0.0, 1.0), ground + 6.0, true)
	else:
		_person(MISS_D, 440.0, ground + 6.0, true)
	for x: float in [190.0, 494.0]:
		m.draw_rect(Rect2(x, ground - 10.0, 9.0, 62.0), INK)
	m._pixel_box(Rect2(168.0, ground - 28.0, 354.0, 20.0), CREAM, INK, 3.0)
	for k in 3 + (1 if page == 2 else 0): # plates, and one more
		var x: float = [212.0, 300.0, 474.0, 420.0][k]
		m.draw_rect(Rect2(x - 20.0, ground - 34.0, 40.0, 6.0), INK)
		m.draw_rect(Rect2(x - 17.0, ground - 34.0, 34.0, 3.0), MIST)
		m.draw_rect(Rect2(x - 9.0, ground - 41.0, 18.0, 7.0), CORAL if k % 2 else Color("#e8b04a"))
	_show(Vector2(362.0, ground - 28.0), 78.0)
	_sign(Rect2(302.0, ground - 6.0, 120.0, 28.0), CREAM, Color("#a8441f"), 13)

const MOM: Array[String] = ["...GGGG...", "..GGGGGG..", ".GGGGGGGG.", ".GSSSSSSG.", "..SESSES..", "..SSSSSS..", "..SSWWSS..", "...SSSS...", ".TTTWWTTT.", "TTTWWWWTTT",
	"TTTWWWWTTT", "STTWWWWTTS", "STTWWWWTTS", ".TTWWWWTT.", ".TTTTTTTT.", "..SS..SS..", "..SS..SS..", ".KKK..KKK."]
