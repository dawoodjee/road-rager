extends RefCounted

# The rival gang, and what they remember.
# EDISUN and RIVET are electric and cannot stand each other. GRANDPA MOTORS cannot stand either. B.Y.E. undercuts them all.
# BLAZE burns, and the UFO is lost.
# After you beat one it stays away while at least four others have had their turn. Then it is back, tougher, and ready for whatever beat it.
# Every one is a joke of our own: no real names, logos or people.

const INK := Color("#1a2340")
const CREAM := Color("#fff3d6")
const CORAL := Color("#ff6b4a")
const SUN := Color("#ffc94d")
const GLASS := Color("#22304f")
const REST := 4 # others that come first
const NITRO := 1
const RAM := 2
const WALL := 3
const ORDER: Array[String] = ["grandpa", "edisun", "ufo", "car", "blaze", "rivet", "bye"]
const PAINTED: Array[String] = ["edisun", "rivet", "grandpa", "bye", "blaze"]

# What they say, and what Jr says back. "again" is by what beat them last time: nitro, ramming, a wall.
const LINES := {
	"car": {"first": [["I OWN THIS ROAD.", "THEN FIX THE POTHOLES."], ["MOVE, LITTLE CAR.", "SAY PLEASE, LARGE CAR."]],
		"again": [["I BOUGHT A BIGGER BUMPER.", "I BOUGHT YOU A CARD."], ["MY SIDES ARE STEEL NOW.", "YOUR SOFT SIDE IS NICER."], ["WALLS FEAR ME NOW.", "WALLS HAVE FEELINGS TOO."]],
		"gloat": ["BACK FOR MORE?", "BACK FOR AN APOLOGY."]},
	"edisun": {"first": [["I AM FULLY SELF DRIVING.", "THEN WHOSE FAULT IS THIS?"], ["RIVET POACHED MY ENGINEERS.", "DID YOU TRY SAYING THANKS?"]],
		"again": [["I ADDED A BIGGER BUMPER.", "I ADDED A CONSCIENCE."], ["SIDE ARMOUR. 99 A MONTH.", "DECENCY IS STILL FREE."], ["I CAN SEE WALLS NOW. BETA.", "TRY SEEING PEOPLE."]],
		"gloat": ["I BEAT YOU WHILE ASLEEP.", "THAT IS WHY I STAY AWAKE."]},
	"rivet": {"first": [["I CAME STRAIGHT FROM CAMP.", "THEN WIPE YOUR FEET."], ["EDISUN COPIED MY TENT.", "SHARE IT. THAT IS CAMPING."]],
		"again": [["I PACKED A STEEL BUMPER.", "I PACKED LUNCH. WANT HALF?"], ["MY DOORS ARE BEAR PROOF.", "I LIKE BEARS. THEY QUEUE."], ["I HUNG TYRES ON MY SIDES.", "RECYCLING. PROUD OF YOU."]],
		"gloat": ["NICE WRECK. LEAVE NO TRACE.", "I CAME BACK TO SWEEP IT UP."]},
	"grandpa": {"first": [["BACK IN MY DAY, ROADS LOST.", "GOOD MORNING, SIR. BELT ON?"], ["BATTERIES ARE FOR TORCHES.", "MANNERS ARE FOR EVERYONE."]],
		"again": [["THIS BUMPER IS FROM 1959.", "SO ARE GOOD MANNERS, SIR."], ["REAL CHROME ON THE SIDES.", "REAL RESPECT. MOVE OVER."], ["I GLUED CUSHIONS ON.", "SAFETY FIRST. WELL DONE."]],
		"gloat": ["I WON WHILE NAPPING.", "ELDERS GO FIRST. ONCE."]},
	"bye": {"first": [["I COST HALF OF EVERYBODY.", "KINDNESS COSTS NOTHING."], ["I CHARGE IN FIVE MINUTES.", "I CALM DOWN IN TWO."]],
		"again": [["NEW BUMPER. SAME LOW PRICE.", "NEW DAY. SAME GOOD ADVICE."], ["DOORS: BUY ONE, GET FOUR.", "I ONLY NEEDED A HELLO."], ["WALLS ARE ON SPECIAL.", "PAY FOR THE LAST ONE."]],
		"gloat": ["BYE. IT IS IN THE NAME.", "HELLO. IT IS GOOD MANNERS."]},
	"blaze": {"first": [["YOUR SOUL WILL BURN.", "THIS IS A NO SMOKING COAST."], ["I RIDE FOR REVENGE.", "I RIDE FOR RUSKS. BE NICE."]],
		"again": [["FIRE WILL NOT STOP ME TWICE.", "SUNSCREEN. NEXT TIME, ASK."], ["MY CHAINS GUARD MY SIDES.", "HUGS WORK BETTER."], ["NO WALL WILL HOLD ME NOW.", "PLEASE WEAR A HELMET."]],
		"gloat": ["I KEPT YOUR HUBCAP.", "THEN YOU OWE ME A VISIT."]},
	"ufo": {"first": [["TAKE ME TO YOUR LEADER.", "TAKE A NUMBER. BE POLITE."], ["WE COME IN PIECES.", "SPELL CHECK. THEN PEACE."]],
		"again": [["OUR SHIELDS EAT NITRO.", "EAT VEGETABLES TOO."], ["OUR SIDES ARE ROUNDER NOW.", "SO IS THE EARTH. SHARE IT."], ["WE STUDIED YOUR WALLS.", "NOW STUDY THE SPEED LIMIT."]],
		"gloat": ["YOU ARE ON OUR FRIDGE.", "CUTE. STILL NO PARKING."]},
}
const MORALS: Array[String] = ["I BRAKE FOR ELEPHANTS. NOT EGOS.", "DRIVE SAFELY. I MEAN IT.", "PLEASE TAKE YOUR LITTER HOME.", "CRIME DOES NOT PAY. I CHECKED.", "SAY HI TO YOUR MOTHER.", "I LEFT A NOTE WITH MY NUMBER."]

