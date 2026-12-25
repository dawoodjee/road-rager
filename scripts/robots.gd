extends RefCounted

# Robots, weapons and traps. Two-player races only have the missile, see duel.gd.
#
# Cleaner robot: sweeps the road, gives up a power-up when you hit it.
# Police robot: keeps ahead of you and shoots. Ram it twice, or hit it with nitro, to take its weapon.
# One weapon at a time, fired with the button beside the nitro.
#
# Everything here rolls its own dice, so robots never change which cars and hazards a race has.

const INK := Color("#1a2340")
const CREAM := Color("#fff3d6")
const CORAL := Color("#ff6b4a")
const SUN := Color("#ffc94d")
const MIST := Color("#a9b8d6")

const WEAPONS := {
	"missile": {"shots": 2, "odds": 45},
	"oil": {"shots": 2, "odds": 21},
	"spikes": {"shots": 2, "odds": 22},
	"drone": {"shots": 1, "odds": 12},
}
const ROBOT_KEYS: Array[String] = ["kind", "x", "y", "target_x", "hp", "t", "hit_cd", "aim", "spin"]
const SHOT_KEYS: Array[String] = ["kind", "x", "y", "vx", "life"]
const TRAP_KEYS: Array[String] = ["kind", "x", "y"]
const DRONE_TIME := 7.0
const POLICE_TIME := 16.0

var m # the game
var dice := RandomNumberGenerator.new()
var robots: Array = []
var shots: Array = [] # missiles, and the bolts of police robots
var traps: Array = [] # what you dropped behind you
var tracers: Array = [] # the gun drone's shots, only to look at
var plan: Array = [] # when robots turn up: [share of the road, kind]
var weapon := ""
var ammo := 0
var drone_time := 0.0
var drone_wait := 0.0
var drone_at := Vector2.ZERO

func _init(game) -> void:
	m = game

func start() -> void:
	dice.seed = hash(m.rng.seed) + 7
	for group: Array in [robots, shots, traps, tracers, plan]:
		group.clear()
	weapon = ""
	ammo = 0
	drone_time = 0.0
	plan_ahead()

# Who turns up on this road, and when.
func plan_ahead() -> void:
	plan.clear()
	# Well before the boss, so that you can meet it armed. The first two levels have only cleaners.
	var marks: Array = [[0.2, "cleaner"], [0.72, "cleaner"]]
	if m.level_rules.is_empty() or (m.leg >= 1 if m.endless else m.level >= 2):
		marks.append([0.45, "police"])
		if m.stage_len > 5600.0:
			marks.append([0.92, "police"])
	for mark: Array in marks:
		plan.append([(float(mark[0]) + dice.randf_range(-0.05, 0.05)) * m.boss_at, mark[1]])
	plan.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))

# ─── RULES ────────────────────────────────────────────────────────────────────

func step(delta: float, dy: float) -> void:
	if m.duel.versus:
		return
	var wb: Rect2 = m._world_bounds()
	if not plan.is_empty() and m.distance / m.stage_len >= float(plan[0][0]):
		var kind := str(plan.pop_front()[1])
		if robots.size() < 2 and not bool(m.boss.get("active", false)):
			spawn(kind)
	for i in range(robots.size() - 1, -1, -1):
		var bot: Dictionary = robots[i]
		_drive(bot, delta)
		_touch(bot)
		if bool(bot.get("gone", false)) or float(bot["y"]) > wb.end.y + 90.0 or float(bot["y"]) < wb.position.y - 160.0:
			robots.remove_at(i)
	for i in range(shots.size() - 1, -1, -1):
		var shot: Dictionary = shots[i]
		if _fly(shot, delta) or float(shot["life"]) <= 0.0 or float(shot["y"]) < wb.position.y - 80.0 or float(shot["y"]) > wb.end.y + 60.0:
			shots.remove_at(i)
	for i in range(traps.size() - 1, -1, -1):
		var trap: Dictionary = traps[i]
		trap["y"] = float(trap["y"]) + dy
		if _spring(trap) or float(trap["y"]) > wb.end.y + 420.0: # cars that you left behind can still meet it
			traps.remove_at(i)
	_run_drone(delta)

