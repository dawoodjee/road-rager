extends RefCounted

# From one land into the next without a cut.
# DRIFT: colours melt into each other over LONG metres, the edge of the old land slides away, and the sea falls back until there is only land.
# TURN-OFF: on the Garden Route a sign hangs over the road. Pass it on the left side and you are on your way to the Kalahari, in the same race.
# Drawing only, apart from the turn-off, which never costs anything.

const LONG := 1000.0 # metres from the first new colour to the last
const TURN := {5: 17} # on this road you can turn off to that one
const TURN_AT := 640.0 # metres, before anything else has happened on this road
const INK := Color("#1a2340")
const CREAM := Color("#fff3d6")
const SUN := Color("#ffc94d")
const KEEP: Array[String] = ["sand", "sand_dune", "sand_wet", "water_shallow", "ocean_mid", "ocean_azure", "ocean_deep", "foam", "road", "road_shoulder", "lane", "palm_leaf", "palm_dark", "palm_trunk"]

var m # the game
var from := "" # the land we are leaving
var at := 0.0 # where it began, in metres
var sign_y := INF
var taken := false
var _mix := {}
var _mix_at := -1.0

func _init(game) -> void:
	m = game

func start() -> void:
	from = ""
	sign_y = INF
	taken = false
	_mix_at = -1.0

# ─── DRIFT ────────────────────────────────────────────────────────────────────

func begin(look: String) -> void:
	from = m.style_mode
	at = m.distance
	m.style_mode = look
	_mix_at = -1.0
	m.sfx.set_tune(m.tune(), 9.0)

func share() -> float:
	if from == "" or not is_finite(at):
		return 1.0
	return smoothstep(0.0, 1.0, (m.distance - at) / LONG)

# 0 beside the sea, 1 with land on both sides.
func inland() -> float:
	var now := float(m._style().get("inland", 0.0))
	if from == "":
		return now
	return lerpf(float(m.GameData.STYLES[from].get("inland", 0.0)), now, share())

# How far the edge of the land has slid off, in pixels. Most of it halfway, when one land takes over from the other.
func slid() -> float:
	if from == "":
		return 0.0
	var s := share()
	return smoothstep(0.0, 1.0, 1.0 - absf(s * 2.0 - 1.0)) * (190.0 + m._ox())

func land() -> String:
	return m.scenery.land(m.GameData.STYLES[from] if from != "" and share() < 0.5 else m._style())

# The land a new bush or animal belongs to: more and more of them are from the new one.
func plants() -> Dictionary:
	return m.GameData.STYLES[from] if from != "" and m.fx_rng.randf() > share() else m._style()

func colours() -> Dictionary:
	var new: Dictionary = m._style()
	if from == "" or m.eras.here != "":
		return new
	var s := share()
	if s >= 1.0:
		from = ""
		return new
	if absf(s - _mix_at) > 0.003 or _mix.is_empty():
		_mix_at = s
		var old: Dictionary = m.GameData.STYLES[from]
		_mix = (old if s < 0.5 else new).duplicate()
		for k in KEEP:
			_mix[k] = (old[k] as Color).lerp(new[k], s)
		_mix["rough"] = lerpf(float(old.get("rough", 1.0)), float(new.get("rough", 1.0)), s)
	return _mix

# ─── TURN-OFF ─────────────────────────────────────────────────────────────────

func offered() -> bool:
	return not m.duel.versus and not m.endless and not m.level_rules.is_empty() and TURN.has(m.level) and m.save.level_open(int(TURN[m.level]))

func step(dy: float) -> void:
	if is_finite(sign_y):
		var before := sign_y
		sign_y += dy
		if before < m.player_y and sign_y >= m.player_y and not taken and offered() and m.player_x < (m.ROAD_LEFT + m.ROAD_RIGHT) * 0.5:
			_take()
		if sign_y > m._world_bounds().end.y + 200.0:
			sign_y = INF
	elif not taken and offered() and m.distance >= TURN_AT and m.distance < TURN_AT + 60.0:
		sign_y = m._world_bounds().position.y - 60.0

# The same race goes on, on another road. Nothing jumps: both roads bend alike up to here.
func _take() -> void:
	taken = true
	m.level = int(TURN[m.level])
	var road: Dictionary = m.GameData.road(m.level)
	m.level_rules = road
	m.level_heat = Vector2(road["heat"][0], road["heat"][1])
	m.stage_len = float(road["length"])
	m.boss_at = 1.0 - clampf(1500.0 / m.stage_len, 0.2, 0.42)
	m.save.data["level"] = m.level
	m.place_from = m.run_time
	m.quarter = int(m.distance / m.stage_len * 4.0)
	m.villains.start()
	m.robots.plan_ahead()
	m.guests.plan_ahead()
	m.sprint.plan_ahead()
	m.signs.plan_ahead()
	m.surprise.plan_ahead()
	m.eras.plan_ahead()
	m.sfx.play_star()