var m # the game
var who := "" # chosen for this road
var talk: Array = ["", ""] # theirs, Jr's
var trail: Array = [] # where the burning wheels were: {x, y, life}
var _drop := 0.0

func _init(game) -> void:
	m = game

func start() -> void:
	who = ""
	talk = ["", ""]
	trail.clear()
	_drop = 0.0

# ─── WHAT THEY REMEMBER ───────────────────────────────────────────────────────
# Kept in the save as plain counts: "bosses" met so far, and for each one how often it was beaten, when, by what, and how often it won.

func _count(key: String) -> int:
	return int((m.save.data["villains"] as Dictionary).get(key, 0))

func _put(key: String, value: int) -> void:
	m.save.data["villains"][key] = maxi(0, value)

func beaten(id: String) -> int:
	return _count(id + "_beat")

func rested(id: String) -> bool:
	return beaten(id) == 0 or _count("bosses") - _count(id + "_at") >= REST

# The one that belongs on this road if it has rested, else whoever has been away longest.
func pick(wanted: String) -> String:
	if m.GameData.BOSSES.has(wanted) and rested(wanted):
		return wanted
	var best := ""
	var seen := 0
	for id: String in ORDER:
		var last := _count(id + "_met")
		if rested(id) and (best == "" or last < seen):
			best = id
			seen = last
	return best if best != "" else "car"

# At the start of the announcement.
func announce() -> void:
	who = pick(str(m.level_rules.get("who", "")))
	_put("bosses", _count("bosses") + 1)
	var lines: Dictionary = LINES[who]
	if _count(who + "_won") > 0:
		talk = lines["gloat"]
	elif beaten(who) > 0:
		talk = lines["again"][ready(who) - 1]
	else:
		talk = lines["first"][_count(who + "_met") % (lines["first"] as Array).size()] if _count(who + "_met") < 1000 else lines["first"][0]
	_put(who + "_won", 0)
	_put(who + "_met", _count("bosses"))

func ready(id: String) -> int: # for what it has prepared: 0 nothing yet
	return clampi(_count(id + "_by"), NITRO, WALL) if beaten(id) > 0 else 0

func extra_life(id: String) -> float:
	return 0.0 if beaten(id) == 0 else (1.0 if beaten(id) < 3 else 2.0)