# While the race is ending nothing thinks or shoots any more, it only rolls away.
func coast(delta: float, dy: float) -> void:
	shots.clear()
	tracers.clear()
	drone_time = 0.0
	for bot: Dictionary in robots:
		bot["y"] = float(bot["y"]) + (m.speed - 150.0) * m.PX_SPEED * delta
	for trap: Dictionary in traps:
		trap["y"] = float(trap["y"]) + dy

func spawn(kind: String) -> void:
	var wb: Rect2 = m._world_bounds()
	var x: float = m._lane_center(dice.randi_range(0, 3))
	robots.append({"kind": kind, "x": x, "target_x": x, "y": minf(m.SPAWN_TOP_Y * 0.5, wb.position.y - 60.0), "hp": 2 if kind == "police" else 1,
		"t": 0.0, "hit_cd": 0.0, "aim": 0.0, "spin": 0.0, "wait": 0.7, "spd": 118.0})

func _drive(bot: Dictionary, delta: float) -> void:
	bot["t"] = float(bot["t"]) + delta
	bot["hit_cd"] = maxf(0.0, float(bot["hit_cd"]) - delta)
	bot["spin"] = lerpf(float(bot["spin"]), 0.0, minf(1.0, 5.0 * delta))
	var spd := 118.0
	if str(bot["kind"]) == "cleaner":
		_sweep(bot)
	else:
		# It holds its place ahead of you. Drive fast to reel it in, or use nitro to leap at it.
		var gap: float = m.player_y - float(bot["y"])
		var chased: bool = m.speed > float(m._current_car()["max_speed"]) * 0.8
		if gap > 420.0:
			spd = maxf(70.0, m.speed - 170.0)
		elif gap < 70.0 and float(bot["hit_cd"]) > 0.0 or gap < -20.0:
			spd = m.speed + 190.0 # just hit: it leaps ahead for another round
		else:
			spd = m.speed + (-95.0 if m.boosting else (-30.0 if chased else clampf((285.0 - gap) * 0.5, -60.0, 90.0)))
		if float(bot["t"]) > POLICE_TIME:
			spd = m.speed + 170.0
		elif float(bot["t"]) > 0.5 and gap > 110.0 and gap < 560.0:
			_aim(bot, delta)
	bot["spd"] = lerpf(float(bot.get("spd", spd)), spd, minf(1.0, 4.0 * delta))
	bot["y"] = float(bot["y"]) + (m.speed - float(bot["spd"])) * m.PX_SPEED * delta
	bot["x"] = lerpf(float(bot["x"]), float(bot["target_x"]), minf(1.0, 3.4 * delta))
	# They hover, so they rise over a car instead of driving through it.
	var over := false
	for tc: Dictionary in m.traffic:
		if absf(float(tc["x"]) - float(bot["x"])) < 40.0 and absf(float(tc["y"]) - float(bot["y"])) < 66.0:
			over = true
	bot["lift"] = move_toward(float(bot.get("lift", 0.0)), 1.0 if over else 0.0, 5.0 * delta)

# The cleaner picks up what lies on the road.
func _sweep(bot: Dictionary) -> void:
	for i in range(m.hazards.size() - 1, -1, -1):
		var hz: Dictionary = m.hazards[i]
		var ahead := float(bot["y"]) - float(hz["y"])
		if str(hz.get("kind", "")) == "pothole" or ahead < -30.0 or ahead > 420.0:
			continue
		bot["target_x"] = float(hz["x"])
		if ahead < 30.0 and absf(float(hz["x"]) - float(bot["x"])) < 40.0:
			m.hazards.remove_at(i)
		return

# Red eye for over half a second, then a slow bolt straight down its lane.
func _aim(bot: Dictionary, delta: float) -> void:
	if float(bot["aim"]) > 0.0:
		bot["aim"] = float(bot["aim"]) - delta
		if float(bot["aim"]) <= 0.0:
			bot["wait"] = dice.randf_range(1.5, 2.1)
			shots.append({"kind": "bolt", "x": bot["x"], "y": float(bot["y"]) + 26.0, "vx": 0.0, "life": 4.0})
			m.sfx.play("zap")
		return
	bot["target_x"] = m._lane_center(m._nearest_lane(m.player_x))
	bot["wait"] = float(bot.get("wait", 1.5)) - delta
	if float(bot["wait"]) <= 0.0:
		bot["aim"] = 0.65
		bot["target_x"] = bot["x"] # stands still while it aims, so you can step aside

