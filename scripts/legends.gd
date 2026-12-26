extends RefCounted

# Two heroes and two villains. guests.gd decides who comes and when; what they do is here.
#
# Captain Pothole flies ahead and fills the holes. Auntie Gravity floats the cars out of your way.
# Anansi, the spider of the Akan stories, strings webs over a lane, then comes down: drive into him to win.
# The Tokoloshe of southern African stories jumps on your roof and pulls the wheel until you swerve it off.
# Villains cost time, never life.

const INK := Color("#1a2340")
const CREAM := Color("#fff3d6")
const CORAL := Color("#ff6b4a")
const SUN := Color("#ffc94d")
const TEAL := Color("#1fb5a8")
const NAMES := {"pothole": ["CAPTAIN POTHOLE", "HE FILLS THEM. FOR FREE."], "gravity": ["AUNTIE GRAVITY", "UP YOU GO, DEAR"],
	"spider": ["ANANSI", "MIND THE WEBS. THEN RAM HIM."], "toko": ["TOKOLOSHE!", "SWERVE TO SHAKE IT OFF"]}
const STAY := {"pothole": 8.0, "gravity": 8.0, "spider": 8.6, "toko": 7.5}
const PRIZE := 1000
const SWERVES := 3

var m # the game
var dice: RandomNumberGenerator # the guests' own
var x := 0.0
var y := 0.0
var step_no := 0
var lane := 0
var webs: Array = [] # {x, y, held, used}
var patches: Array = [] # {x, y}
var floating: Array = [] # {car, up, spin}
var sticky := 0.0
var side := 0.0 # the last way you swerved
var swerves := 0
var beaten := 0 # villains beaten in this race
var gone := 0.0 # how long ago the villain was beaten
var turn := 0.0

func _init(game, own_dice: RandomNumberGenerator) -> void:
	m = game
	dice = own_dice

func clear() -> void:
	webs.clear()
	patches.clear()
	floating.clear()
	sticky = 0.0

func arrive(id: String) -> void:
	step_no = 0
	swerves = 0
	side = 0.0
	gone = 0.0
	x = 270.0
	y = m.player_y - 700.0
	if id == "toko":
		x = m.ROAD_LEFT - 30.0
		y = m.player_y - 200.0
	elif id == "gravity":
		x = m.ROAD_LEFT + 60.0 if m.player_x > 270.0 else m.ROAD_RIGHT - 60.0
	lane = dice.randi_range(0, 3)

# What stays on the road moves with it, whoever is here.
func scroll(delta: float, dy: float) -> void:
	turn += delta
	var low: float = m._world_bounds().end.y + 60.0
	for group: Array in [webs, patches]:
		for i in range(group.size() - 1, -1, -1):
			if float(group[i].get("held", 0.0)) > 0.0:
				group[i]["held"] = float(group[i]["held"]) - delta
				continue
			group[i]["y"] = float(group[i]["y"]) + dy
			if float(group[i]["y"]) > low:
				group.remove_at(i)
	for i in range(floating.size() - 1, -1, -1):
		var one: Dictionary = floating[i]
		one["up"] = float(one["up"]) + delta
		one["y"] = float(one["y"]) - 90.0 * delta * float(one["up"])
		if float(one["up"]) > 2.2:
			floating.remove_at(i)
	if sticky > 0.0:
		sticky = maxf(0.0, sticky - delta)
		m.boosting = false
		m.speed = lerpf(m.speed, minf(m.speed, 120.0), minf(1.0, 7.0 * delta))
	if m.state == m.State.PLAYING:
		for web: Dictionary in webs:
			if not bool(web["used"]) and float(web["held"]) <= 0.0 and absf(float(web["x"]) - m.player_x) < 42.0 and absf(float(web["y"]) - m.player_y) < 40.0:
				web["used"] = true
				sticky = 0.8
				m._add_popup(m.player_x, m.player_y - 70.0, "STICKY!", CREAM, false)
				m.sfx.play_oil_slip()

# True when it is over before its time.
func step(who: String, t: float, delta: float) -> bool:
	if gone > 0.0:
		gone += delta
		y -= 900.0 * delta
		return gone > 0.9
	match who:
		"pothole": _pothole(t, delta)
		"gravity": _gravity(t, delta)
		"spider": _spider(t, delta)
		"toko": _toko(t, delta)
	return false

func _beat(line: String) -> void:
	gone = 0.001
	beaten += 1
	m.score += PRIZE
	m.boost = minf(100.0, m.boost + 40.0)
	m._emit_sparks(x, y, 18, SUN)
	m._add_popup(m.player_x, m.player_y - 80.0, "+%d" % PRIZE, SUN, false)
	m.takedown_banner_text = line
	m.takedown_banner_sub = "+NITRO"
	m.takedown_banner_timer = 1.6
	m.sfx.play_takedown()