func fell(id: String, how: int) -> void:
	_put(id + "_beat", mini(beaten(id) + 1, 99))
	_put(id + "_at", _count("bosses"))
	_put(id + "_by", how)

# You were stopped while one was still driving.
func won(id: String) -> void:
	_put(id + "_won", 1)

func moral() -> String:
	return MORALS[m.fx_rng.randi_range(0, MORALS.size() - 1)]

# ─── HOW THEY DRIVE ───────────────────────────────────────────────────────────

func step(delta: float, dy: float) -> void:
	for i in range(trail.size() - 1, -1, -1):
		var bit: Dictionary = trail[i]
		bit["y"] = float(bit["y"]) + dy
		bit["life"] = float(bit["life"]) - delta
		if not float(bit["life"]) > 0.0:
			trail.remove_at(i)
	if bool(m.boss.get("active", false)) and str(m.boss.get("who", "")) == "blaze":
		trail.append({"x": float(m.boss["x"]), "y": float(m.boss["y"]) + float(m.boss["h"]) * 0.42, "life": 0.75})
	if trail.size() > 90:
		trail = trail.slice(-90)

# Extra tricks beside the usual ramming. True while the trick decides where the car goes.
func trick(delta: float, anger: float) -> bool:
	var b: Dictionary = m.boss
	match str(b.get("who", "car")):
		"rivet": # its luggage was never tied down
			_leave(delta, "debris", 2.6, 2)
		"grandpa": # leaks, and smokes
			_leave(delta, "oil", 3.2, 2)
			if m.fx_rng.randf() < 0.3:
				m._emit_smoke(float(b["x"]) + 16.0, float(b["y"]) + float(b["h"]) * 0.5, 1, 9.0)
		"bye": # once, half beaten, it runs ahead for a fresh battery. Hit it and there is none.
			if not b.has("swap") and anger >= 0.5:
				b["swap"] = 2.6
				b["swap_hp"] = float(b["hp"])
				m._add_popup(float(b["x"]), float(b["y"]) - 60.0, "BATTERY SWAP!", SUN, false)
				m.sfx.play_long_view()
			if float(b.get("swap", 0.0)) > 0.0:
				b["swap"] = float(b["swap"]) - delta
				if float(b["hp"]) < float(b["swap_hp"]):
					b["swap"] = 0.0
					return false
				b["y"] = lerpf(float(b["y"]), m.player_y - 230.0, minf(1.0, 3.0 * delta))
				b["vx"] = 0.0
				b["spin"] = 0.0
				b["telegraph"] = 0.0
				b["lunge_timer"] = 0.0
				if float(b["swap"]) <= 0.0:
					b["hp"] = minf(float(b["max_hp"]), float(b["hp"]) + 1.0)
					m._add_popup(float(b["x"]), float(b["y"]) - 60.0, "+1", Color("#5fd068"), false)
				return true
	return false

# Edisun trusts its autopilot: once it goes, it goes all the way, mostly into the wall.
func lunge_time(id: String) -> float:
	return 0.7 if id == "edisun" else 0.36

func _leave(delta: float, kind: String, every: float, most: int) -> void:
	_drop -= delta
	if _drop > 0.0 or float(m.boss["y"]) > m.player_y - 40.0:
		return
	_drop = every
	var lying := 0
	for hz: Dictionary in m.hazards:
		lying += 1 if hz.has("boss") else 0
	if lying < most and m.hazards.size() < 7:
		m.hazards.append({"kind": kind, "x": float(m.boss["x"]), "y": float(m.boss["y"]) + float(m.boss["h"]) * 0.5, "r": 24.0 if kind == "oil" else 19.0, "seed": m.fx_rng.randf_range(0.0, TAU), "boss": true})

func mend() -> void:
	for i in range(trail.size() - 1, -1, -1):
		if typeof(trail[i]) != TYPE_DICTIONARY or not trail[i].has_all(["x", "y", "life"]) or not is_finite(float(trail[i]["x"]) + float(trail[i]["y"]) + float(trail[i]["life"])):
			trail.remove_at(i)
	if not is_finite(_drop):
		_drop = 0.0
	if who != "" and not LINES.has(who):
		who = ""

# ─── DRAWING ──────────────────────────────────────────────────────────────────

