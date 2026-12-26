extends RefCounted

# The two-player screens. Drawing only: taps go to duel.tap().

const NetRelay := preload("res://scripts/net_relay.gd")
const GameData := preload("res://scripts/game_data.gd")
const W := 540.0
const DIM := Color("#a9b8d6")
const DARK := Color("#2d3a5f")
const EDGE := Color("#475569")

static func text(m, y: float, s: String, size: int, col: Color) -> void:
	m._say(Vector2(34.0, y), s, HORIZONTAL_ALIGNMENT_CENTER, W - 68.0, size, col)

static func car(m, x: float, y: float, index: int, body: Color, rot: float) -> void:
	var ev := index == 0
	m._draw_car_shape(x, y, 40.0, 72.0, body, Color("#22d3ee") if ev else Color("#f8fafc"), rot, true, ev, "cyber" if ev else "muscle", true, true)

static func draw(d, m) -> void:
	var cy: float = m._vp().y * 0.5
	var top := cy - 290.0
	m.draw_rect(m._full_rect(), Color(m.INK, 0.5))
	m._pixel_box(Rect2(34.0, top, W - 68.0, 580.0), m.INK, m.CREAM)

	var mine: int = d.car_index()
	var my_col: Color = m._current_car()["body_color"]
	var green: Color = m.CORAL
	var light := Color("#86efac")
	match d.phase:
		d.Phase.CHOOSE:
			text(m, top + 62.0, "RACE FRIENDS", 34, Color("#fff3d6"))
			car(m, W * 0.5, top + 150.0, mine, my_col, 0.0)
			m._draw_button("vs_wifi", Rect2(70.0, top + 230.0, 400.0, 80.0), "SAME WI-FI", green, Color("#fff3d6"), light, 26)
			m._draw_button("vs_online", Rect2(70.0, top + 330.0, 400.0, 80.0), "ONLINE", m.TEAL, Color("#fff3d6"), Color("#93c5fd"), 26)
			_mode(d, m, top)
		d.Phase.WIFI:
			_draw_wifi(d, m, top, mine, my_col)
			_mode_or_five(d, m, top, "vs_pack")
		d.Phase.PACK:
			_draw_pack(d, m, top)
		d.Phase.ONLINE:
			text(m, top + 62.0, "ONLINE", 34, Color("#fff3d6"))
			car(m, W * 0.5, top + 150.0, mine, my_col, 0.0)
			text(m, top + 218.0, _crowd(d), 17, DIM)
			m._draw_button("vs_any", Rect2(70.0, top + 236.0, 400.0, 84.0), "ANYONE", green, Color("#fff3d6"), light, 32)
			m._draw_button("vs_new", Rect2(70.0, top + 336.0, 194.0, 70.0), "GET A CODE", m.TEAL, Color("#fff3d6"), Color("#93c5fd"), 16)
			m._draw_button("vs_type", Rect2(276.0, top + 336.0, 194.0, 70.0), "TYPE A CODE", DARK, Color("#fff3d6"), EDGE, 16)
			_mode_or_five(d, m, top, "vs_room")
		d.Phase.SEEK:
			text(m, top + 62.0, "LOOKING", 34, Color("#fff3d6"))
			var at := Vector2(W * 0.5, top + 190.0)
			for k in 2:
				var p := fmod(m.wave_time * 0.5 + float(k) * 0.5, 1.0)
				m.draw_arc(at, 48.0 + p * 50.0, 0.0, TAU, 40, Color(0.4, 0.9, 1.0, 0.5 * (1.0 - p)), 2.0)
			car(m, at.x, at.y, mine, my_col, 0.0)
			text(m, top + 326.0, "YOU ARE " + d.nick(d.my_id, mine), 17, DIM)
			text(m, top + 366.0, _crowd(d), 20, m.SUN)
			_mode(d, m, top)
		d.Phase.CODE:
			text(m, top + 62.0, "ROOM", 34, Color("#fff3d6"))
			var code: String = d.link.code if d.link is NetRelay else ""
			_draw_slots(m, code, top + 150.0)
			_dots(m, top + 290.0)
			if d.link != null and d.link.is_host and code != "":
				text(m, top + 338.0, "TELL YOUR FRIEND, OR", 18, DIM)
				m._draw_button("vs_share", Rect2(70.0, top + 362.0, 400.0, 84.0), "SHARE A LINK", green, Color("#fff3d6"), light, 28)
			else:
				text(m, top + 338.0, "CONNECTING", 18, DIM)
		d.Phase.TYPE:
			_draw_slots(m, d.typed, top + 34.0)
			for i in NetRelay.LETTERS.length():
				var ch := NetRelay.LETTERS[i]
				m._draw_button("vs_key_" + ch, Rect2(58.0 + float(i % 5) * 86.0, top + 140.0 + floorf(i / 5.0) * 66.0, 78.0, 58.0), ch, DARK, Color("#fff3d6"), EDGE, 24)
			m._draw_button("vs_del", Rect2(58.0, top + 408.0, 422.0, 56.0), "DELETE", DARK, Color("#fff3d6"), EDGE, 18)
		d.Phase.MEET when d.away() and d._silence > 1.0:
			text(m, top + 62.0, "YOU ARE IN", 34, Color("#fff3d6"))
			car(m, W * 0.5, top + 190.0, mine, my_col, 0.0)
			_dots(m, top + 290.0)
			text(m, top + 338.0, "YOUR FRIEND IS ON THE WAY", 18, DIM)
		d.Phase.MEET:
			text(m, top + 62.0, "GET READY", 34, Color("#fff3d6"))
			var slide := 60.0 * maxf(0.0, 1.0 - d._meet * 2.5)
			car(m, 170.0 - slide, top + 240.0, mine, my_col, -0.1)
			car(m, 370.0 + slide, top + 240.0, d.rival_car, d.RIVAL_COLORS[d.rival_car], 0.1)
			text(m, top + 252.0, "VS", 40, m.SUN)
			text(m, top + 400.0, "LAST ONE DRIVING WINS" if d.want_knockout or d.rival_wants else "FIRST TO THE FINISH", 20, m.SUN)
			m._say(Vector2(90.0, top + 320.0), d.nick(d.my_id, mine), HORIZONTAL_ALIGNMENT_CENTER, 160.0, 18, Color("#fff3d6"))
			m._say(Vector2(290.0, top + 320.0), d.nick(d.rival_id, d.rival_car), HORIZONTAL_ALIGNMENT_CENTER, 160.0, 18, Color("#fff3d6"))
	var note: String = d.notice
	if note == "" and d.link != null:
		note = d.link.problem
	if note != "":
		text(m, top + 492.0, note, 17, m.SUN)
	m._draw_button("menu", Rect2(150.0, top + 508.0, 240.0, 52.0), "HOME", DARK, Color("#fff3d6"), Color("#64748b"), 17)