func mend() -> void:
	if is_nan(sign_y):
		sign_y = INF
	if from != "" and (not m.GameData.STYLES.has(from) or not is_finite(at) or at > m.distance + 1.0):
		from = ""

# Two boards over the road, one for each half.
func draw() -> void:
	if not is_finite(sign_y):
		return
	m._on_bend(sign_y)
	var left: float = m.ROAD_LEFT
	var right: float = m.ROAD_RIGHT
	var mid := (left + right) * 0.5
	m.draw_rect(Rect2(left - 6.0, sign_y + 12.0, right - left + 20.0, 26.0), Color(0, 0, 0, 0.16))
	for x: float in [left - 9.0, right + 3.0]:
		m.draw_rect(Rect2(x, sign_y - 32.0, 7.0, 62.0), INK)
	var open := offered() and not taken
	for side in 2:
		var box := Rect2(left + 4.0 if side == 0 else mid + 4.0, sign_y - 34.0, mid - left - 8.0, 48.0)
		var here: bool = (m.player_x < mid) == (side == 0)
		m.draw_rect(box, INK)
		m.draw_rect(box.grow(-3.0), Color("#a5472c") if side == 0 else Color("#1f7a68"))
		if here and open:
			m.draw_rect(box.grow(-3.0), SUN, false, 2.5)
		m._say(Vector2(box.position.x, sign_y - 11.0), "KALAHARI" if side == 0 else "COAST", HORIZONTAL_ALIGNMENT_CENTER, box.size.x + 2.0, 20, CREAM)
		var c := Vector2(box.get_center().x, sign_y + 3.0)
		if side == 0: # two dunes
			m.draw_colored_polygon(PackedVector2Array([c + Vector2(-24, 6), c + Vector2(-9, -5), c + Vector2(6, 6)]), Color("#f0a05a"))
			m.draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 6), c + Vector2(10, -3), c + Vector2(26, 6)]), Color("#ffc27a"))
		else: # two waves
			for k in 2:
				var wave := PackedVector2Array()
				for i in 13:
					wave.append(c + Vector2(-24.0 + 4.0 * float(i), 5.0 * float(k) - 1.0 + sin(float(i) * 1.1 + float(k)) * 2.0))
				m.draw_polyline(wave, Color("#a9ecdf"), 2.2)

# ─── DUST ─────────────────────────────────────────────────────────────────────

# 0 to 1. Only a road with "dust": [from, to] has it.
func dust() -> float:
	var span: Array = m.level_rules.get("dust", [])
	if span.size() < 2 or m.endless or not m.state in [m.State.PLAYING, m.State.PAUSED, m.State.COUNTDOWN, m.State.BOSS_INTRO, m.State.DYING]:
		return 0.0
	var p: float = m.distance / maxf(1.0, m.stage_len)
	return smoothstep(float(span[0]), float(span[0]) + 0.05, p) * (1.0 - smoothstep(float(span[1]) - 0.05, float(span[1]), p))

# A soft veil and long streaks from the side. You can always see the next car.
func draw_dust() -> void:
	var d := dust()
	if d <= 0.01:
		return
	var full: Rect2 = m._full_rect()
	m.draw_rect(full, Color(0.86, 0.5, 0.27, 0.2 * d))
	for k in 5: # big slow billows
		var across := fposmod(m.wave_time * (0.05 + 0.012 * float(k)) + float(k) * 0.37, 1.0)
		var c: Vector2 = Vector2(full.position.x - 260.0 + (full.size.x + 520.0) * across, full.size.y * (0.12 + 0.2 * float(k)) + sin(m.wave_time * 0.4 + float(k)) * 26.0)
		for i in 14: # many thin layers, so that no ring shows
			m.draw_circle(c, 250.0 - 16.0 * float(i), Color(0.93, 0.62, 0.36, 0.011 * d))
	for k in 34:
		var t: float = m.wave_time * (0.75 + 0.35 * fposmod(float(k) * 0.381966, 1.0)) + float(k) * 0.618034
		var turn := floorf(t)
		var y := fposmod(sin(turn * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0) * full.size.y
		var x := full.position.x - 90.0 + (t - turn) * (full.size.x + 180.0)
		m.draw_line(Vector2(x, y), Vector2(x + 58.0, y + 7.0), Color(1.0, 0.84, 0.62, 0.26 * d), 2.0)