# Two burning lines on the road, wide and bright near the wheel, thin and dark at the end.
func draw_ground() -> void:
	if trail.size() < 3:
		return
	for pass_i in 3:
		var wide: float = [15.0, 9.0, 4.0][pass_i]
		var col: Color = [Color("#d8343f"), Color("#ff8a3d"), Color("#ffe49a")][pass_i]
		for i in trail.size() - 1:
			var a: Dictionary = trail[i]
			var b: Dictionary = trail[i + 1]
			var life := clampf(float(a["life"]) / 0.75, 0.0, 1.0)
			if life < 0.12 + 0.2 * float(pass_i):
				continue
			var lick := sin(m.wave_time * 21.0 + float(i) * 0.9) * 3.0 * life
			var from := Vector2(float(a["x"]) + m.bend_at(float(a["y"])) + lick, float(a["y"]))
			var to := Vector2(float(b["x"]) + m.bend_at(float(b["y"])) + lick, float(b["y"]))
			m.draw_line(from, to + (to - from) * 0.3, Color(col, 0.35 + 0.5 * life), wide * life + 1.0)

# Around the middle of the car, nose up. The caller has set the place and the turn.
func paint(id: String, hw: float, hh: float, alive: bool) -> void:
	match id:
		"edisun": _edisun(hw, hh, alive)
		"rivet": _rivet(hw, hh, alive)
		"grandpa": _grandpa(hw, hh, alive)
		"bye": _bye(hw, hh, alive)
		"blaze": _blaze(hw, hh, alive)

# What it brought against you, over the car.
func armour(hw: float, hh: float, what: int) -> void:
	match what:
		NITRO: # a bumper like a road barrier
			m.draw_rect(Rect2(-hw - 5.0, hh - 5.0, hw * 2.0 + 10.0, 11.0), INK)
			for i in 6:
				m.draw_rect(Rect2(-hw - 3.0 + float(i) * (hw * 2.0 + 6.0) / 6.0, hh - 3.0, (hw * 2.0 + 6.0) / 6.0, 7.0), SUN if i % 2 == 0 else INK)
		RAM: # steel plates along the doors
			for side: float in [-1.0, 1.0]:
				var x := side * (hw + 2.0) - 4.0
				m.draw_rect(Rect2(x, -hh * 0.55, 8.0, hh * 1.15), INK)
				m.draw_rect(Rect2(x + 1.5, -hh * 0.55 + 1.5, 5.0, hh * 1.15 - 3.0), Color("#aab6c6"))
				for k in 4:
					m.draw_circle(Vector2(x + 4.0, -hh * 0.42 + float(k) * hh * 0.29), 1.3, INK)
		WALL: # old tyres, like a harbour wall
			for side: float in [-1.0, 1.0]:
				for k in 3:
					var c := Vector2(side * (hw + 2.0), -hh * 0.5 + float(k) * hh * 0.5)
					m.draw_circle(c, 8.0, INK)
					m.draw_circle(c, 6.5, Color("#39435a"))
					m.draw_circle(c, 3.0, INK)

func _body(points: Array[Vector2], hw: float, hh: float, col: Color, edge := 2.4) -> void:
	var out := PackedVector2Array()
	for p in points:
		out.append(p * Vector2(hw, hh))
	m.draw_colored_polygon(out, col)
	out.append(out[0])
	if edge > 0.0:
		m.draw_polyline(out, INK, edge)

func _wheels(hw: float, hh: float, wide := 7.0, long := 17.0) -> void:
	for y: float in [-hh * 0.62, hh * 0.38]:
		for side: float in [-1.0, 1.0]:
			m.draw_rect(Rect2(side * hw - wide * 0.5, y, wide, long), Color("#10151f"))

func _tail(hw: float, hh: float, alive: bool, full := false) -> void:
	var red := Color("#ff3b30") if alive else Color("#5c1616")
	if full:
		m.draw_rect(Rect2(-hw * 0.82, hh - 5.0, hw * 1.64, 3.0), red)
	else:
		m.draw_rect(Rect2(-hw * 0.86, hh - 6.0, hw * 0.42, 4.0), red)
		m.draw_rect(Rect2(hw * 0.44, hh - 6.0, hw * 0.42, 4.0), red)