func _touch(bot: Dictionary) -> void:
	if float(bot["hit_cd"]) > 0.0 or absf(float(bot["x"]) - m.player_x) > 34.0 or absf(float(bot["y"]) - m.player_y) > 50.0:
		return
	bot["hit_cd"] = 1.1 if str(bot["kind"]) == "police" else 0.45
	var side := 1.0 if float(bot["x"]) >= m.player_x else -1.0
	if str(bot["kind"]) == "police" and not m.boosting:
		m.player_vx -= side * 120.0
		m._take_damage(0.18)
	bot["target_x"] = m._lane_center(clampi(m._nearest_lane(float(bot["x"])) + int(side), 0, 3))
	bot["spin"] = side * 0.9
	bot["aim"] = 0.0
	hurt(bot, 2 if m.boosting else 1)

func hurt(bot: Dictionary, dmg: int) -> void:
	if bool(bot.get("gone", false)):
		return
	bot["hp"] = int(bot["hp"]) - dmg
	var x := float(bot["x"])
	var y := float(bot["y"])
	m._emit_sparks(x, y, 14, SUN)
	m.sfx.play_shunt()
	Input.vibrate_handheld(40)
	if int(bot["hp"]) > 0:
		m._shed_parts(x, y, MIST, 1)
		return
	bot["gone"] = true
	var police := str(bot["kind"]) == "police"
	m._shed_parts(x, y, Color("#31457f") if police else SUN, 5)
	m._emit_smoke(x, y, 3, 10.0)
	m.shake = maxf(m.shake, 7.0)
	m.sfx.play("robot")
	var pts := 400 if police else 150
	m.score += pts
	m._add_popup(x, y - 40.0, "+%d" % pts, SUN, false)
	# What it carried pops out a little further up the road.
	var kind := "weapon" if police else _treat()
	var pk := {"kind": kind, "x": m._road_clamp(x, 46.0), "y": minf(y, m.player_y) - 230.0, "is_ev": m._is_ev(), "w": 46.0, "h": 52.0, "pulse": 0.0}
	if police:
		pk["item"] = roll_weapon()
	m.pickups.append(pk)

# What you need most, else its flying drone or a nitro bottle.
func _treat() -> String:
	if m.hearts < 3.0:
		return "repair"
	if m.energy < 40.0:
		return "energy"
	return "view" if dice.randf() < 0.45 else "nitro"

func roll_weapon() -> String:
	var n := dice.randi_range(1, 100)
	for id: String in WEAPONS:
		n -= int(WEAPONS[id]["odds"])
		if n <= 0:
			return id
	return "missile"

func take(id: String) -> void:
	weapon = id if WEAPONS.has(id) else "missile"
	ammo = int(WEAPONS[weapon]["shots"])
	m._add_popup(m.player_x, m.player_y - 60.0, {"missile": "MISSILES", "oil": "OIL TRAP", "spikes": "SPIKES", "drone": "GUN DRONE"}[weapon], CREAM, false)

func armed() -> bool:
	return weapon != "" and ammo > 0 and (m.duel.can_fire() if m.duel.versus else true)

func fire() -> void:
	if m.state != m.State.PLAYING or not armed():
		return
	if m.duel.versus:
		m.duel.launch()
	else:
		_use()
	Input.vibrate_handheld(30)
	ammo -= 1
	if ammo <= 0:
		weapon = ""

func _use() -> void:
	match weapon:
		"missile":
			shots.append({"kind": "missile", "x": m.player_x, "y": m.player_y - 44.0, "vx": 0.0, "life": 2.6})
			m.sfx.play("missile")
		"drone":
			drone_time = DRONE_TIME
			drone_wait = 0.5
			drone_at = Vector2(m.player_x, m.player_y + 60.0)
			m.sfx.play_long_view()
		_:
			traps.append({"kind": weapon, "x": m.player_x, "y": m.player_y + 62.0})
			m.sfx.play_oil_slip()