# How many people are there, in words.
static func _crowd(d) -> String:
	if not d.link is NetRelay or d.link.looking < 0:
		return ""
	var others: int = d.link.looking - (1 if d.phase == d.Phase.SEEK else 0)
	if others > 0:
		return "%d LOOKING NOW" % others
	if d.link.racing > 0:
		return "%d RACING NOW" % d.link.racing
	return "YOU ARE THE FIRST HERE" if d.phase == d.Phase.SEEK else "NOBODY WAITING YET"

# Tap to switch. If either of you wants LAST ONE, that is what you drive.
static func _mode(d, m, top: float) -> void:
	m._draw_button("vs_mode", Rect2(70.0, top + 422.0, 400.0, 50.0), "MODE: LAST ONE" if d.want_knockout else "MODE: RACE", DARK, m.SUN, EDGE, 20)

static func _mode_or_five(d, m, top: float, id: String) -> void:
	m._draw_button("vs_mode", Rect2(70.0, top + 422.0, 194.0, 50.0), "LAST ONE" if d.want_knockout else "RACE", DARK, m.SUN, EDGE, 18)
	m._draw_button(id, Rect2(276.0, top + 422.0, 194.0, 50.0), "UP TO 5", m.TEAL, Color("#fff3d6"), Color("#93c5fd"), 18)