# Smooth as soap, all glass on top, a light bulb for a badge.
func _edisun(hw: float, hh: float, alive: bool) -> void:
	var paint_ := Color("#eef2f6") if alive else Color("#5a6474")
	m.draw_rect(Rect2(-hw + 6.0, -hh + 9.0, hw * 2.0, hh * 2.0), Color(0, 0, 0, 0.24))
	_wheels(hw, hh, 6.0)
	_body([Vector2(-0.62, -1), Vector2(0.62, -1), Vector2(0.95, -0.8), Vector2(1, -0.2), Vector2(0.94, 0.8), Vector2(0.7, 1), Vector2(-0.7, 1), Vector2(-0.94, 0.8), Vector2(-1, -0.2), Vector2(-0.95, -0.8)], hw, hh, paint_)
	_body([Vector2(-0.6, -0.42), Vector2(0.6, -0.42), Vector2(0.78, -0.18), Vector2(0.72, 0.56), Vector2(0.5, 0.74), Vector2(-0.5, 0.74), Vector2(-0.72, 0.56), Vector2(-0.78, -0.18)], hw, hh, GLASS, 1.4)
	_body([Vector2(-0.5, -0.36), Vector2(-0.1, -0.36), Vector2(-0.4, 0.6), Vector2(-0.62, 0.5)], hw, hh, Color(1, 1, 1, 0.16), 0.0)
	m.draw_line(Vector2(-hw * 0.74, hh * 0.12), Vector2(hw * 0.74, hh * 0.12), Color(paint_, 0.5), 1.4)
	m.draw_circle(Vector2(0.0, -hh * 0.66), hw * 0.26, INK) # the bulb
	m.draw_circle(Vector2(0.0, -hh * 0.68), hw * 0.19, SUN if alive else Color("#46527a"))
	m.draw_rect(Rect2(-hw * 0.1, -hh * 0.62, hw * 0.2, hh * 0.09), Color("#aab6c6"))
	m.draw_rect(Rect2(-hw * 0.8, -hh + 3.0, hw * 1.6, 3.0), Color("#c9f3ff") if alive else GLASS)
	_tail(hw, hh, alive, true)

# An electric truck that has never seen a car park: two tall eyes, bolts all round, a tent in the back.
func _rivet(hw: float, hh: float, alive: bool) -> void:
	var paint_ := Color("#3f7d5a") if alive else Color("#3b4a48")
	m.draw_rect(Rect2(-hw + 7.0, -hh + 10.0, hw * 2.0, hh * 2.0), Color(0, 0, 0, 0.24))
	_wheels(hw, hh, 9.0, 21.0)
	_body([Vector2(-0.86, -1), Vector2(0.86, -1), Vector2(1, -0.88), Vector2(1, 0.96), Vector2(0.94, 1), Vector2(-0.94, 1), Vector2(-1, 0.96), Vector2(-1, -0.88)], hw, hh, paint_)
	m.draw_rect(Rect2(-hw * 0.8, -hh * 0.56, hw * 1.6, hh * 0.72), paint_.lightened(0.14))
	m.draw_rect(Rect2(-hw * 0.8, -hh * 0.56, hw * 1.6, hh * 0.24), GLASS)
	m.draw_rect(Rect2(-hw * 0.7, -hh * 0.22, hw * 1.4, hh * 0.26), GLASS.lightened(0.08))
	m.draw_rect(Rect2(-hw * 0.84, hh * 0.24, hw * 1.68, hh * 0.68), INK) # the bed
	_body([Vector2(-0.72, 0.84), Vector2(-0.72, 0.32), Vector2(0, 0.26), Vector2(0, 0.88)], hw, hh, Color("#ff9d45") if alive else Color("#6b5648"), 0.0)
	_body([Vector2(0.72, 0.84), Vector2(0.72, 0.32), Vector2(0, 0.26), Vector2(0, 0.88)], hw, hh, Color("#e2782b") if alive else Color("#57463c"), 0.0)
	for k in 5: # rivets
		for side: float in [-0.9, 0.9]:
			m.draw_circle(Vector2(side * hw, hh * (-0.7 + 0.36 * float(k))), 1.7, Color("#dfe6ee"))
	var light := Color("#fff6cf") if alive else GLASS
	m.draw_rect(Rect2(-hw * 0.5, -hh + 4.0, hw, 3.0), light)
	for side: float in [-1.0, 1.0]:
		var c := Vector2(side * hw * 0.68, -hh + 8.0)
		for r: float in [5.6, 3.8]:
			var col := INK if r > 5.0 else light
			m.draw_circle(c + Vector2(0.0, -3.5), r, col)
			m.draw_circle(c + Vector2(0.0, 3.5), r, col)
			m.draw_rect(Rect2(c.x - r, c.y - 3.5, r * 2.0, 7.0), col)
	_tail(hw, hh, alive, true)