# The boss first, then a police robot, then the nearest car straight ahead. Never an ambulance.
func _target(x: float, y: float, far: float) -> Dictionary:
	if bool(m.boss.get("active", false)) and float(m.boss["y"]) < y + 20.0 and y - float(m.boss["y"]) < far:
		return m.boss
	var best := {}
	var best_cost := INF
	for group: Array in [robots, m.traffic]:
		for one: Dictionary in group:
			var ahead := y - float(one["y"])
			if ahead < 0.0 or ahead > far or bool(one.get("wrecked", false)) or bool(one.get("gone", false)) or m.GameData.spared(one) or str(one.get("kind", "")) == "cleaner":
				continue
			var cost := ahead + absf(float(one["x"]) - x) * 1.6 - (400.0 if one.has("aim") else 0.0)
			if cost < best_cost:
				best_cost = cost
				best = one
	return best

func _strike(one: Dictionary, dmg: int, boss_dmg: float, reason: String) -> void:
	if is_same(one, m.boss):
		m._damage_boss(boss_dmg)
	elif one.has("aim"):
		hurt(one, dmg)
	else:
		one["fsd"] = false
		if dmg > 1:
			var side := 1.0 if dice.randf() < 0.5 else -1.0
			one["vx"] = side * 260.0
			one["spin_vel"] = side * 9.0
			one["shunted_timer"] = 0.5
		m._damage_traffic(one, dmg, reason)

# True when the shot is spent.
func _fly(shot: Dictionary, delta: float) -> bool:
	shot["life"] = float(shot["life"]) - delta
	if str(shot["kind"]) == "bolt":
		shot["y"] = float(shot["y"]) + 430.0 * delta
		if absf(float(shot["x"]) - m.player_x) < 24.0 and absf(float(shot["y"]) - m.player_y) < 38.0:
			m._emit_sparks(float(shot["x"]), float(shot["y"]), 10, CORAL)
			m._take_damage(0.4)
			return true
		return false
	var goal := _target(float(shot["x"]), float(shot["y"]), 900.0)
	if not goal.is_empty():
		shot["vx"] = lerpf(float(shot["vx"]), clampf((float(goal["x"]) - float(shot["x"])) * 9.0, -620.0, 620.0), minf(1.0, 10.0 * delta))
	shot["x"] = float(shot["x"]) + float(shot["vx"]) * delta
	shot["y"] = float(shot["y"]) - 760.0 * delta
	if m.fx_rng.randf() < 0.8:
		m._emit_smoke(float(shot["x"]), float(shot["y"]) + 18.0, 1, 4.0)
	if not goal.is_empty() and absf(float(goal["x"]) - float(shot["x"])) < 30.0 and absf(float(goal["y"]) - float(shot["y"])) < 44.0:
		m._emit_sparks(float(shot["x"]), float(shot["y"]), 20, CORAL)
		m._emit_smoke(float(shot["x"]), float(shot["y"]), 4, 13.0)
		m.sfx.play_crash()
		_strike(goal, 3, 1.0, "MISSILE KO")
		return true
	return false

# True when somebody drove into the trap.
func _spring(trap: Dictionary) -> bool:
	var at := Vector2(float(trap["x"]), float(trap["y"]))
	var oil := str(trap["kind"]) == "oil"
	if bool(m.boss.get("active", false)) and absf(float(m.boss["x"]) - at.x) < 40.0 and absf(float(m.boss["y"]) - at.y) < 40.0:
		m.boss["stun_timer"] = 0.8
		m.boss["vx"] = 380.0 if float(m.boss["x"]) > at.x else -380.0
		m._damage_boss(1.0)
		return true
	for tc: Dictionary in m.traffic:
		if bool(tc["wrecked"]) or m.GameData.spared(tc) or absf(float(tc["x"]) - at.x) > 34.0 or absf(float(tc["y"]) - at.y) > 40.0:
			continue
		var side := 1.0 if float(tc["x"]) > m.W * 0.5 else -1.0
		tc["fsd"] = false
		tc["enraged"] = false
		tc["knocked"] = 1.3
		tc["vx"] = side * (430.0 if oil else 90.0)
		tc["spin_vel"] = side * (9.0 if oil else 3.0)
		tc["shunted_timer"] = 1.1 if oil else 0.4
		tc["spd"] = maxf(70.0, float(tc["spd"]) - 60.0)
		m._damage_traffic(tc, 1 if oil else 2, "OIL KO" if oil else "SPIKE KO")
		return true
	return false