func _pothole(t: float, delta: float) -> void:
	var row: float = m.player_y - 290.0 + sin(t * 2.2) * 16.0
	y = lerpf(y, row if t < 7.0 else row - 900.0, minf(1.0, 4.0 * delta))
	if t > 7.0:
		return
	m.hazard_timer = minf(m.hazard_timer, 0.7) # there is always work for him
	var best := {}
	for hz: Dictionary in m.hazards:
		if float(hz["y"]) < y + 40.0 and (best.is_empty() or float(hz["y"]) > float(best["y"])):
			best = hz
	x = move_toward(x, float(best["x"]) if not best.is_empty() else 270.0 + sin(t * 1.3) * 90.0, (1300.0 if not best.is_empty() else 200.0) * delta)
	if t < 0.6:
		return
	for i in range(m.hazards.size() - 1, -1, -1):
		var hz: Dictionary = m.hazards[i]
		if float(hz["y"]) > y - 26.0 and float(hz["y"]) < m.player_y - 60.0 and absf(float(hz["x"]) - x) < 60.0:
			patches.append({"x": float(hz["x"]), "y": float(hz["y"])})
			m.hazards.remove_at(i)
			m.score += 100
			m._emit_smoke(float(hz["x"]), float(hz["y"]), 3, 8.0)
			m._add_popup(float(hz["x"]), float(hz["y"]) - 24.0, "FILLED!", SUN, false)
			m.sfx.play_pickup(false)

func _gravity(t: float, delta: float) -> void:
	y = lerpf(y, m.player_y - 210.0 + sin(t * 2.0) * 14.0 - maxf(0.0, t - 7.2) * 900.0, minf(1.0, 5.0 * delta))
	if t < 5.0:
		m.spawn_timer = minf(m.spawn_timer, 0.5) # there is always someone to lift
	if t < 0.8 or t > 7.2 or t < 0.8 + 0.3 * float(step_no):
		return
	step_no += 1
	var best := -1
	var near := 620.0
	for i in m.traffic.size():
		var tc: Dictionary = m.traffic[i]
		var ahead: float = m.player_y - float(tc["y"])
		if ahead > 50.0 and ahead < near:
			near = ahead
			best = i
	if best >= 0:
		var tc: Dictionary = m.traffic[best]
		m.traffic.remove_at(best)
		floating.append({"x": float(tc["x"]), "y": float(tc["y"]), "up": 0.0, "car": tc, "spin": dice.randf_range(-0.7, 0.7)})
		m.score += 100
		m._add_popup(float(tc["x"]), float(tc["y"]) - 40.0, "WHEEE!", CREAM, true)
		m.sfx.play_long_view()

func _spider(t: float, delta: float) -> void:
	var to_x: float = m._lane_center(lane)
	if t < 5.0: # three webs, one lane at a time, and you see him go there first
		y = lerpf(y, m.player_y - 380.0, minf(1.0, 5.0 * delta))
		if step_no < 3 and t > 1.3 + 1.2 * float(step_no):
			step_no += 1
			webs.append({"x": x, "y": y + 26.0, "held": 0.45, "used": false})
			lane = (lane + dice.randi_range(1, 3)) % 4
	else: # down he comes
		y = lerpf(m.player_y - 380.0, m.player_y + 130.0, clampf((t - 5.0) / 3.3, 0.0, 1.0))
		if step_no < 4: # into another lane than yours: you have to go and get him
			step_no = 4
			var mine := clampi(int((m.player_x - m.ROAD_LEFT) / (m.ROAD_W / 4.0)), 0, 3)
			lane = (mine + 2) % 4
		to_x = m._lane_center(lane) + sin(t * 3.0) * 12.0
		if absf(x - m.player_x) < 42.0 and absf(y - m.player_y) < 54.0:
			_beat("NICE WEB SITE")
			return
	if webs.is_empty() or float(webs[-1]["held"]) <= 0.0:
		x = move_toward(x, to_x, 420.0 * delta)

func _toko(t: float, delta: float) -> void:
	if t < 0.7: # the jump
		x = lerpf(m.ROAD_LEFT - 30.0, m.player_x, t / 0.7)
		y = lerpf(m.player_y - 200.0, m.player_y + 4.0, t / 0.7) - sin(t / 0.7 * PI) * 70.0
		return
	if t > 6.9: # bored
		x += 260.0 * delta
		y += 500.0 * delta
		return
	x = m.player_x + sin(t * 9.0) * 2.0
	y = m.player_y + 4.0
	var pull := sin(t * 1.9) * 800.0
	if m.player_x < m.ROAD_LEFT + 62.0:
		pull = 500.0
	elif m.player_x > m.ROAD_RIGHT - 62.0:
		pull = -500.0
	m.player_vx += pull * delta
	if absf(m.player_vx) > 165.0 and signf(m.player_vx) != side:
		side = signf(m.player_vx)
		swerves += 1
		if swerves > SWERVES: # the first one only sets the way
			_beat("SHAKEN OFF!")