# Twice as long as it needs to be. Fins, chrome, a scoop, and a hat on the back shelf.
func _grandpa(hw: float, hh: float, alive: bool) -> void:
	var paint_ := Color("#9c2f3b") if alive else Color("#4a3438")
	var chrome := Color("#dfe6ee") if alive else Color("#77808e")
	m.draw_rect(Rect2(-hw + 7.0, -hh + 10.0, hw * 2.0, hh * 2.0), Color(0, 0, 0, 0.24))
	_wheels(hw, hh, 7.0, 19.0)
	_body([Vector2(-0.88, -0.96), Vector2(0.88, -0.96), Vector2(0.98, -0.8), Vector2(0.92, 0.1), Vector2(1, 1.06), Vector2(0.78, 0.9), Vector2(-0.78, 0.9), Vector2(-1, 1.06), Vector2(-0.92, 0.1), Vector2(-0.98, -0.8)], hw, hh, paint_)
	for side: float in [-1.0, 1.0]: # chrome strip to the tip of each fin
		m.draw_line(Vector2(side * hw * 0.84, -hh * 0.6), Vector2(side * hw * 0.9, hh * 0.94), chrome, 2.4)
	m.draw_rect(Rect2(-hw * 0.74, -hh * 0.16, hw * 1.48, hh * 0.72), CREAM if alive else Color("#7d7a74"))
	m.draw_rect(Rect2(-hw * 0.7, -hh * 0.2, hw * 1.4, hh * 0.17), GLASS)
	m.draw_rect(Rect2(-hw * 0.7, hh * 0.44, hw * 1.4, hh * 0.15), GLASS)
	m.draw_circle(Vector2(hw * 0.3, hh * 0.515), 5.5, Color("#8a5a3c")) # the hat
	m.draw_circle(Vector2(hw * 0.3, hh * 0.515), 3.0, Color("#5f3b27"))
	m.draw_rect(Rect2(-hw * 0.3, -hh * 0.72, hw * 0.6, hh * 0.36), INK) # the engine does not fit
	m.draw_rect(Rect2(-hw * 0.22, -hh * 0.69, hw * 0.44, hh * 0.3), chrome)
	for k in 4:
		for side: float in [-1.0, 1.0]:
			m.draw_circle(Vector2(side * hw * 0.12, -hh * 0.64 + float(k) * hh * 0.066), 2.0, INK)
	m.draw_rect(Rect2(-hw, -hh - 2.0, hw * 2.0, 8.0), INK)
	m.draw_rect(Rect2(-hw + 1.5, -hh - 0.5, hw * 2.0 - 3.0, 5.0), chrome)
	for side: float in [-0.72, 0.72]:
		m.draw_circle(Vector2(side * hw, -hh + 6.0), 5.0, INK)
		m.draw_circle(Vector2(side * hw, -hh + 6.0), 3.6, Color("#fff0b0") if alive else GLASS)
		m.draw_circle(Vector2(side * hw * 1.25, hh * 0.93), 3.4, Color("#ff3b30") if alive else Color("#5c1616"))
	m.draw_rect(Rect2(-hw * 0.8, hh * 0.86, hw * 1.6, 5.0), chrome)