func _run_drone(delta: float) -> void:
	for i in range(tracers.size() - 1, -1, -1):
		tracers[i]["life"] = float(tracers[i]["life"]) - delta
		if float(tracers[i]["life"]) <= 0.0:
			tracers.remove_at(i)
	if drone_time <= 0.0:
		return
	drone_time -= delta
	var home := Vector2(m.player_x + (38.0 if m.player_x < m.W * 0.5 else -38.0), m.player_y - 48.0)
	if drone_time < 0.5:
		home.y -= 900.0
	drone_at = drone_at.lerp(home, minf(1.0, 6.0 * delta))
	drone_wait -= delta
	if drone_wait > 0.0 or drone_time < 0.5:
		return
	var goal := _target(drone_at.x, drone_at.y, 460.0)
	if goal.is_empty():
		return
	drone_wait = 0.55
	tracers.append({"from": drone_at, "to": Vector2(float(goal["x"]), float(goal["y"])), "life": 0.09})
	m._emit_sparks(float(goal["x"]), float(goal["y"]), 5, SUN)
	m.sfx.play("zap")
	_strike(goal, 1, 0.25, "DRONE KO")

# ─── STAYING ALIVE ────────────────────────────────────────────────────────────

func mend(sweep: bool) -> void:
	for pair: Array in [[robots, ROBOT_KEYS], [shots, SHOT_KEYS], [traps, TRAP_KEYS]]:
		var group: Array = pair[0]
		for i in range(group.size() - 1, -1, -1):
			if sweep or not m._whole(group[i]) or not group[i].has_all(pair[1]):
				group.remove_at(i)
	tracers.clear()
	if not is_finite(drone_time + drone_wait + drone_at.x + drone_at.y):
		drone_time = 0.0
		drone_wait = 0.0
		drone_at = Vector2.ZERO
	if not WEAPONS.has(weapon):
		weapon = ""
		ammo = 0

# ─── DRAWING ──────────────────────────────────────────────────────────────────

func center() -> Vector2:
	var n: Vector2 = m._nitro_center()
	return n + Vector2(116.0 if n.x < m.W * 0.5 else -116.0, 6.0)

func button() -> Rect2:
	return Rect2(center() - Vector2(50.0, 50.0), Vector2(100.0, 100.0))

func draw_button() -> void:
	if not armed():
		return
	var c := center()
	m.draw_circle(c + Vector2(0.0, 4.0), 37.0, Color(INK, 0.35))
	m.draw_circle(c, 37.0, CREAM)
	m.draw_circle(c, 33.0, INK)
	draw_icon(weapon, c, 1.0)
	for i in ammo: # one dot for each shot left
		m.draw_circle(c + Vector2((float(i) - float(ammo - 1) * 0.5) * 13.0, 44.0), 4.5, INK)
		m.draw_circle(c + Vector2((float(i) - float(ammo - 1) * 0.5) * 13.0, 44.0), 3.0, SUN)

func draw_icon(id: String, c: Vector2, sc: float) -> void:
	match id:
		"missile":
			_draw_missile(c + Vector2(0.0, 2.0) * sc, 0.0, 1.25 * sc)
		"oil":
			_poly(c, sc, [Vector2(0, -20), Vector2(9, -5), Vector2(13, 6), Vector2(8, 16), Vector2(0, 19), Vector2(-8, 16), Vector2(-13, 6), Vector2(-9, -5)], MIST)
			_poly(c, sc, [Vector2(-7, 5), Vector2(-4, 5), Vector2(-3, 11), Vector2(1, 14), Vector2(-4, 14), Vector2(-7, 10)], CREAM)
		"spikes":
			_draw_spikes(c, sc)
		_:
			draw_drone(c, sc * 0.95, true)