static func _draw_wifi(d, m, top: float, mine: int, my_col: Color) -> void:
	text(m, top + 58.0, "SAME WI-FI", 32, Color("#fff3d6"))
	var at := Vector2(W * 0.5, top + 134.0)
	for k in 2:
		var p := fmod(m.wave_time * 0.6 + float(k) * 0.5, 1.0)
		m.draw_arc(at, 44.0 + p * 34.0, 0.0, TAU, 40, Color(0.4, 0.9, 1.0, 0.5 * (1.0 - p)), 2.0)
	car(m, at.x, at.y, mine, my_col, 0.0)
	text(m, top + 216.0, "YOU ARE " + d.nick(d.my_id, mine), 17, DIM)
	var found: Dictionary = d.link.found if d.link != null else {}
	var packs: Dictionary = d.link.packs if d.link != null else {}
	if found.is_empty() and packs.is_empty():
		_dots(m, top + 310.0)
		text(m, top + 360.0, "OPEN THIS SCREEN ON BOTH PHONES", 17, DIM)
		return
	var i := 0
	for id in packs:
		if i >= 2:
			break
		m._draw_button("vs_pack_%d" % id, Rect2(70.0, top + 236.0 + float(i) * 78.0, 400.0, 68.0), "JOIN  %s  %d/5" % [d.nick(id, int(packs[id]["car"])), int(packs[id]["count"])], m.TEAL, Color("#fff3d6"), Color("#93c5fd"), 20)
		i += 1
	for id in found:
		if i >= 2:
			break
		var y := top + 236.0 + float(i) * 78.0
		var idx := int(found[id]["car"])
		m._draw_button("vs_join_%d" % id, Rect2(70.0, y, 400.0, 68.0), "..." if d.link.is_joining() and d.link._target_id == id else "RACE  " + d.nick(id, idx), m.CORAL, Color("#fff3d6"), Color("#86efac"), 22)
		i += 1

# Who is in, one line each, in the colour of their car.
static func _draw_pack(d, m, top: float) -> void:
	var online: bool = d.link is NetRelay
	text(m, top + 58.0, "ROOM " + d.link.code if online and d.link.code != "" else "UP TO 5", 32, Color("#fff3d6"))
	var roster: Dictionary = d.link.roster if d.link != null else {}
	for s in 5:
		var y := top + 82.0 + float(s) * 54.0
		var row := Rect2(70.0, y, 400.0, 46.0)
		m.draw_rect(row, Color(0.09, 0.13, 0.2, 1.0))
		if not roster.has(s):
			m.draw_rect(row, EDGE, false, 2.0)
			continue
		var col: Color = d.PACK_COLORS[s]
		m.draw_rect(row, col, false, 2.5)
		car(m, 104.0, y + 23.0, int(roster[s]["car"]), col, PI * 0.5)
		m._say(Vector2(152.0, y + 31.0), d.nick(int(roster[s]["id"]), int(roster[s]["car"])) + ("  YOU" if s == d.link.me() else ""), HORIZONTAL_ALIGNMENT_LEFT, 300.0, 20, Color("#fff3d6"))
	if d.link == null or not d.link.is_host or roster.is_empty():
		_dots(m, top + 386.0)
		text(m, top + 432.0, "WAITING FOR " + d.nick(int(roster[0]["id"]), int(roster[0]["car"])) if roster.has(0) else "CONNECTING", 18, DIM)
		return
	if online:
		m._draw_button("vs_share", Rect2(70.0, top + 356.0, 194.0, 62.0), "SHARE A LINK", m.TEAL, Color("#fff3d6"), Color("#93c5fd"), 15)
		if d.link.ready():
			m._draw_button("vs_go", Rect2(276.0, top + 356.0, 194.0, 62.0), "START", m.CORAL, Color("#fff3d6"), Color("#86efac"), 26)
		else:
			_dots_at(m, 373.0, top + 388.0)
	elif d.link.ready():
		m._draw_button("vs_go", Rect2(70.0, top + 356.0, 400.0, 62.0), "START", m.CORAL, Color("#fff3d6"), Color("#86efac"), 30)
	else:
		text(m, top + 395.0, "OTHERS TAP: SAME WI-FI, JOIN", 18, DIM)
	m._draw_button("vs_mode", Rect2(70.0, top + 426.0, 400.0, 48.0), "MODE: LAST ONE" if d.want_knockout else "MODE: RACE", DARK, m.SUN, EDGE, 20)

static func _draw_slots(m, code: String, y: float) -> void:
	for i in 4:
		var r := Rect2(94.0 + float(i) * 90.0, y, 80.0, 88.0)
		m.draw_rect(r, Color(0.09, 0.13, 0.2, 1.0))
		m.draw_rect(r, m.SUN if i < code.length() else EDGE, false, 2.5)
		if i < code.length():
			m._say(Vector2(r.position.x, y + 64.0), code[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 52, Color("#fff3d6"))

static func _dots(m, y: float) -> void:
	_dots_at(m, W * 0.5, y)

static func _dots_at(m, x: float, y: float) -> void:
	for i in 3:
		var a := 0.3 + 0.7 * absf(sin(m.wave_time * 2.6 - float(i) * 0.6))
		m.draw_circle(Vector2(x + float(i - 1) * 24.0, y), 6.0, Color(0.4, 0.9, 1.0, a))