# Cheap, quick, and still wearing its price tag.
func _bye(hw: float, hh: float, alive: bool) -> void:
	var paint_ := Color("#2f7fd0") if alive else Color("#35465c")
	m.draw_rect(Rect2(-hw + 6.0, -hh + 9.0, hw * 2.0, hh * 2.0), Color(0, 0, 0, 0.24))
	_wheels(hw, hh, 6.0)
	_body([Vector2(-0.5, -1), Vector2(0.5, -1), Vector2(0.96, -0.72), Vector2(0.9, 0), Vector2(1, 0.6), Vector2(0.82, 1), Vector2(-0.82, 1), Vector2(-1, 0.6), Vector2(-0.9, 0), Vector2(-0.96, -0.72)], hw, hh, paint_)
	_body([Vector2(-0.62, -0.4), Vector2(0.62, -0.4), Vector2(0.7, 0.6), Vector2(-0.7, 0.6)], hw, hh, GLASS, 1.4)
	for side: float in [-1.0, 1.0]: # whiskers
		m.draw_polyline(PackedVector2Array([Vector2(side * hw * 0.12, -hh * 0.92), Vector2(side * hw * 0.55, -hh * 0.8), Vector2(side * hw * 0.84, -hh * 0.52)]), Color("#dfe6ee"), 3.0)
		m.draw_line(Vector2(side * hw * 0.3, -hh * 0.93), Vector2(side * hw * 0.8, -hh * 0.74), Color("#c9f3ff") if alive else GLASS, 3.0)
	m.draw_circle(Vector2(0.0, hh * 0.12), hw * 0.54, INK)
	m.draw_circle(Vector2(0.0, hh * 0.12), hw * 0.47, CORAL if alive else Color("#6b4640"))
	for d: Vector2 in [Vector2(-0.2, -0.17), Vector2(0.2, 0.17)]: # a big percent sign
		m.draw_circle(Vector2(0.0, hh * 0.12) + d * hw, hw * 0.12, CREAM)
	m.draw_line(Vector2(hw * 0.22, hh * 0.12 - hw * 0.26), Vector2(-hw * 0.22, hh * 0.12 + hw * 0.26), CREAM, 2.6)
	_tail(hw, hh, alive, true)

