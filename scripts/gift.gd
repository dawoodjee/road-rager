extends RefCounted

# A gift: a link to a wrapped box. Whoever opens it finds Road Rager inside.
# The link and its words never say what it is. Each wrapping has its own page, so a chat shows the box that was picked.

const Share := preload("res://scripts/share.gd")
const Duel := preload("res://scripts/duel.gd")
const WORDS := "A gift for you:"
const NAMES: Array[String] = ["sunset", "sea", "night"] # /gift/sunset and so on, on the website

# paper, paper in the shade, pattern, ribbon, ribbon in the shade
const WRAPS: Array[Array] = [
	[Color("#ff6b4a"), Color("#d94f3a"), Color("#ffc94d"), Color("#fff3d6"), Color("#e3cfa0")], # sunset
	[Color("#1fa79a"), Color("#167d78"), Color("#7fe3d2"), Color("#ffc94d"), Color("#d99a2b")], # sea
	[Color("#2b3566"), Color("#1d2549"), Color("#fff3d6"), Color("#ff6b4a"), Color("#c9463a")], # night
]
const INK := Color("#141b33")
# Little pictures on the paper, 5 by 5: a sun, a wave, a star
const PRINT: Array[Array] = [
	["..#..", ".###.", "#####", ".....", "#####"],
	[".....", ".##..", "#..#.", "....#", "....."],
	["..#..", ".###.", "..#..", ".....", "....."],
]

var m
var open := false
var wrap := 0
var told := "" # what happened, under the button
var more := false # no share sheet here: show other ways
var _hop := 0.0

func _init(main) -> void:
	m = main

func link() -> String:
	return "https://%s/gift/%s" % [Duel.SITE.get_slice("/", 0), NAMES[wrap]]

func show() -> void:
	open = true
	told = ""
	more = false

func close() -> void:
	open = false

# True when the tap was for the gift.
func tap(id: String) -> bool:
	match id:
		"gift_open":
			show()
		"gift_done":
			close()
		"gift_send":
			more = not Share.send(WORDS, link(), "Send a gift")
			told = "LINK COPIED"
			m.save.data["bow"] = true # who gives also gets one
			m.save.save_data()
			m.sfx.play_star()
		"gift_chat":
			Share.whatsapp(WORDS, link())
		"gift_mail":
			Share.email("A gift for you", WORDS, link())
		"gift_1", "gift_2", "gift_3":
			wrap = id.right(1).to_int() - 1
			told = ""
			more = false
			_hop = m.wave_time
			m.sfx.play_tick()
		_:
			return false
	return true

func input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		m._handle_ui_tap(event.position)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE, KEY_P]:
		close()

# ─── DRAWING ──────────────────────────────────────────────────────────────────

# 24 dots wide, 26 high with the bow. at: middle of the bottom edge.
static func draw_box(on: CanvasItem, at: Vector2, px: float, which: int) -> void:
	draw_base(on, at, px, which)
	draw_lid(on, at + Vector2(0.0, -15.0 * px), px, which)

static func _dots(on: CanvasItem, at: Vector2, px: float, x: float, y: float, w: float, h: float, col: Color) -> void:
	on.draw_rect(Rect2(at + Vector2(x, y) * px, Vector2(w, h) * px), col)

static func draw_base(on: CanvasItem, at: Vector2, px: float, which: int) -> void:
	var c: Array = WRAPS[which]
	_dots(on, at, px, -11, -16, 22, 16, INK)
	_dots(on, at, px, -10, -16, 20, 15, c[0])
	for spot: Vector2 in [Vector2(-9, -12), Vector2(4, -12), Vector2(-9, -6), Vector2(4, -6)]:
		for y in 5:
			for x in 5:
				if PRINT[which][y][x] == "#":
					_dots(on, at, px, spot.x + x, spot.y + y, 1, 1, c[2])
	_dots(on, at, px, 9, -16, 1, 15, c[1])
	_dots(on, at, px, -10, -2, 20, 1, c[1])
	_dots(on, at, px, -10, -16, 20, 2, c[1]) # shade under the lid
	_dots(on, at, px, -2, -16, 4, 15, c[3])
	_dots(on, at, px, 1, -16, 1, 15, c[4])