func _poly(c: Vector2, sc: float, pts: Array[Vector2], col: Color) -> void:
	var out := PackedVector2Array()
	for p in pts:
		out.append(c + p * sc)
	m.draw_colored_polygon(out, col)

func _draw_spikes(c: Vector2, sc: float) -> void:
	m.draw_rect(Rect2(c + Vector2(-22, 4) * sc, Vector2(44, 7) * sc), Color("#6d7896"))
	for i in 4:
		var x := -16.5 + 11.0 * float(i)
		_poly(c, sc, [Vector2(x - 5.0, 4.0), Vector2(x, -12.0), Vector2(x + 5.0, 4.0)], CREAM)

func _draw_missile(at: Vector2, lean: float, sc: float) -> void:
	var turn := Transform2D(lean, at)
	var shape := func(pts: Array[Vector2], col: Color) -> void:
		var out := PackedVector2Array()
		for p in pts:
			out.append(turn * (p * sc))
		m.draw_colored_polygon(out, col)
	shape.call([Vector2(-10, 13), Vector2(-4, 3), Vector2(4, 3), Vector2(10, 13)] as Array[Vector2], CORAL)
	shape.call([Vector2(-4, -9), Vector2(4, -9), Vector2(4, 13), Vector2(-4, 13)] as Array[Vector2], CREAM)
	shape.call([Vector2(-4, -9), Vector2(0, -17), Vector2(4, -9)] as Array[Vector2], CORAL)

# A small flying drone. Rotors turn too fast to see: what you see is light sliding over each disc,
# at the same angle on rotors that sit diagonally from each other.
func draw_drone(at: Vector2, sc: float, armed_one: bool) -> void:
	var glint: float = m.wave_time * 1.7
	for i in 4:
		var side := Vector2(-1.0 if i % 2 == 0 else 1.0, -1.0 if i < 2 else 1.0)
		var hub := at + side * Vector2(14.5, 13.0) * sc
		m.draw_line(at, hub, INK, 4.4 * sc)
		m.draw_circle(hub, 10.5 * sc, Color(INK, 0.35))
		m.draw_circle(hub, 9.5 * sc, Color(0.86, 0.93, 1.0, 0.3))
		var a := glint if side.x == side.y else -glint + PI * 0.5
		for half: float in [0.0, PI]:
			var blade := PackedVector2Array([hub])
			for k in 5:
				blade.append(hub + Vector2.from_angle(a + half + (float(k) - 2.0) * 0.13) * 9.5 * sc)
			m.draw_colored_polygon(blade, Color(1.0, 1.0, 1.0, 0.5))
		m.draw_circle(hub, 2.4 * sc, INK)
	m.draw_circle(at, 10.0 * sc, INK)
	m.draw_circle(at, 7.6 * sc, CORAL if armed_one else CREAM)
	m.draw_circle(at + Vector2(0.0, -2.0) * sc, 3.4 * sc, INK)
	m.draw_circle(at + Vector2(-1.0, -3.0) * sc, 1.2 * sc, Color.WHITE)
	if armed_one:
		m.draw_rect(Rect2(at + Vector2(-2.0, -19.0) * sc, Vector2(4.0, 10.0) * sc), INK)

# Under the cars.
func draw_ground() -> void:
	for trap: Dictionary in traps:
		var at := Vector2(float(trap["x"]), float(trap["y"]))
		m._on_bend(at.y)
		if str(trap["kind"]) == "oil":
			for blob: Vector3 in [Vector3(0, 0, 19), Vector3(-15, 7, 12), Vector3(16, -5, 13), Vector3(6, 13, 10)]:
				m.draw_circle(at + Vector2(blob.x, blob.y), blob.z, Color("#0b1020"))
			m.draw_circle(at + Vector2(-5.0, -5.0), 6.0, Color(0.55, 0.6, 0.95, 0.4))
		else:
			_draw_spikes(at, 1.1)