# A rider made of bone and leather on a long, low bike. The skull looks up at you.
func _blaze(hw: float, hh: float, alive: bool) -> void:
	var t: float = m.wave_time
	var steel := Color("#8b96a8") if alive else Color("#4a5262")
	m.draw_rect(Rect2(-6.0, -hh + 8.0, 22.0, hh * 1.9), Color(0, 0, 0, 0.22))
	for y: float in [-hh + 9.0, hh - 14.0]: # wheels
		if alive:
			m._draw_flames(Vector2(0.0, y + 13.0), 11.0, y)
		m.draw_rect(Rect2(-5.0, y - 11.0, 10.0, 24.0), INK)
		m.draw_rect(Rect2(-2.0, y - 8.0, 4.0, 18.0), Color("#ff8a3d") if alive else Color("#39435a"))
	for x: float in [-3.5, 3.5]: # a long fork
		m.draw_line(Vector2(x, -hh + 12.0), Vector2(x * 1.7, -hh * 0.34), steel, 3.0)
	m.draw_polyline(PackedVector2Array([Vector2(-hw - 2.0, -hh * 0.2), Vector2(-hw * 0.7, -hh * 0.42), Vector2(hw * 0.7, -hh * 0.42), Vector2(hw + 2.0, -hh * 0.2)]), INK, 6.0)
	m.draw_polyline(PackedVector2Array([Vector2(-hw - 1.0, -hh * 0.21), Vector2(-hw * 0.7, -hh * 0.42), Vector2(hw * 0.7, -hh * 0.42), Vector2(hw + 1.0, -hh * 0.21)]), steel, 3.0)
	_body([Vector2(-0.34, -0.36), Vector2(0.34, -0.36), Vector2(0.46, 0.5), Vector2(-0.46, 0.5)], hw, hh, Color("#2a2f3d")) # tank and seat
	for side: float in [-1.0, 1.0]: # exhausts, legs, arms
		m.draw_line(Vector2(side * hw * 0.55, hh * 0.2), Vector2(side * hw * 0.7, hh * 0.86), steel, 4.0)
		m.draw_line(Vector2(side * hw * 0.35, hh * 0.36), Vector2(side * hw * 0.82, hh * 0.02), INK, 9.0)
		m.draw_polyline(PackedVector2Array([Vector2(side * hw * 0.6, hh * 0.16), Vector2(side * hw * 1.05, -hh * 0.04), Vector2(side * hw * 0.92, -hh * 0.25)]), INK, 8.0)
		for k in 3: # finger bones
			m.draw_line(Vector2(side * (hw * 0.8 + float(k) * 2.4), -hh * 0.22), Vector2(side * (hw * 0.8 + float(k) * 2.4), -hh * 0.3), CREAM, 1.6)
	_body([Vector2(-0.72, 0.06), Vector2(0.72, 0.06), Vector2(0.6, 0.52), Vector2(-0.6, 0.52)], hw, hh, Color("#171c2b")) # leather jacket
	for side: float in [-1.0, 1.0]:
		for k in 3: # spikes on the shoulders
			var at := Vector2(side * hw * (0.4 + 0.18 * float(k)), hh * 0.08)
			m.draw_colored_polygon(PackedVector2Array([at + Vector2(-2.2, 1.0), at + Vector2(2.2, 1.0), at + Vector2(side * 1.5, -5.0)]), steel)
	m.draw_line(Vector2(-hw * 0.6, hh * 0.14), Vector2(hw * 0.5, hh * 0.46), steel, 2.4) # the chain
	var c := Vector2(0.0, hh * 0.08)
	var s := hw / 17.0
	if alive: # fire for hair, blown back
		for k in 7:
			var a := (float(k) - 3.0) * 0.36
			var long := (25.0 + 8.0 * sin(t * 14.0 + float(k) * 1.9) - absf(float(k) - 3.0) * 3.0) * s
			var root := c + Vector2(sin(a) * 10.0, 2.0) * s
			var tip := root + Vector2(sin(a) * 0.7 + sin(t * 9.0 + float(k)) * 0.16, 1.0) * long
			var across := Vector2(4.6, 0.0) * s
			m.draw_colored_polygon(PackedVector2Array([root - across, root + across, tip]), Color("#ff6b35") if k % 2 else Color("#d8343f"))
			m.draw_colored_polygon(PackedVector2Array([root - across * 0.5, root + across * 0.5, root.lerp(tip, 0.6)]), SUN)
	var bone := Color("#f7ecd0") if alive else Color("#8d897e")
	m.draw_circle(c, 11.6 * s, INK)
	m.draw_rect(Rect2(c + Vector2(-7.4, 5.0) * s, Vector2(14.8, 10.6) * s), INK)
	m.draw_circle(c, 10.0 * s, bone)
	m.draw_rect(Rect2(c + Vector2(-5.8, 5.0) * s, Vector2(11.6, 9.0) * s), bone)
	m.draw_circle(c + Vector2(-3.0, -5.0) * s, 2.4 * s, Color(1, 1, 1, 0.5))
	for side: float in [-1.0, 1.0]: # sockets, angry, with an ember in each
		m.draw_colored_polygon(PackedVector2Array([c + Vector2(side * 1.4, 0.6) * s, c + Vector2(side * 7.8, -2.8) * s, c + Vector2(side * 7.4, 3.6) * s, c + Vector2(side * 3.0, 4.6) * s]), INK)
		if alive:
			m.draw_circle(c + Vector2(side * 5.0, 1.6) * s, (1.5 + 0.35 * sin(t * 11.0)) * s, CORAL)
		m.draw_line(c + Vector2(side * 8.6, 4.0) * s, c + Vector2(side * 5.6, 7.4) * s, bone.darkened(0.3), 1.6 * s)
	m.draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, 4.0) * s, c + Vector2(1.7, 7.4) * s, c + Vector2(-1.7, 7.4) * s]), INK)
	m.draw_line(c + Vector2(-5.0, 10.6) * s, c + Vector2(5.0, 10.6) * s, INK, 1.3 * s)
	for k in 5: # teeth
		m.draw_line(c + Vector2(-4.0 + 2.0 * float(k), 8.8) * s, c + Vector2(-4.0 + 2.0 * float(k), 12.4) * s, INK, 0.9 * s)