func mend() -> void:
	if is_finite(x + y + sticky + side + gone + turn):
		return
	clear()
	x = 270.0
	y = 0.0
	side = 0.0
	gone = 0.0
	turn = 0.0

# ─── DRAWING ──────────────────────────────────────────────────────────────────

func draw_ground() -> void:
	for one: Dictionary in patches:
		m._on_bend(float(one["y"]))
		m.draw_rect(Rect2(float(one["x"]) - 21.0, float(one["y"]) - 17.0, 42.0, 34.0), Color("#23262f"))
		m.draw_rect(Rect2(float(one["x"]) - 21.0, float(one["y"]) - 17.0, 42.0, 34.0), SUN, false, 2.0)
	for web: Dictionary in webs:
		m._on_bend(float(web["y"]))
		_web(Vector2(float(web["x"]), float(web["y"])), 41.0 * clampf(1.0 - float(web["held"]) / 0.45, 0.2, 1.0), 0.35 if bool(web["used"]) else 0.95)
	m._off_bend()

func _web(at: Vector2, r: float, a: float) -> void:
	var col := Color(CREAM, a)
	for k in 8:
		m.draw_line(at, at + Vector2.from_angle(TAU * float(k) / 8.0) * r, col, 2.0)
	for ring: float in [0.35, 0.65, 0.95]:
		var line := PackedVector2Array()
		for k in 9:
			line.append(at + Vector2.from_angle(TAU * float(k) / 8.0) * r * ring)
		m.draw_polyline(line, col, 2.0)

func draw_air(who: String, t: float) -> void:
	for one: Dictionary in floating:
		var tc: Dictionary = one["car"]
		var up := float(one["up"])
		m._on_bend(float(one["y"]))
		m.draw_rect(Rect2(float(one["x"]) - 14.0 + up * 22.0, float(one["y"]) - 22.0 + up * 34.0, 28.0, 44.0), Color(0, 0, 0, maxf(0.0, 0.22 - up * 0.08)))
		m._draw_car_shape(float(one["x"]), float(one["y"]), float(tc["w"]) * (1.0 + up * 0.22), float(tc["h"]) * (1.0 + up * 0.22), tc["color"], tc["roof"], float(one["spin"]) * up, false, str(tc["team"]) == "EV", str(tc.get("shape", "sedan")))
	m._on_bend(y)
	match who:
		"pothole": _draw_captain(Vector2(x, y))
		"gravity": _draw_auntie(Vector2(x, y))
		"spider": _draw_spider(Vector2(x, y))
		"toko": _draw_toko(Vector2(x, y), t)
	m._off_bend()

func _poly(at: Vector2, pts: Array[Vector2], col: Color) -> void:
	var out := PackedVector2Array()
	for p in pts:
		out.append(at + p)
	m.draw_colored_polygon(out, col)

# A hard hat, a cape and a shovel.
func _draw_captain(at: Vector2) -> void:
	var flap := sin(turn * 12.0) * 4.0
	_poly(at + Vector2(14.0, 26.0), [Vector2(-12, -14), Vector2(12, -14), Vector2(18, 30), Vector2(-18, 30)] as Array[Vector2], Color(0, 0, 0, 0.18))
	m.draw_line(at + Vector2(15.0, 4.0), at + Vector2(15.0, -34.0), INK, 6.0)
	m.draw_line(at + Vector2(15.0, 4.0), at + Vector2(15.0, -30.0), Color("#b98045"), 3.0)
	m.draw_rect(Rect2(at.x + 8.0, at.y - 46.0, 14.0, 14.0), INK)
	m.draw_rect(Rect2(at.x + 10.0, at.y - 44.0, 10.0, 10.0), Color("#aab6c6"))
	_poly(at, [Vector2(-16, -10), Vector2(16, -10), Vector2(24 + flap, 40), Vector2(flap * 0.5, 34), Vector2(-24 + flap, 40)] as Array[Vector2], INK)
	_poly(at, [Vector2(-13, -8), Vector2(13, -8), Vector2(20 + flap, 36), Vector2(flap * 0.5, 30), Vector2(-20 + flap, 36)] as Array[Vector2], CORAL)
	m.draw_rect(Rect2(at.x - 17.0, at.y - 10.0, 34.0, 13.0), INK)
	m.draw_rect(Rect2(at.x - 15.0, at.y - 8.0, 30.0, 9.0), Color("#3f7fd0"))
	m.draw_circle(at - Vector2(0.0, 6.0), 11.0, INK)
	m.draw_circle(at - Vector2(0.0, 6.0), 9.0, SUN)
	m.draw_rect(Rect2(at.x - 2.0, at.y - 15.0, 4.0, 18.0), SUN.darkened(0.2))