# Above the cars.
func draw_air() -> void:
	for bot: Dictionary in robots:
		m._on_bend(float(bot["y"]))
		_draw_robot(bot)
	for shot: Dictionary in shots:
		var at := Vector2(float(shot["x"]), float(shot["y"]))
		m._on_bend(at.y)
		if str(shot["kind"]) == "missile":
			m.draw_circle(at + Vector2(0.0, 17.0), 6.0, SUN)
			_draw_missile(at, clampf(float(shot["vx"]) / 900.0, -0.6, 0.6), 1.0)
		else:
			m.draw_rect(Rect2(at - Vector2(5.0, 13.0), Vector2(10.0, 26.0)), INK)
			m.draw_rect(Rect2(at - Vector2(3.0, 11.0), Vector2(6.0, 22.0)), CORAL)
			m.draw_rect(Rect2(at - Vector2(1.0, 8.0), Vector2(2.0, 16.0)), CREAM)
	for line: Dictionary in tracers:
		m._off_bend()
		m.draw_polyline(m.bent(PackedVector2Array([line["from"], line["to"]])), Color(SUN, 0.9), 3.0)
	if drone_time > 0.0:
		m._on_bend(drone_at.y)
		m.draw_circle(drone_at + Vector2(12.0, 26.0), 13.0, Color(0, 0, 0, 0.2))
		draw_drone(drone_at, 0.9, true)

func _draw_robot(bot: Dictionary) -> void:
	var lift := float(bot.get("lift", 0.0))
	var at := Vector2(float(bot["x"]), float(bot["y"]) + sin(float(bot["t"]) * 5.0) * 1.5)
	var sc := 1.0 + 0.16 * lift
	m.draw_circle(at + Vector2(5.0, 7.0) * (1.0 + 2.0 * lift), 23.0, Color(0, 0, 0, 0.24))
	var police := str(bot["kind"]) == "police"
	if police and float(bot["aim"]) > 0.0: # a red ring grows while it aims
		m.draw_circle(at, 25.0 + 16.0 * (1.0 - float(bot["aim"]) / 0.65), Color(CORAL, 0.4))
	var paint := Color("#31457f") if police else SUN
	if not police: # two brushes, always turning
		for side: float in [-1.0, 1.0]:
			var hub := at + Vector2(side * 15.0, -17.0) * sc
			for k in 6:
				m.draw_line(hub, hub + Vector2.from_angle(float(bot["t"]) * 9.0 * side + TAU * float(k) / 6.0) * 10.0 * sc, INK, 2.6)
			m.draw_circle(hub, 4.0 * sc, CREAM)
	else:
		for side: float in [-1.0, 1.0]:
			m.draw_rect(Rect2(at + Vector2(side * 21.0 - 4.0, -12.0) * sc, Vector2(8.0, 25.0) * sc), INK)
			m.draw_rect(Rect2(at + Vector2(side * 21.0 - 2.0, -10.0) * sc, Vector2(4.0, 21.0) * sc), MIST)
	m.draw_circle(at, 22.0 * sc, INK)
	m.draw_circle(at, 19.0 * sc, paint)
	m.draw_circle(at, 13.5 * sc, CREAM if police else paint.lightened(0.35))
	# The face looks back at you.
	var look := Vector2(clampf((m.player_x - at.x) * 0.03, -3.0, 3.0), 0.0)
	m.draw_rect(Rect2(at + Vector2(-11.0, -1.0) * sc, Vector2(22.0, 10.0) * sc), INK)
	if police:
		var aiming := float(bot["aim"]) > 0.0
		m.draw_rect(Rect2(at + (Vector2(-3.5, 1.0) + look * 1.6) * sc, Vector2(7.0, 6.0) * sc), CORAL if aiming else Color("#7ce0ff"))
		var red := fmod(float(bot["t"]), 0.5) < 0.25
		m.draw_rect(Rect2(at + Vector2(-8.0, -14.0) * sc, Vector2(8.0, 6.0) * sc), CORAL if red else Color("#6b2a33"))
		m.draw_rect(Rect2(at + Vector2(0.0, -14.0) * sc, Vector2(8.0, 6.0) * sc), Color("#24407f") if red else Color("#4aa3ff"))
	else:
		for side: float in [-1.0, 1.0]:
			m.draw_circle(at + (Vector2(side * 5.0, 4.0) + look) * sc, 2.6 * sc, Color("#a7f3ae"))