# at: middle of the lid's lower edge
static func draw_lid(on: CanvasItem, at: Vector2, px: float, which: int) -> void:
	var c: Array = WRAPS[which]
	_dots(on, at, px, -12, -6, 24, 6, INK)
	_dots(on, at, px, -11, -5, 22, 4, c[0])
	_dots(on, at, px, -11, -2, 22, 1, c[1])
	_dots(on, at, px, -2, -5, 4, 4, c[3])
	_dots(on, at, px, 1, -5, 1, 4, c[4])
	for s: float in [-1.0, 1.0]: # the bow
		var left := -8.0 if s < 0.0 else 1.0
		_dots(on, at, px, left, -11, 7, 5, INK)
		_dots(on, at, px, left + 1.0, -10, 5, 3, c[3])
		_dots(on, at, px, left + (3.0 if s < 0.0 else 2.0), -9, 2, 1, c[4])
	_dots(on, at, px, -2, -10, 4, 4, INK)
	_dots(on, at, px, -1, -9, 2, 2, c[3])

# On the home screen: a small box that hops now and then.
func draw_button(box: Rect2) -> void:
	m._draw_button("gift_open", box, "", m.INK_SOFT)
	var t := fmod(m.wave_time, 6.0)
	var hop := absf(sin(t * 9.0)) * 5.0 if t < 0.7 else 0.0
	draw_box(m, Vector2(box.get_center().x, box.end.y - 9.0 - hop), 1.75, wrap)

func draw_panel() -> void:
	m.tap_buttons.clear()
	var cy: float = m._vp().y * 0.5
	m.draw_rect(m._full_rect(), Color(m.INK, 0.6))
	m._pixel_box(Rect2(50.0, cy - 300.0, 440.0, 600.0), m.INK, m.CREAM)
	m._say(Vector2(50.0, cy - 236.0), "SEND A GIFT", HORIZONTAL_ALIGNMENT_CENTER, 440.0, 34, m.SUN)
	var since: float = m.wave_time - _hop
	var hop := absf(sin(since * 9.0)) * 10.0 if since >= 0.0 and since < 0.7 else 0.0
	draw_box(m, Vector2(270.0, cy - 42.0 - hop), 6.0, wrap)
	for i in 3:
		var box := Rect2(86.0 + float(i) * 128.0, cy - 12.0, 112.0, 96.0)
		m.tap_buttons["gift_%d" % (i + 1)] = box
		m._pixel_box(box, m.INK_SOFT, m.SUN if i == wrap else m.INK_SOFT)
		draw_box(m, Vector2(box.get_center().x, box.end.y - 13.0), 2.6, i)
	if more:
		m._draw_button("gift_chat", Rect2(86.0, cy + 106.0, 178.0, 76.0), "WHATSAPP", m.TEAL, m.CREAM, m.INK, 20)
		m._draw_button("gift_mail", Rect2(276.0, cy + 106.0, 178.0, 76.0), "EMAIL", m.TEAL, m.CREAM, m.INK, 20)
	else:
		m._draw_button("gift_send", Rect2(86.0, cy + 106.0, 368.0, 76.0), "SHARE THE LINK", m.CORAL, m.CREAM, m.INK, 26)
	m._say(Vector2(50.0, cy + 212.0), told if told != "" else "THEY WON'T KNOW WHAT IT IS", HORIZONTAL_ALIGNMENT_CENTER, 440.0, 16, m.SUN if told != "" else m.MIST)
	m._draw_button("gift_done", Rect2(180.0, cy + 226.0, 180.0, 54.0), "CLOSE", m.INK_SOFT, m.CREAM, m.INK, 18)

# A small bow on the tail of the car, for everyone who opened or gave one.
func draw_bow(x: float, y: float, rot: float, size: float) -> void:
	if not bool(m.save.data["bow"]):
		return
	var at := Vector2(x, y)
	for s: float in [-1.0, 1.0]:
		var side := PackedVector2Array()
		for p: Vector2 in [Vector2(0, 27), Vector2(9.0 * s, 21), Vector2(9.0 * s, 33)]:
			side.append(at + (p * size).rotated(rot))
		m.draw_colored_polygon(side, Color("#ffc94d"))
	m.draw_circle(at + (Vector2(0, 27) * size).rotated(rot), 2.8 * size, Color("#d99a2b"))