# A parasol that turns, a handbag, and slippers.
func _draw_auntie(at: Vector2) -> void:
	m.draw_circle(at + Vector2(16.0, 30.0), 22.0, Color(0, 0, 0, 0.16))
	for k in 3: # she pulls upwards
		var r := fmod(turn * 26.0 + float(k) * 18.0, 54.0)
		m.draw_arc(at, 32.0 + r, 0.0, TAU, 28, Color(0.75, 0.95, 1.0, 0.5 * (1.0 - r / 54.0)), 3.0)
	for side_x: float in [-9.0, 3.0]:
		m.draw_rect(Rect2(at.x + side_x, at.y + 22.0, 7.0, 13.0), INK)
		m.draw_rect(Rect2(at.x + side_x + 1.5, at.y + 24.0, 4.0, 9.0), CORAL)
	m.draw_rect(Rect2(at.x + 22.0, at.y + 6.0, 15.0, 15.0), INK)
	m.draw_rect(Rect2(at.x + 24.0, at.y + 8.0, 11.0, 11.0), SUN)
	m.draw_circle(at, 29.0, INK)
	for k in 8:
		var a := TAU * float(k) / 8.0 + turn * 0.9
		m.draw_colored_polygon(PackedVector2Array([at, at + Vector2.from_angle(a) * 27.0, at + Vector2.from_angle(a + TAU / 16.0) * 27.0, at + Vector2.from_angle(a + TAU / 8.0) * 27.0]), Color("#a03c8e") if k % 2 else CREAM)
	m.draw_circle(at, 4.0, SUN)

# Eight legs, and a cloth in gold, green and red over his back.
func _draw_spider(at: Vector2) -> void:
	m.draw_line(at, Vector2(at.x, m._world_bounds().position.y - 20.0), Color(CREAM, 0.8), 2.0)
	m.draw_circle(at + Vector2(9.0, 14.0), 20.0, Color(0, 0, 0, 0.18))
	for k in 4:
		for s: float in [-1.0, 1.0]:
			var reach := 30.0 + sin(turn * 10.0 + float(k) * 1.7 + s) * 4.0
			var a := (-0.75 + 0.5 * float(k))
			var knee := at + Vector2(s * cos(a) * reach * 0.62, sin(a) * reach * 0.62 - 7.0)
			m.draw_polyline(PackedVector2Array([at, knee, at + Vector2(s * cos(a) * reach * 1.25, sin(a) * reach * 1.25 + 5.0)]), INK, 5.0)
	m.draw_circle(at - Vector2(0.0, 9.0), 18.0, INK)
	m.draw_circle(at - Vector2(0.0, 9.0), 15.0, Color("#5a3a2a"))
	for k in 4:
		m.draw_rect(Rect2(at.x - 10.0, at.y - 20.0 + float(k) * 6.0, 20.0, 5.0), [SUN, Color("#3f9b57"), CORAL, SUN][k])
	m.draw_circle(at + Vector2(0.0, 11.0), 11.5, INK)
	m.draw_circle(at + Vector2(0.0, 11.0), 9.0, Color("#7a5038"))
	for s: float in [-4.0, 4.0]:
		m.draw_circle(at + Vector2(s, 13.0), 3.4, CREAM)
		m.draw_circle(at + Vector2(s, 14.0), 1.6, INK)

# Small, hairy, big ears, holding on with both hands.
func _draw_toko(at: Vector2, t: float) -> void:
	var fur := Color("#6b4630")
	var shiver := sin(t * 30.0) * 1.2 if t > 0.7 else 0.0
	at.x += shiver
	for k in 12:
		var a := TAU * float(k) / 12.0
		m.draw_line(at, at + Vector2.from_angle(a + sin(turn * 8.0 + float(k)) * 0.12) * 18.0, INK, 6.0)
	m.draw_circle(at, 14.5, fur)
	for s: float in [-1.0, 1.0]:
		m.draw_circle(at + Vector2(s * 14.0, -9.0), 7.5, INK)
		m.draw_circle(at + Vector2(s * 14.0, -9.0), 5.0, Color("#c98f66"))
		m.draw_rect(Rect2(at.x + s * 15.0 - 3.0, at.y + 5.0, 7.0, 7.0), INK) # hands
		m.draw_circle(at + Vector2(s * 5.0, -3.0), 4.6, CREAM)
		m.draw_circle(at + Vector2(s * 5.0, -4.0), 2.2, CORAL)
	m.draw_rect(Rect2(at.x - 6.0, at.y + 4.0, 12.0, 5.0), INK)
	for k in 3:
		m.draw_rect(Rect2(at.x - 5.0 + float(k) * 4.0, at.y + 4.0, 2.4, 3.0), CREAM)
