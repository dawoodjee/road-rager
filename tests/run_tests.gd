extends SceneTree
# Usage: tests/run_all.sh   (or: SUITE=rules godot --headless --path . -s tests/run_tests.gd)
# Suites: save, rules, layout, abuse, bot, human, duel, junk, wire, balance, sound, memory, solid, levels, break, audience. SHARD picks the seeds or the car.

const Audience := preload("res://scripts/audience.gd")
const GD := preload("res://scripts/game_data.gd")
const Updates := preload("res://scripts/updates.gd")
const Main := preload("res://scenes/Main.tscn")
const SaveManager := preload("res://scripts/save_manager.gd")
const FakeLink := preload("res://tests/fake_link.gd")
const FakePack := preload("res://tests/fake_pack.gd")
const DT := 1.0 / 60.0

const NOWHERE := "ws://127.0.0.1:9"

var fails := 0
var checks := 0
var suite := ""
var shard := 0

func _initialize() -> void:
	suite = OS.get_environment("SUITE")
	shard = int(OS.get_environment("SHARD"))
	load("res://scripts/duel.gd").lan_targets.assign(["127.0.0.1:9"])
	OS.set_environment("RR_RELAY", NOWHERE) # tests never call the real server
	await process_frame
	match suite:
		"save": test_save()
		"rules": test_rules()
		"layout": await test_layout()
		"abuse": test_abuse()
		"bot": test_bot()
		"human": test_human()
		"pack": test_pack()
		"packwire": await test_packwire()
		"duel": test_duel()
		"junk": test_junk()
		"wire": await test_wire()
		"balance": test_balance()
		"sound": await test_sound()
		"memory": await test_memory()
		"solid": test_solid()
		"levels": test_levels()
		"break": await test_break()
		"audience": test_audience()
		"endless": test_endless()
		"knockout": test_knockout()
		"bosses": test_bosses()
		"villains": test_villains()
		"rage": test_rage()
		"surprise": test_surprise()
		"missile": test_missile()
		"verge": test_verge()
		"guests": test_guests()
		"goals": test_goals()
		"scenes": await test_scenes()
		"sprint": test_sprint()
		"folk": test_folk()
		"legends": test_legends()
		"trips": test_trips()
		"seasons": test_seasons()
		"account": await test_account()
		"signs": await test_signs()
		"eras": test_eras()
		"gift": await test_gift()
		_: ok(false, "unknown suite '%s'" % suite)
	print("RESULT %s/%d: %d checks, %d failed" % [suite, shard, checks, fails])
	quit(1 if fails > 0 else 0)

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL  ", what)

func game(run_seed := 1, car := "volt_hatch") -> Node:
	var m := Main.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.sfx.enabled = false
	m.car_id = car
	m._start_run(run_seed, true)
	return m

func done(m: Node) -> void:
	root.remove_child(m)
	m.free()

func steps(m: Node, seconds: float) -> void:
	for i in int(seconds / DT):
		m._process(DT)

func touch(m: Node, down: bool, pos: Vector2, index := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.pressed = down
	e.position = pos
	e.index = index
	m._input(e)

func drag(m: Node, pos: Vector2, index := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.position = pos
	e.index = index
	m._input(e)

func car_at(m: Node, x: float, y: float, spd: float, hp := 1) -> Dictionary:
	m._spawn_traffic_car(0.0, false)
	var tc: Dictionary = m.traffic[-1]
	tc.merge({"x": x, "target_x": x, "y": y, "spd": spd, "hp": hp, "max_hp": hp, "fsd": false, "heavy": false, "hothead": false, "can_shift": false}, true)
	return tc

# ─── SAVE ─────────────────────────────────────────────────────────────────────

func put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func fake_run(cleared := true) -> Dictionary:
	return {"cleared": cleared, "car_id": "pony_gt", "team": "GAS", "score": 5000, "time_ms": 90000, "distance_m": 7500, "near_misses": 3, "takedowns": 2, "energy_pct": 40.0, "stars": 2}

func test_save() -> void:
	var dir := "user://savetest"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/save.json"
	var wipe := func():
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + "/" + f)

	var bad: Array[String] = ["{\"signs_seen\":[1]}", "{\"signs_seen\":{\"a\":\"x\",\"b\":-3,\"c\":4,\"d\":{}}}", "", "null", "[1,2", "[]", "7", "{", "{\"coins\":null}", "{\"coins\":\"abc\",\"unlocked_cars\":5}", "{\"device_id\":7,\"best_score\":-50}",
		"{\"coins\":1e300,\"runs\":-1e300}", "{\"unlocked_cars\":[1,null,{}]}", "{\"selected_car\":\"nope\",\"style_mode\":\"nope\"}", "\u0001\u0002 junk", "{\"display_name\":\"" + "x".repeat(5000) + "\"}"]
	for text in bad:
		wipe.call()
		put(path, text)
		put(dir + "/sync_queue.json", text)
		var s := SaveManager.new(dir)
		var label := text.substr(0, 40)
		for k in SaveManager.DEFAULTS:
			ok(typeof(s.data[k]) == typeof(SaveManager.DEFAULTS[k]), "type of %s after loading %s" % [k, label])
		ok(s.data["unlocked_cars"].has("volt_hatch") and s.data["unlocked_cars"].has("pony_gt"), "starters kept after " + label)
		ok(int(s.data["coins"]) >= 0 and int(s.data["runs"]) >= 0, "no negative counters after " + label)
		s.record_run(fake_run())
		var again := SaveManager.new(dir)
		ok(int(again.data["stages_cleared"]) >= 1 and int(again.data["best_score"]) >= 5000, "still records runs after " + label)

	wipe.call()
	var a := SaveManager.new(dir)
	a.record_run(fake_run())
	a.record_run(fake_run())
	put(path, "{\"coins\": 12") # crash mid-write
	var b := SaveManager.new(dir)
	ok(b.recovered and int(b.data["runs"]) >= 1, "backup restores progress")
	ok(b.data["device_id"] == a.data["device_id"], "same player after recovery")
	b.save_data()
	ok(int(SaveManager.new(dir).data["runs"]) >= 1, "saving after recovery keeps progress")

	wipe.call()
	put(path, "{\"coins\": 321.0, \"best_score\": 45630.0, \"future_thing\": {\"a\": 1}, \"best_ghost\": [1,2]}")
	var old := SaveManager.new(dir)
	ok(old.data["coins"] == 321 and old.data["best_score"] == 45630, "v0.6 save carries over")
	ok(old.data.has("future_thing"), "unknown keys kept")
	for i in 230:
		old.enqueue_run({})
	ok(old.sync_queue.size() == 200, "queue stays bounded")
	var ids := {}
	for ev in old.sync_queue:
		ids[ev["client_event_id"]] = true
	ok(ids.size() == 200, "event ids are unique")
	ok(SaveManager.new("user://no/such/folder").data["runs"] == 0, "unwritable folder does not crash")
	wipe.call()

# ─── RULES ────────────────────────────────────────────────────────────────────

func test_rules() -> void:
	var m := game()
	m._take_damage(1.0)
	m._take_damage(1.0)
	m._take_damage(0.2)
	ok(is_equal_approx(m.hearts, 4.0), "one crash hurts once, got %.2f" % m.hearts)
	m.invuln_timer = 0.0
	m._take_damage(0.2)
	m._take_damage(0.2)
	ok(is_equal_approx(m.hearts, 3.8), "a scrape hurts once, got %.2f" % m.hearts)
	m._take_damage(1.0)
	ok(is_equal_approx(m.hearts, 2.8), "scraping the wall is no shield, got %.2f" % m.hearts)
	m.hearts = 0.5
	m.invuln_timer = 0.0
	m._take_damage(1.0)
	ok(m.state == m.State.DYING, "no hearts left means wreck")
	m._take_damage(1.0)
	steps(m, 4.0)
	ok(m.state == m.State.EMPTY and m.fail_reason == "WRECKED", "wreck ends on the result card")
	ok(m.stars == [false, false, false], "no stars for a wreck")
	done(m)

	for boss_beaten in [false, true]:
		for h: float in [0.4, 3.0, 5.0]:
			m = game()
			m.boss_defeated = boss_beaten
			m.boss_intro_done = true
			m.hearts = h
			m.distance = 7499.9
			steps(m, 0.2)
			ok(m.state == m.State.WIN, "crossing the line wins")
			ok(m.stars == [true, boss_beaten, h >= 3.0], "stars for boss=%s hearts=%.1f" % [boss_beaten, h])
			done(m)

	# Rolling over the line: the win is already safe, then the card appears
	m = game()
	m.boss_intro_done = true
	m.distance = 7499.9
	steps(m, 0.2)
	var saved: int = m.save.data["runs"]
	var kept: float = m.distance
	ok(m.finish_roll > 0.0 and saved > 0, "the win is saved before the victory roll")
	touch(m, true, Vector2(270, 500))
	m._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	steps(m, 2.4)
	ok(m.state == m.State.WIN and m.finish_roll <= 0.0 and m.result_time > 0.3, "the result card follows by itself")
	ok(m.distance == kept and m.save.data["runs"] == saved, "the roll changes no result")
	done(m)
	# Knocked cars get hurt by what they land on, big ones one life at a time
	m = game()
	m.hazards.assign([{"kind": "pothole", "x": 200.0, "y": 300.0, "r": 19.0, "seed": 1.0}])
	m._spawn_traffic_car(0.0, false)
	var big: Dictionary = m.traffic[0]
	big.merge({"x": 200.0, "target_x": 200.0, "y": 300.0, "hp": 3, "max_hp": 3, "heavy": true, "hothead": false, "spd": m.speed}, true)
	m._drive_traffic(big, 0, DT)
	ok(big["hp"] == 3 and m.hazards.size() == 1, "a car nobody touched drives over a pothole unharmed")
	big["knocked"] = 1.0
	m._drive_traffic(big, 0, DT)
	ok(big["hp"] == 2 and m.hazards.size() == 1, "a knocked car loses a life in a pothole, and the pothole stays")
	big.merge({"shunted_timer": 1.0, "vx": 900.0, "x": m.ROAD_RIGHT - 14.0}, true)
	m._drive_traffic(big, 0, DT)
	ok(big["hp"] == 1 and not big["wrecked"], "a big car survives one hit on the kerb")
	m._damage_traffic(big, 1, "WALL KO")
	ok(big["wrecked"] and m.traffic.has(big) and m.parts.size() >= 5, "a wreck stays on the road and sheds parts")
	for i in 40:
		m._shed_parts(200.0, 300.0, Color.RED, 5)
	ok(m.parts.size() <= 48, "parts never pile up")
	done(m)
	# Police and ambulances
	for who: String in ["ambulance", "police", "fire"]:
		for side: float in [120.0, 420.0]:
			m = game(4)
			m.traffic.clear()
			m.hazards.clear()
			m.spawn_timer = 99.0
			m.rear_spawn_timer = 99.0
			m.hazard_timer = 99.0
			m.player_x = side
			m._spawn_service(who)
			var car: Dictionary = m.traffic[0]
			var hurt: float = m.hearts
			for i in int(60 * 10 / m.PACE):
				m.spawn_timer = 99.0
				m.rear_spawn_timer = 99.0
				m.hazard_timer = 99.0
				m._process(DT)
			ok(m.hearts == hurt and not m.traffic.has(car), "%s finds its own way past you (%.1f, %s)" % [who, hurt - m.hearts, "gone" if not m.traffic.has(car) else "at %d %d spd %d vs %d" % [car["x"], car["y"], car["spd"], m.speed]])
			done(m)
	m = game(4)
	m.traffic.clear()
	m._spawn_service("ambulance")
	m.score = 900
	m.traffic[0].merge({"x": m.player_x + 15.0, "target_x": m.player_x + 15.0, "y": m.player_y - 6.0, "spd": m.speed}, true)
	var gone: int = m.takedowns
	m._update_entities(DT, 0.0)
	m._damage_traffic(m.traffic[0], 9, "X")
	ok(m.score < 900 and m.score >= 0 and not m.traffic[0]["wrecked"] and m.takedowns == gone, "hitting an ambulance costs points and never wrecks it (%d)" % m.score)
	# The fire truck puts out burning wrecks
	m.traffic.clear()
	m._spawn_service("fire")
	var wreck := car_at(m, 200.0, float(m.traffic[0]["y"]) - 60.0, 0.0)
	wreck.merge({"wrecked": true, "burning": true}, true)
	m._drive_service(m.traffic[0], DT)
	ok(not wreck["burning"] and m.traffic[0]["spray"] > 0.0, "the fire truck puts out a burning wreck")
	m._damage_traffic(m.traffic[0], 9, "X")
	ok(not m.traffic[0]["wrecked"], "nobody wrecks a fire truck")
	# The beaten boss is still there
	m.traffic.clear()
	m.boss = {"active": true, "hp": 0.5, "max_hp": 5.0, "x": 200.0, "y": 300.0, "fsd": false, "is_ev": true}
	m._damage_boss(1.0)
	ok(m.traffic.size() == 1 and m.traffic[0]["wrecked"] and m.traffic[0].has_all(m.CAR_KEYS), "the beaten boss stays as a wreck")
	steps(m, 4.0)
	ok(m.repairs == 0, "and drives nobody mad")
	done(m)
	# Robots
	m = game(4)
	ok(m.robots.plan.size() >= 3, "a long road has robots")
	m.level = 0
	m._start_run(4)
	ok(m.robots.plan.size() == 2 and m.robots.plan[0][1] == "cleaner" and m.robots.plan[1][1] == "cleaner", "the first level has only cleaners")
	var hush := func(g: Node) -> void:
		g.spawn_timer = 99.0
		g.rear_spawn_timer = 99.0
		g.hazard_timer = 99.0
		g.pickup_timer = 99.0
		g.next_service_dist = 1e6
	m.traffic.clear()
	m.hazards.assign([{"kind": "debris", "x": m._lane_center(2), "y": -100.0, "r": 19.0, "seed": 1.0}, {"kind": "pothole", "x": m._lane_center(0), "y": -100.0, "r": 19.0, "seed": 1.0}])
	m.robots.spawn("cleaner")
	m.robots.robots[0].merge({"x": m._lane_center(1), "target_x": m._lane_center(1), "y": 60.0}, true)
	for i in 60:
		hush.call(m)
		m.robots.robots[0]["y"] = maxf(-100.0, m.robots.robots[0]["y"] - 4.0)
		m.robots.step(DT, 0.0)
	ok(m.hazards.size() == 1 and m.hazards[0]["kind"] == "pothole", "the cleaner sweeps up car parts, not holes")
	m.robots.robots[0].merge({"x": m.player_x, "y": m.player_y - 20.0}, true)
	var before: float = m.hearts
	var had: int = m.pickups.size()
	m.robots.step(DT, 0.0)
	ok(m.robots.robots.is_empty() and m.pickups.size() == had + 1 and m.hearts == before, "hitting a cleaner costs nothing and gives a power-up")
	for run in 3:
		m.pickups.clear()
		m.robots.spawn("police")
		var cop: Dictionary = m.robots.robots[-1]
		m.robots.hurt(cop, 1)
		if run == 0:
			ok(not cop.get("gone", false), "a police robot survives one hit")
		m.robots.hurt(cop, 1)
		m.robots.hurt(cop, 1)
		if run == 0:
			ok(cop["gone"] and m.pickups.size() == 1 and m.pickups[0]["kind"] == "weapon", "two hits and it drops one weapon")
	m.robots.robots.clear()
	# A bolt can be dodged, and hurts a little when it isn't
	for dodge: bool in [true, false]:
		m.hearts = 5.0
		m.invuln_timer = 0.0
		m.scrape_timer = 0.0
		m.robots.shots.assign([{"kind": "bolt", "x": m.player_x, "y": m.player_y - 300.0, "vx": 0.0, "life": 4.0}])
		m.player_x += 60.0 if dodge else 0.0
		for i in 80:
			m.robots.step(DT, 0.0)
		ok((m.hearts == 5.0) == dodge and m.hearts > 4.5, "a bolt %s" % ("misses you a lane away" if dodge else "hurts a little"))
		m.player_x = 270.0
	# Weapons, one by one
	for id: String in ["missile", "oil", "spikes", "drone"]:
		for foe: String in ["car", "boss"]:
			m = game(6)
			m.traffic.clear()
			m.hazards.clear()
			var front: bool = id == "missile" or id == "drone"
			var y: float = m.player_y + (-260.0 if front else 130.0)
			if foe == "car":
				m._spawn_traffic_car(0.0, false)
				m.traffic[0].merge({"x": m.player_x, "target_x": m.player_x, "y": y, "spd": m.speed, "hp": 1, "max_hp": 1, "can_shift": false, "hothead": false, "heavy": false, "fsd": false}, true)
			else:
				m.boss = {"active": true, "hp": 5.0, "max_hp": 5.0, "x": m.player_x, "y": y, "vx": 0.0, "fsd": false, "is_ev": true, "stun_timer": 0.0}
			m.robots.take(id)
			ok(m.robots.armed(), "%s is ready to fire" % id)
			var rounds: int = m.robots.ammo
			m.robots.fire()
			ok(m.robots.ammo == rounds - 1, "%s uses one shot" % id)
			for i in 150:
				m.robots.step(DT, 1.0 if not front else 0.0)
			ok(m.traffic[0]["wrecked"] if foe == "car" else m.boss["hp"] < 5.0, "%s hurts a %s" % [id, foe])
			done(m)
	m = game(6)
	m.traffic.clear()
	m._spawn_service("ambulance")
	m.traffic[0].merge({"x": m.player_x, "target_x": m.player_x, "y": m.player_y - 200.0}, true)
	ok(m.robots._target(m.player_x, m.player_y, 900.0).is_empty(), "weapons leave ambulances alone")
	m.robots.fire()
	ok(m.robots.shots.is_empty(), "nothing to fire without a weapon")
	m.robots.take("missile")
	m.duel.versus = true
	m.robots.fire()
	ok(m.robots.shots.is_empty(), "no weapons against a friend, whose phone would not see them")
	m.duel.versus = false
	touch(m, true, m.robots.button().get_center() + Vector2(m._ox(), 0.0), 0)
	ok(m.robots.shots.size() == 1 and m.pointer_id == 0, "the button fires, and the same thumb steers on")
	touch(m, false, m.robots.button().get_center(), 0)
	done(m)
	# Elite drivers race you for power-ups
	m = game(6)
	m.traffic.clear()
	m._spawn_traffic_car(0.0, false)
	m.traffic[0].merge({"elite": true, "x": m._lane_center(1), "target_x": m._lane_center(1), "y": 400.0, "spd": m.speed, "hp": 1, "max_hp": 2, "can_shift": false, "hothead": false, "fsd": false}, true)
	m.pickups.assign([{"kind": "energy", "x": m._lane_center(2), "y": 150.0, "is_ev": true, "w": 46.0, "h": 52.0, "pulse": 0.0}])
	for i in 90:
		m._drive_traffic(m.traffic[0], 0, DT)
		if not m.pickups.is_empty():
			m.pickups[0]["y"] += 4.0
	ok(m.pickups.is_empty() and m.traffic[0]["hp"] == 2, "an elite takes the power-up and mends its car")
	# The rainbow car is a friend
	m.traffic.clear()
	m._spawn_traffic_car(0.0, false)
	m.traffic[0].merge({"gift": true, "x": m.player_x, "target_x": m.player_x, "y": m.player_y - 30.0, "spd": m.speed, "can_shift": false, "hothead": false}, true)
	m.energy = 40.0
	m.hearts = 5.0
	m._update_entities(DT, 0.0)
	ok(m.energy == 70.0 and m.hearts == 5.0 and not m.traffic[0].has("gift"), "the rainbow car gives fuel once and never hurts")
	done(m)
	# The season
	m = game(6)
	var looks := {}
	for i in GD.LEVELS.size():
		looks[GD.LEVELS[i]["look"]] = true
		for j in i:
			var apart: Vector2 = (m._level_spot(i) - m._level_spot(j)).abs()
			ok(maxf(apart.x, apart.y) >= 44.0, "stops %d and %d are far enough apart for a thumb" % [j + 1, i + 1])
	ok(looks.size() == 12, "every road has its own look")
	for look: String in GD.STYLES:
		m.style_mode = look
		var odds: Dictionary = m.scenery.PROPS[m.scenery.land(GD.STYLES[look])]
		var sum := 0
		for k: String in odds:
			sum += int(odds[k])
		ok(sum == 100, "%s: the odds of its scenery add up" % look)
	m.save.data["levels"] = ""
	m._pick_level(0)
	ok(m.style_mode == "VECTOR", "the menu shows the road you are about to drive")
	m._start_run(3)
	ok(m.style_mode == "VECTOR", "and the first lesson is the first road we ever drew")
	for lv in GD.LEVELS:
		ok(m.scenery.land(GD.STYLES[lv["look"]]) != "grid", "%s is scenic" % lv["name"])
	m.level = 3
	m._start_run(3)
	var crossed := {}
	for i in 60:
		m._change_land(float(i) / 60.0)
		crossed[m.style_mode] = true
	ok(crossed.size() == 3 and crossed.has("BRIDGE") and m.style_mode == "WOODS", "the old school road crosses three lands")
	m._start_run(3)
	var cast := {}
	for i in 200:
		cast[m._pick_archetype(0.5, i % 3 == 0)["name"]] = true
	ok(cast.size() == 5 and cast.has("Rainbow"), "the classic road has its own cast: %s" % [cast.keys()])
	done(m)
	# Slow bends
	m = game(4)
	var shapes := {}
	for lv in GD.LEVELS.size():
		m.level = lv
		m._start_run(5)
		m.state = m.State.PLAYING
		shapes[str(GD.LEVELS[lv]["bends"])] = true
		ok(absf(m.bend_at(300.0)) < 0.01, "level %d starts straight" % (lv + 1))
		m.distance = m.stage_len
		ok(absf(m.bend_at(300.0)) < 0.01, "level %d finishes straight" % (lv + 1))
		m.distance = m.stage_len * 0.5
		var widest := 0.0
		var steepest := 0.0
		for i in 600:
			var y := float(i) * -20.0
			widest = maxf(widest, absf(m.bend_at(y)))
			steepest = maxf(steepest, absf(m.bend_at(y) - m.bend_at(y - 20.0)) / 20.0)
		ok(widest > 8.0 and widest < 46.0 and steepest < 0.22, "level %d bends slowly and stays on the screen (%.0f, %.2f)" % [lv + 1, widest, steepest])
	ok(shapes.size() == 12, "every stage has its own bends")
	var real: GDScript = m.RealBends
	for lv in GD.LEVELS:
		if lv.has("at"):
			var row: Array = real.ROADS.get(lv["look"], [])
			ok(float(row.size() - 1) * real.STEP >= float(lv["length"]), "%s follows its real road to the end" % lv["place"])
	ok(real.sway("PEAK", NAN) == 0.0 and real.sway("nowhere", 50.0) == 0.0 and absf(real.sway("PEAK", 1e9)) < 40.0 and absf(real.sway("PEAK", -900.0)) < 40.0, "odd places on the road are harmless")
	m._spawn_stage_boss()
	m.boss["active"] = true
	m.boss["hp"] = m.boss["max_hp"]
	m._damage_boss(float(m.boss["max_hp"]) * 0.3)
	ok(int(m.boss.get("wheels_gone", 0)) == 0, "a lightly hurt boss keeps its wheels")
	m._damage_boss(float(m.boss["max_hp"]) * 0.25)
	ok(int(m.boss["wheels_gone"]) == 1, "it loses one at half its life")
	m._damage_boss(float(m.boss["max_hp"]) * 0.25)
	ok(int(m.boss["wheels_gone"]) == 2 and m.boss["active"], "and another near the end")
	done(m)
	# Power-ups at the quarters
	m = game(2)
	m.hearts = 3.0
	var seen: Array[String] = []
	for share: float in [0.1, 0.26, 0.4, 0.51, 0.6]:
		m.pickups.clear()
		m.boss_at = 0.9
		m.distance = m.stage_len * share
		m.pickup_timer = 99.0
		m.last_pickup_dist = m.distance
		m._update_spawners(DT)
		for pk: Dictionary in m.pickups:
			seen.append("%s%d" % [pk["kind"], int(share * 100.0)])
	ok(seen == ["view26", "repair51"], "power-ups come at the quarters: %s" % [seen])
	done(m)

	# Update notice: only a real, newer version from our own releases is believed
	ok(Updates.newer("0.2.10.0", "0.2.9.9") and Updates.newer("1.0.0.0", "0.9.9.9"), "a newer version is newer")
	for old: String in ["0.2.4.0", "0.2.3.9", "", "9", "9.9.9", "a.b.c.d", "9.9.9.-1", "9.9.9.9.9", "99999999999.0.0.0"]:
		ok(not Updates.newer(old, "0.2.4.0"), "'%s' is not an update" % old)
	var up: Node = Updates.new()
	up.on_page = false
	for junk: String in ["", "[]", "{", "null", "{\"version\":5}", "{\"version\":\"0.0.0.1\"}", "<html>"]:
		up.hear(junk.to_utf8_buffer())
	up.hear(PackedByteArray([0, 255, 254, 3]))
	ok(up.newest == "", "junk answers show nothing")
	up.hear("{\"version\":\"99.0.0.0\",\"android\":\"https://bad.example/x.apk\"}".to_utf8_buffer())
	ok(up.newest == "99.0.0.0" and up.link == Updates.FILES + "latest", "a strange download address is never used")
	up.hear(("{\"version\":\"99.0.0.0\",\"android\":\"%sdownload/v99.0.0.0/a.apk\"}" % Updates.FILES).to_utf8_buffer())
	ok(up.link.ends_with("a.apk"), "our own download is")
	up.free()

	# Sound panel
	m = game()
	m._go_home()
	m.save.data.merge({"music_volume": 10, "effects_volume": 10}, true)
	m._use_volumes()
	m._open_sound()
	var bar: Rect2 = m._slider_rect("music_volume")
	var ox := Vector2(m._ox(), 0.0)
	touch(m, true, bar.position + ox + Vector2(180.0, 30.0))
	var half: int = m.save.data["music_volume"]
	drag(m, Vector2(-500.0, 5000.0))
	ok(half > 3 and half < 8 and m.save.data["music_volume"] == 0 and m.save.data["effects_volume"] == 10, "a finger slides the music down and leaves the effects")
	drag(m, Vector2(5000.0, 0.0))
	ok(m.save.data["music_volume"] == 10, "and up to full")
	drag(m, bar.position + ox + Vector2(180.0, 30.0))
	touch(m, false, bar.position)
	ok(m.sfx.music_volume < 0.9 and m.sfx.effects_volume == 1.0, "the players follow")
	m.sfx.enabled = true
	m._toggle_sound()
	ok(not m.sfx.enabled and not m.save.data["sound_enabled"], "quiet is quiet")
	touch(m, true, m._slider_rect("effects_volume").get_center() + ox)
	touch(m, false, Vector2.ZERO)
	ok(m.sfx.enabled and m.save.data["effects_volume"] == 5, "moving a slider ends quiet")
	m._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(not m.sound_panel and m.state == m.State.TITLE, "back closes the panel, not the game")
	m._start_run(3)
	steps(m, 1.0)
	m._pause()
	m._open_sound()
	ok(m.state == m.State.PAUSED and not m.sfx._suspended, "the panel opens in a paused race")
	m._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(not m.sound_panel and m.state == m.State.PAUSED and m.sfx._suspended, "leaving the app closes it and stays silent")
	for junk: Variant in [-5, 99, "x", null, 3.7]:
		m.save.data["music_volume"] = junk
		m.save.mend()
		m._use_volumes()
		ok(m.sfx.music_volume >= 0.0 and m.sfx.music_volume <= 1.0, "a broken volume is harmless")
	done(m)

	# Speedometer: the unit follows the country, not the phone's language
	ok(not GD.uses_mph("Africa/Lusaka", "en_US", 120) and GD.uses_mph("Europe/London", "fr_FR", 0) and GD.uses_mph("America/New_York", "es_MX", -300), "road signs decide km/h or mph")
	ok(not GD.uses_mph("America/Toronto", "en_US", -300) and GD.uses_mph("", "en_US", -300) and GD.uses_mph("", "en_GB", 60) and not GD.uses_mph("", "en_US", 120) and not GD.uses_mph("", "en", 0), "without a time zone, language and clock decide together")
	m = game()
	m.speed = 200.0 / m.DIAL
	m.mph = false
	var kmh: int = m._shown_speed()
	m.mph = true
	ok(kmh == 200 and m._shown_speed() == 124 and m.speed * m.DIAL < 201.0, "200 km/h is 124 mph")
	# Boss levels go up and never leave the list
	var last_grade := 0
	for lv: Dictionary in GD.LEVELS:
		var g: int = GD.boss_grade(lv["boss"])
		ok(g >= last_grade and g >= 1 and g <= GD.BOSS_GRADES.size(), "%s boss level %d" % [lv["name"], g])
		last_grade = g
	ok(last_grade == 5, "the last boss is the hardest")
	# Arrow keys cross a lane quickly
	for car: String in ["volt_hatch", "pony_gt"]:
		m.car_id = car
		m.state = m.State.PLAYING
		m.traffic.clear()
		m.hazards.clear()
		m.player_x = 200.0
		m.player_vx = 0.0
		m.spawn_timer = 99.0
		m.hazard_timer = 99.0
		Input.action_press("ui_right")
		var took := 0.0
		while m.player_x < 292.0 and took < 2.0:
			steps(m, 1.0 / 60.0)
			took += 1.0 / 60.0
		Input.action_release("ui_right")
		ok(took < 0.45, "%s: arrow keys cross a lane in %.2f s" % [car, took])
	done(m)
	# Slow motion ends by itself
	m = game()
	m.boss = {"active": true, "hp": 0.5, "max_hp": 5.0, "x": 200.0, "y": 300.0, "fsd": false}
	m._damage_boss(1.0)
	ok(m.boss_defeated and m.slowmo_timer > 0.0, "boss knockout plays in slow motion")
	steps(m, 1.2)
	ok(m.slowmo_timer == 0.0, "and back to full speed")
	m.distance = 0.0
	ok(m._golden() == 0.0, "races start at midday")
	m.distance = 7000.0
	ok(m._golden() == 1.0, "and finish at sunset")
	done(m)

	# In a browser there is no Wi-Fi search, so 2P hides until the relay is there
	OS.set_environment("RR_NO_WIFI", "1")
	OS.set_environment("RR_RELAY", "off")
	m = game()
	m.duel.open_lobby()
	ok(not m.duel.available() and m.state == m.State.TITLE, "browser without a relay stays on the title")
	OS.set_environment("RR_RELAY", NOWHERE)
	m.duel.open_lobby()
	ok(m.state == m.State.LOBBY and m.duel.phase == m.duel.Phase.ONLINE, "browser with a relay goes straight to online")
	OS.set_environment("RR_RELAY", NOWHERE)
	OS.unset_environment("RR_NO_WIFI")
	done(m)

	# App switching, from every state
	m = game()
	touch(m, true, Vector2(200, 700))
	m._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	m._notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
	ok(m.state == m.State.PAUSED and not m.pointer_down, "leaving the app pauses and lets go of the wheel")
	var d: float = m.distance
	steps(m, 1.0)
	ok(m.distance == d, "nothing moves while paused")
	m._resume()
	ok(m.state == m.State.COUNTDOWN, "resume counts down")
	steps(m, 0.5)
	m._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(m.state == m.State.PAUSED, "can pause again during the countdown")
	m._resume()
	steps(m, 1.0)
	ok(m.distance == d, "nothing moves during the countdown")
	steps(m, 1.0)
	ok(m.state == m.State.PLAYING and m.distance > d, "race continues")
	m.distance = 6000.0
	steps(m, 0.1)
	ok(m.state == m.State.BOSS_INTRO, "boss is announced at 80%")
	m._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	m._resume()
	steps(m, 1.6)
	ok(m.state == m.State.BOSS_INTRO, "pause during the boss card returns to it")
	steps(m, 3.9)
	ok(m.state == m.State.PLAYING and m.boss["active"], "boss arrives")
	for i in 6:
		m._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if m.state == m.State.TITLE:
			break
	ok(m.state == m.State.TITLE, "back button leads home, not out of the app")
	done(m)

	# Thumb survives the boss card, and swapping thumbs keeps control
	m = game()
	m.distance = 5999.0
	touch(m, true, Vector2(200, 700))
	steps(m, 0.3)
	ok(m.state == m.State.BOSS_INTRO and m.pointer_down, "thumb stays on the wheel through the boss card")
	steps(m, 3.9)
	var vx: float = m.player_vx
	drag(m, Vector2(230, 700))
	ok(m.player_vx > vx, "steering works right after the boss card")
	touch(m, true, Vector2(400, 700), 1)
	touch(m, false, Vector2(230, 700), 0)
	drag(m, Vector2(400, 700), 1)
	vx = m.player_vx
	drag(m, Vector2(380, 700), 1)
	ok(m.player_vx < vx, "second thumb takes over")
	done(m)

	# Traffic queues up instead of driving through itself
	m = game()
	m.invuln_timer = 999.0
	m.spawn_timer = 999.0
	m.speed = 200.0
	var slow := car_at(m, 109.0, 250.0, 200.0)
	var fast := car_at(m, 109.0, 380.0, 250.0)
	var worst := 999.0
	for i in 240:
		m.speed = 200.0
		m.spawn_timer = 999.0
		m.player_x = 400.0
		m._process(DT)
		worst = minf(worst, float(fast["y"]) - float(slow["y"]))
	ok(worst > 50.0, "cars do not overlap, closest %.0f" % worst)
	done(m)

	# Frantic taps when the result card pops up
	m = game()
	m._finish_run(false, "WRECKED")
	m.tap_buttons = {"retry": Rect2(0, 0, 540, 2000)}
	touch(m, true, Vector2(270, 500))
	ok(m.state == m.State.EMPTY, "early tap does not skip the result")
	steps(m, 0.8)
	m.tap_buttons = {"retry": Rect2(0, 0, 540, 2000)}
	touch(m, true, Vector2(270, 500))
	ok(m.state == m.State.PLAYING, "AGAIN works after a moment")
	done(m)

	# Same seed, same race
	var ends: Array = []
	for i in 2:
		m = game(77)
		seed(i) # decoration may differ
		for k in 60 * 40:
			m.hearts = 5.0
			m.energy = 90.0
			m.player_vx += sin(k * 0.05) * 30.0
			m._process(DT)
		ends.append([m.distance, m.score, m.player_x, m.near_misses, m.takedowns])
		done(m)
	ok(ends[0] == ends[1], "same seed gives the same race: %s" % [ends])

# ─── LAYOUT ───────────────────────────────────────────────────────────────────

func test_layout() -> void:
	var sizes := {"phone": Vector2i(1080, 2400), "small phone": Vector2i(720, 1280), "iPad": Vector2i(1640, 2360), "iPad side": Vector2i(2360, 1640), "laptop": Vector2i(1440, 900), "ultrawide": Vector2i(3440, 1440), "fold": Vector2i(904, 2316)}
	for id in sizes:
		root.size = sizes[id]
		await process_frame
		var m := game()
		var vp: Vector2 = m._vp()
		ok(m._ox() >= 0.0 and is_equal_approx(m._ox() * 2.0 + 540.0, vp.x), "%s: column is centred" % id)
		ok(m.player_y < vp.y - 200.0, "%s: room for a thumb under the car" % id)
		for zoom: float in [1.0, 0.64]:
			m.world_zoom = zoom
			var wb: Rect2 = m._world_bounds()
			var tl: Vector2 = m._world_to_screen(wb.position)
			var br: Vector2 = m._world_to_screen(wb.end)
			ok(tl.x <= -m._ox() and tl.y <= 0.0 and br.x >= vp.x - m._ox() and br.y >= vp.y, "%s: world covers the screen at zoom %.2f" % [id, zoom])
		for inset: float in [0.0, 50.0]:
			m.safe_top = inset
			m.on_web = inset == 0.0
			for st in [m.State.TITLE, m.State.PLAYING, m.State.PAUSED, m.State.WIN, m.State.EMPTY, m.State.COUNTDOWN, m.State.BOSS_INTRO, m.State.DYING, m.State.MAP]:
				m.state = st
				m.save.data["levels"] = "333333333333" if inset > 0.0 else "31"
				m.queue_redraw()
				await process_frame
				await process_frame
				var rects: Array = m.tap_buttons.values()
				ok(m.tap_buttons.has("leave") == (m.on_web and st == m.State.TITLE), "%s: the way back to the site shows only on the web title" % id)
				if st == m.State.PLAYING:
					for left: bool in [true, false]:
						m.save.data["nitro_left"] = left
						var n: Rect2 = m._nitro_rect()
						ok(Rect2(0, vp.y * 0.72, 540, vp.y * 0.28).encloses(n), "%s: nitro sits low, where a thumb rests" % id)
						ok(absf(n.get_center().x - 270.0) > 170.0, "%s: nitro is in a corner" % id)
						var w: Rect2 = m.robots.button()
						ok(Rect2(0, vp.y * 0.72, 540, vp.y * 0.28).encloses(w) and not w.intersects(n), "%s: the weapon button sits beside the nitro" % id)
				for i in rects.size():
					ok(Rect2(-4, 0, 552, vp.y).encloses(rects[i]), "%s: button on screen in state %d" % [id, st])
					ok(rects[i].size.x >= 44.0 and rects[i].size.y >= 44.0, "%s: button big enough in state %d" % [id, st])
					for j in i:
						ok(not rects[i].intersects(rects[j]), "%s: buttons apart in state %d" % [id, st])
		# The sound panel covers everything behind it, and the update line has its own place
		m.updates = Updates.new()
		m.updates.newest = "0.2.99.0"
		m.on_web = true
		for st in [m.State.TITLE, m.State.PAUSED]:
			for open: bool in [false, true]:
				m.state = st
				m.sound_panel = open
				m.queue_redraw()
				await process_frame
				await process_frame
				ok(m.tap_buttons.has("sound_done") == open and (not open or m.tap_buttons.size() == 2), "%s: sound panel stands alone" % id)
				ok(m.tap_buttons.has("update") == (st == m.State.TITLE and not open), "%s: update line only on the menu" % id)
				var spots: Array = m.tap_buttons.values()
				if open:
					spots.append_array([m._slider_rect("music_volume"), m._slider_rect("effects_volume")])
				for i in spots.size():
					ok(Rect2(-4, 0, 552, vp.y).encloses(spots[i]) and spots[i].size.y >= 44.0, "%s: sound and update buttons fit" % id)
					for j in i:
						ok(not spots[i].intersects(spots[j]), "%s: sound and update buttons apart" % id)
		m.sound_panel = false
		m.updates.free()
		m.updates = null
		m.on_web = false
		# Two-player screens
		OS.set_environment("RR_RELAY", NOWHERE)
		m.duel.open_lobby()
		for ph in [m.duel.Phase.CHOOSE, m.duel.Phase.WIFI, m.duel.Phase.ONLINE, m.duel.Phase.CODE, m.duel.Phase.TYPE, m.duel.Phase.MEET, m.duel.Phase.SEEK, m.duel.Phase.PACK]:
			m.duel.link = null
			if ph == m.duel.Phase.WIFI:
				m.duel.link = m.duel.NetLan.new()
				for k in 5:
					m.duel.link.found[k + 1] = {"ip": "", "port": 1, "car": k % 2, "age": 0.0}
			elif ph == m.duel.Phase.PACK: # the fullest one: a code, five players, share and start
				var room = m.duel.NetRelay.new()
				room.is_pack = true
				room.is_host = true
				room.code = "KRTX"
				for k in 5:
					room.roster[k] = {"id": 1000 + k, "car": k % 2}
					if k > 0:
						room._inside[k] = true
				m.duel.link = room
			elif ph == m.duel.Phase.CODE:
				m.duel.link = m.duel.NetRelay.new()
				m.duel.link.is_host = true
				m.duel.link.code = "BCDF"
			m.duel.phase = ph
			m.queue_redraw()
			await process_frame
			await process_frame
			var rects: Array = m.tap_buttons.values()
			ok(m.tap_buttons.has("menu"), "%s: way home in phase %d" % [id, ph])
			for i in rects.size():
				ok(Rect2(0, 0, 540, vp.y).encloses(rects[i]) and rects[i].size.x >= 44.0 and rects[i].size.y >= 44.0, "%s: two-player button fits in phase %d" % [id, ph])
				for j in i:
					ok(not rects[i].intersects(rects[j]), "%s: two-player buttons apart in phase %d" % [id, ph])
		# A real tap lands on the button that is drawn there
		m._go_home()
		m.queue_redraw()
		await process_frame
		await process_frame
		var gas: Rect2 = m.tap_buttons["pick_gas"]
		touch(m, true, gas.get_center() + Vector2(m._ox(), 0))
		ok(m.car_id == "pony_gt", "%s: tap hits what you see" % id)
		done(m)

# ─── ABUSE: random input, lag, app switching, resizing ───────────────────────

func test_abuse() -> void:
	for run_i in 6:
		var id := shard * 6 + run_i
		var r := RandomNumberGenerator.new()
		r.seed = id
		seed(id)
		var m := game(id, "volt_hatch" if id % 2 == 0 else "pony_gt")
		var frames: Array[float] = [DT, 1.0 / 144.0, 1.0 / 20.0, 0.0, 4.0]
		for i in 6000:
			var dt: float = DT if r.randf() < 0.9 else frames[r.randi_range(0, 4)]
			var pos := Vector2(r.randf_range(-50, 600), r.randf_range(-50, 1300))
			match r.randi_range(0, 40):
				0, 1, 2, 3: touch(m, true, pos, r.randi_range(0, 4))
				4, 5, 6: touch(m, false, pos, r.randi_range(0, 4))
				7, 8, 9, 10, 11, 12: drag(m, pos, r.randi_range(0, 4))
				13: m._try_activate_boost()
				14: if r.randf() < 0.1: m._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
				15, 16: m._resume()
				17: if r.randf() < 0.1 and m.state != m.State.TITLE: m._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
				18: if r.randf() < 0.1: m._pick_level(r.randi_range(0, 11))
				19: if r.randf() < 0.05: m.distance += 2500.0
				20: if r.randf() < 0.05: m._start_run(r.randi_range(0, 99))
				21: if r.randf() < 0.1: m.robots.take(["missile", "oil", "spikes", "drone"][r.randi_range(0, 3)])
				22, 23: m.robots.fire()
				24: if r.randf() < 0.1 and m.state == m.State.PLAYING: m.robots.spawn("police" if r.randf() < 0.5 else "cleaner")
			m._process(dt)
			if not (is_finite(m.player_x) and is_finite(m.speed) and is_finite(m.score) and m.player_x >= m.ROAD_LEFT - m.VERGE - 0.1 and m.player_x < 480.0 and m.hearts >= 0.0 and m.hearts <= 5.0 and m.energy >= 0.0 and m.energy <= 100.0 and m.boost >= 0.0 and m.boost <= 100.0 and m.speed >= 0.0 and m.speed < 500.0):
				ok(false, "seed %d frame %d: impossible state x=%s speed=%s hearts=%s" % [id, i, m.player_x, m.speed, m.hearts])
				break
			if m.robots.shots.size() > 60 or m.robots.traps.size() > 60 or m.robots.robots.size() > 20 or m.traffic.size() > 8 or m.sparks.size() > 400 or m.smoke_puffs.size() > 300 or m.skid_marks.size() > 500 or m.pickups.size() > 8:
				ok(false, "seed %d frame %d: things pile up" % [id, i])
				break
		ok(true, "survived")
		done(m)

# ─── BOT: a careful driver, to measure how hard the game is ───────────────────

func drive(m: Node) -> void:
	steer(m, pick_lane(m))

func pick_lane(m: Node) -> int:
	var best_lane := 0
	var best := -INF
	for lane in 4:
		var x: float = m._lane_center(lane)
		var val: float = -absf(x - m.player_x) * 0.9
		for tc in m.traffic:
			if absf(tc["x"] - x) < 50.0 and not tc["wrecked"]:
				var ahead: float = m.player_y - tc["y"]
				if ahead > -90.0 and ahead < 330.0:
					val -= 420.0 - maxf(0.0, ahead)
				elif ahead <= -90.0 and tc["spd"] > m.speed + 10.0:
					val -= 260.0
		for hz in m.hazards:
			var ahead: float = m.player_y - hz["y"]
			if absf(hz["x"] - x) < 44.0 and ahead > 0.0 and ahead < 300.0:
				val -= 150.0
		for pk in m.pickups:
			var ahead: float = m.player_y - pk["y"]
			if absf(pk["x"] - x) < 30.0 and ahead > 0.0 and ahead < 700.0:
				val += 190.0
		if m.boss.get("active", false) and absf(m.boss["x"] - x) < 50.0:
			val += 200.0 if m.boosting else -200.0
		if val > best:
			best = val
			best_lane = lane
	return best_lane

func steer(m: Node, lane: int) -> void:
	var dx: float = m._lane_center(lane) - m.player_x
	m.player_vx = lerpf(m.player_vx, clampf(dx * 5.0, -330.0, 330.0), 0.25)
	m.pointer_down = true
	m.drag_throttle = 0.75
	if m.robots.armed() and (m.traffic.size() > 1 or m.boss.get("active", false)):
		m.robots.fire()
	if m.boost > 60.0 and m.boss.get("active", false) and absf(m.boss["x"] - m.player_x) < 90.0:
		m._try_activate_boost()

func test_bot() -> void:
	var team: String = ["volt_hatch", "pony_gt"][shard % 2]
	var wins := 0
	var three := 0
	var total := 12
	for i in total:
		var m := game(1000 + shard * 100 + i, team)
		seed(i)
		var t := 0.0
		while t < 200.0 and m.state != m.State.WIN and m.state != m.State.EMPTY:
			drive(m)
			m._process(DT)
			t += DT
		ok(t < 200.0, "every race ends")
		wins += 1 if m.state == m.State.WIN else 0
		three += 1 if m.stars.count(true) == 3 else 0
		print("  %s seed %d: %s %.0fs %dm hearts %.1f boss %s ko %d score %d" % [team, i, m.fail_reason, m.run_time, m.distance, m.hearts, m.boss_defeated, m.takedowns, m.score])
		done(m)
	print("BOT %s: %d/%d finished, %d with 3 stars" % [team, wins, total, three])
	ok(wins >= 3, "%s: a careful driver can finish" % team)

# Closer to a person: looks up a few times a second, sometimes picks wrong, likes to ram.
func test_human() -> void:
	var team: String = ["volt_hatch", "pony_gt"][shard % 2]
	var wins := 0
	var star_sum := 0
	var total := 40
	var dist := 0.0
	for i in total:
		var m := game(5000 + i, team)
		seed(i)
		var r := RandomNumberGenerator.new()
		r.seed = i
		var lane := 1
		var look := 0.0
		var t := 0.0
		while t < 200.0 and m.state != m.State.WIN and m.state != m.State.EMPTY:
			look -= DT
			if look <= 0.0:
				look = r.randf_range(0.3, 0.65)
				lane = pick_lane(m) if r.randf() < 0.8 else r.randi_range(0, 3)
			steer(m, lane)
			if m.boost >= 99.0 and r.randf() < 0.01:
				m._try_activate_boost()
			m._process(DT)
			t += DT
		ok(t < 200.0, "every race ends")
		wins += 1 if m.state == m.State.WIN else 0
		star_sum += m.stars.count(true)
		dist += m.distance
		done(m)
	print("BOT human %s: %d/%d finished, %.1f stars on average, %.1f km on average" % [team, wins, total, float(star_sum) / total, dist / total / 1000.0])
	# Only the lower limit is enforced. A bot cannot tell us if it is too easy; real players do.
	ok(wins >= total * 0.25, "%s: a casual driver can finish" % team)

# ─── TWO PLAYERS ──────────────────────────────────────────────────────────────

func duelists(links: Array, swap := 0) -> Array:
	var out: Array = []
	for i in 2:
		var m := Main.instantiate()
		root.add_child(m)
		m.set_process(false)
		m.sfx.enabled = false
		m.car_id = ["volt_hatch", "pony_gt"][(i + swap) % 2]
		m.state = m.State.LOBBY
		m.duel.meet(links[i])
		out.append(m)
	return out

func both(g: Array, seconds: float, driving := true) -> void:
	for i in int(seconds / DT):
		for m in g:
			if driving and m.state == m.State.PLAYING:
				drive(m)
			m._process(DT)

func sane(m: Node) -> bool:
	return is_finite(m.player_x) and is_finite(m.speed) and is_finite(m.distance) and m.player_x > 60.0 and m.player_x < 480.0 and m.speed >= 0.0 and m.speed < 500.0 and m.hearts >= 0.0 and m.hearts <= 5.0 and m.traffic.size() <= 14 and m.duel.parked.size() <= 6

# name, lag, jitter, loss
const NETS := [["perfect", 0.0, 0.0, 0.0], ["wifi", 0.008, 0.02, 0.02], ["internet", 0.06, 0.04, 0.05], ["bad 4G", 0.2, 0.15, 0.2]]

func test_duel() -> void:
	var net: Array = NETS[shard % 4]
	var touches := 0
	var host_wins := 0
	var ev_wins := 0
	var car_sum := 0.0
	var worst_rival := 0.0
	var shared := 0
	for n in 4:
		var links := FakeLink.pair(n + 1, net[1], net[2], net[3])
		var g := duelists(links, n / 2)
		seed(shard * 100 + n)
		both(g, 4.0, false)
		ok(g[0].duel.versus and g[1].duel.versus, "%s %d: both start" % [net[0], n])
		ok(str(g[0].duel.track) == str(g[1].duel.track) and g[0].duel.track.size() > 30, "%s %d: same road" % [net[0], n])
		ok(absf(g[0].duel.clock - g[1].duel.clock) < 0.06 + net[1] + net[2] * 2.0, "%s %d: clocks agree within %.3f" % [net[0], n, absf(g[0].duel.clock - g[1].duel.clock)])
		var t := 0.0
		var gap_sum := 0.0
		var samples := 0
		var r := RandomNumberGenerator.new()
		r.seed = n
		var alive := true
		while t < 260.0 and (g[0].duel.verdict == "" or g[1].duel.verdict == ""):
			for i in 2:
				var m: Node = g[i]
				if m.state == m.State.PLAYING:
					var near: bool = not m.duel.rival.is_empty() and absf(m.duel.rival_at() - m.distance) < 14.0
					drive(m)
					if near and i == n % 2: # one of the two goes hunting
						m.player_vx = clampf((m.duel.rival["sx"] - m.player_x) * 7.0, -330.0, 330.0)
						if m.duel._touch_cd > 0.44:
							touches += 1
				m._process(DT)
				if alive and not sane(m):
					alive = false
					ok(false, "%s %d: impossible state" % [net[0], n])
			t += DT
			if g[0].state == g[0].State.PLAYING and g[1].state == g[1].State.PLAYING and not g[0].duel.rival.is_empty() and not g[1].duel.rival.is_empty():
				gap_sum += absf(g[0].duel.rival_at() - g[1].distance)
				samples += 1
				var owners := {}
				for tc in g[0].traffic:
					if tc.has("id") and not tc["mirror"]:
						owners[tc["id"]] = tc
				for tc in g[1].traffic:
					if owners.has(tc["id"]) and tc["mirror"] and not tc["wrecked"]:
						shared += 1
						car_sum += absf(g[0].duel.road_at(owners[tc["id"]]["y"]) - g[1].duel.road_at(tc["y"]))
		worst_rival = maxf(worst_rival, gap_sum / maxi(1, samples))
		ok(t < 260.0, "%s %d: race ends" % [net[0], n])
		var v := [g[0].duel.verdict, g[1].duel.verdict]
		ok(v == ["WIN", "LOSE"] or v == ["LOSE", "WIN"], "%s %d: both agree who won, got %s" % [net[0], n, v])
		host_wins += 1 if v[0] == "WIN" else 0
		ev_wins += 1 if (v[0] == "WIN") == (n < 2) else 0
		ok(int(g[0].save.data["best_score"]) == 0, "solo best score untouched")
		# Rematch needs both
		both(g, 1.0)
		g[0].duel.again()
		both(g, 1.5)
		ok(g[0].state == g[0].State.WIN, "%s %d: rematch waits for the friend" % [net[0], n])
		g[1].duel.again()
		both(g, 3.5)
		ok(g[0].duel.clock < 5.0 and g[1].duel.clock < 5.0 and g[0].duel.verdict == "" and g[0].distance > 1.0 and g[1].distance > 1.0, "%s %d: rematch runs" % [net[0], n])
		for m in g:
			done(m)
	print("BOT duel %s: host won %d, EV won %d of 4, %d contacts, %d shared-car frames, friend off by %.1f m, shared cars off by %.1f m" % [net[0], host_wins, ev_wins, touches, shared, worst_rival, car_sum / maxi(1, shared)])
	ok(shared > 200, "%s: the two games share traffic" % net[0])
	ok(car_sum / maxi(1, shared) < 6.0, "%s: shared cars are in the same place, off by %.1f m" % [net[0], car_sum / maxi(1, shared)])
	ok(worst_rival < 6.0, "%s: friend is drawn where they are, off by %.1f m" % [net[0], worst_rival])

	# Shoves arrive and hurt once
	var links2 := FakeLink.pair(9, net[1], net[2], 0.0)
	var h := duelists(links2)
	both(h, 4.0, false)
	for m in h:
		m.traffic.clear()
		m.hazards.clear()
		m.distance = 1000.0
		m.speed = 200.0
		m.spawn_timer = 99.0
		m.rear_spawn_timer = 99.0
		m.duel._track_i = 9999
	h[0].player_x = 200.0
	h[1].player_x = 260.0
	both(h, 0.7, false)
	h[1].distance = h[0].distance
	h[1].speed = h[0].speed
	h[0].player_x = 200.0
	h[1].player_x = 260.0
	h[1].player_vx = 0.0
	h[1].hearts = 5.0
	h[1].invuln_timer = 0.0
	h[0].player_vx = 400.0
	var pushed := 0.0
	for i in 60:
		if i < 14:
			h[0].player_vx = maxf(h[0].player_vx, 300.0) if h[0].duel._touch_cd <= 0.0 and h[0].duel._my_shove_age > 5.0 else h[0].player_vx
		both(h, DT * 1.5, false)
		pushed = maxf(pushed, h[1].player_x)
	ok(h[0].duel._my_shove_age < 3.0, "%s: a side slam is a shove" % net[0])
	ok(pushed > 285.0 and h[1].hearts < 5.0 and h[1].hearts >= 4.0, "%s: friend is knocked aside and hurt once, x %.0f hearts %.1f" % [net[0], pushed, h[1].hearts])
	# A wreck costs time, not the race
	h[1].invuln_timer = 0.0
	h[1].scrape_timer = 0.0
	h[1].hearts = 0.1
	h[1]._take_damage(1.0)
	ok(h[1].state == h[1].State.DYING, "wrecked")
	both(h, 3.0, false)
	ok(h[1].state == h[1].State.PLAYING and h[1].hearts > 0.0, "back on the road")
	h[1].energy = 0.0
	both(h, 3.0, false)
	ok(h[1].state == h[1].State.PLAYING and h[1].energy > 0.0, "empty tank is not the end")
	# Pausing stops only you
	var d0: float = h[0].distance
	var d1: float = h[1].distance
	h[0]._pause()
	both(h, 2.0)
	ok(h[0].distance == d0 and h[1].distance > d1 + 50.0, "%s: pausing stops only you" % net[0])
	h[0]._resume()
	both(h, 2.0)
	ok(h[0].state == h[0].State.PLAYING and h[0].duel.racing(), "back in the same race")
	# Friend vanishes: silence, or a clean goodbye
	if shard % 2 == 0:
		h[1]._go_home()
	else:
		links2[1].other = null
		links2[0].other = null
	both([h[0]], 12.0)
	ok(h[0].duel.link == null and h[0].duel.versus and h[0].duel.rival.is_empty(), "%s: notices the friend left" % net[0])
	for tc in h[0].traffic:
		ok(not tc.get("mirror", false), "keeps the traffic")
	h[0].distance = 7499.0
	h[0].invuln_timer = 9.0
	both([h[0]], 1.0)
	ok(h[0].state == h[0].State.WIN and h[0].duel.verdict == "ALONE", "finishes alone")
	h[0]._go_home()
	h[0]._start_run(3)
	steps(h[0], 1.0)
	ok(not h[0].duel.versus and h[0].state == h[0].State.PLAYING, "solo works afterwards")
	for m in h:
		done(m)

# ─── UP TO FIVE ───────────────────────────────────────────────────────────────

func packers(links: Array) -> Array:
	var out: Array = []
	for i in links.size():
		var m := Main.instantiate()
		root.add_child(m)
		m.set_process(false)
		m.sfx.enabled = false
		m.car_id = ["volt_hatch", "pony_gt"][i % 2]
		m.state = m.State.LOBBY
		m.duel.enter_pack(links[i])
		out.append(m)
	return out

func pack_race(g: Array, limit: float, what: String) -> float:
	var t := 0.0
	var alive := true
	while t < limit and g.any(func(m): return m.duel.verdict == ""):
		for m in g:
			if m.state == m.State.PLAYING:
				drive(m)
			m._process(DT)
			if alive and not sane(m):
				alive = false
				ok(false, "%s: impossible state" % what)
		t += DT
	return t

func test_pack() -> void:
	var net: Array = NETS[shard % 4]
	for last_one in [false, true]:
		var what := "%s %s" % [net[0], "last one" if last_one else "race"]
		var count := 5 if not last_one else 3 + shard % 2
		var links := FakePack.group(count, shard + 1, net[1], net[2], net[3])
		var g := packers(links)
		seed(shard * 10 + int(last_one))
		both(g, 1.0, false)
		ok(g.all(func(m): return not m.duel.versus and m.duel.phase == m.duel.Phase.PACK), what + ": nobody starts before the opener says so")
		g[1].duel.tap("vs_go")
		both(g, 0.5, false)
		ok(not g[1].duel.versus, what + ": only the opener can start")
		g[0].duel.want_knockout = last_one
		g[0].duel.tap("vs_go")
		both(g, 3.0, false)
		ok(g.all(func(m): return m.duel.versus and m.duel.pack and m.duel.knockout == last_one), what + ": everyone starts")
		ok(g.all(func(m): return str(m.duel.track) == str(g[0].duel.track)), what + ": same road")
		ok(g.all(func(m): return m.duel.rivals.size() == count - 1), what + ": everyone sees everyone")
		var spots := {}
		for m in g:
			spots[snappedf(m.player_x, 1.0)] = true
		ok(g.all(func(m): return absf(m.duel.clock - g[0].duel.clock) < 0.06 + net[1] + net[2] * 2.0), what + ": clocks agree")
		var off := 0.0
		var cars := 0.0
		var samples := 0
		var shared := 0
		var t := 0.0
		var limit := 420.0
		var alive := true
		while t < limit and g.any(func(m): return m.duel.verdict == ""):
			for m in g:
				if m.state == m.State.PLAYING:
					drive(m)
				m._process(DT)
				if alive and not sane(m):
					alive = false
					ok(false, what + ": impossible state")
			t += DT
			if int(t / DT) % 20 == 0:
				for i in count:
					for k in count:
						if i != k and g[i].state == g[i].State.PLAYING and g[k].state == g[k].State.PLAYING and g[i].duel.rivals.has(k):
							off += absf(g[i].duel.at_of(g[i].duel.rivals[k]) - g[k].distance)
							samples += 1
							for tc in g[i].traffic:
								if bool(tc.get("mirror", false)) and int(tc.get("net_from", -1)) == k and not tc["wrecked"]:
									for real in g[k].traffic:
										if real.get("id", -1) == tc["id"] and not real["mirror"]:
											cars += absf(g[i].duel.road_at(tc["y"]) - g[k].duel.road_at(real["y"]))
											shared += 1
		ok(t < limit, what + ": ends")
		var places := g.map(func(m): return m.duel.place)
		var want := range(1, count + 1)
		var sorted := places.duplicate()
		sorted.sort()
		ok(sorted == want, "%s: everyone has their own place, got %s" % [what, places])
		both(g, 1.0, false)
		var order: Array = g[0].duel.standings()
		ok(g.all(func(m): return m.duel.standings() == order), "%s: all show the same order, %s" % [what, g.map(func(m): return m.duel.standings())])
		ok(range(count).all(func(i): return order[places[i] - 1] == i), "%s: the order fits the places" % what)
		ok(g.filter(func(m): return m.duel.verdict == "WIN").size() == 1, what + ": one winner")
		off /= maxi(1, samples)
		cars /= maxi(1, shared)
		print("BOT pack %s: %d cars, %.0f s, places %s, others off by %.1f m, shared cars off by %.1f m in %d looks" % [what, count, t, places, off, cars, shared])
		ok(off < 6.0, "%s: others are drawn where they are, off by %.1f m" % [what, off])
		ok(shared > 20 and cars < 6.0, "%s: shared cars are in the same place, off by %.1f m" % [what, cars])
		# Again: needs all who are still there
		for i in range(1, count):
			g[i].duel.again()
		both(g, 1.0, false)
		ok(g[1].duel.verdict != "" and g[1].duel.my_ready, what + ": again waits for the last one")
		g[0].duel.again()
		both(g, 4.0, false)
		ok(g.all(func(m): return m.duel.verdict == "" and m.duel.clock < 6.0 and m.duel.rivals.size() == count - 1), what + ": again runs")
		# The opener leaves, then another one falls silent
		for m in g:
			m.invuln_timer = 60.0
		both(g, 3.0)
		g[0]._go_home()
		done(g[0])
		var rest := g.slice(1)
		both(rest, 1.0)
		ok(rest.all(func(m): return m.duel.racing() and not m.duel.rivals.has(0) and m.duel.rivals.size() == count - 2), what + ": the opener left and the others race on")
		var quiet: Node = rest.pop_back()
		links[count - 1].all = {} # nothing it sends arrives any more
		for l in links.slice(1, count - 1):
			l.all.erase(count - 1)
		both(rest, 12.0)
		ok(rest.all(func(m): return not m.duel.rivals.has(count - 1)), what + ": silence counts as leaving")
		if rest.size() > 1:
			for i in rest.size():
				rest[i].invuln_timer = 60.0
				rest[i].hearts = 5.0
				rest[i].energy = 90.0
				if not last_one:
					rest[i].distance = 7000.0 - 60.0 * float(i)
			if not last_one:
				pack_race(rest, 60.0, what)
				sorted = rest.map(func(m): return m.duel.place)
				sorted.sort()
				ok(sorted == range(1, rest.size() + 1), "%s: those left get places, %s" % [what, sorted])
			else:
				for i in rest.size() - 1:
					rest[i].invuln_timer = 0.0
					rest[i].scrape_timer = 0.0
					rest[i].hearts = 0.1
					rest[i]._take_damage(3.0)
					both(rest, 3.0)
				both(rest, 1.0)
				ok(rest[-1].duel.verdict == "WIN" and rest[-1].duel.place == 1, "%s: the last one driving wins, %s" % [what, rest.map(func(m): return [m.duel.verdict, m.duel.place])])
		for m in rest:
			m._go_home()
			done(m)
		done(quiet)
	# A missile goes to the next one ahead, a shove to the one beside you
	var h := packers(FakePack.group(3, 9, net[1], net[2], 0.0))
	both(h, 0.5, false)
	h[0].duel.tap("vs_go")
	both(h, 4.0, false)
	for i in 3:
		h[i].traffic.clear()
		h[i].hazards.clear()
		h[i].distance = 1000.0 + 60.0 * float(i)
		h[i].speed = 200.0
		h[i].spawn_timer = 99.0
		h[i].rear_spawn_timer = 99.0
		h[i].duel._track_i = 9999
		h[i].invuln_timer = 0.0
		h[i].hearts = 5.0
	for i in 40:
		for m in h:
			m.speed = 200.0
		both(h, DT, false)
	ok(h.map(func(m): return m.duel.place_now()) == [3, 2, 1], "places while driving, %s" % str(h.map(func(m): return m.duel.place_now())))
	ok(h[0].duel.behind() and h[1].duel.behind() and not h[2].duel.behind(), "only the first has nobody to aim at")
	h[0].duel.launch()
	both(h, 0.6, false)
	ok(not h[1].duel.incoming.is_empty() and h[2].duel.incoming.is_empty(), "a missile goes to the next one ahead")
	both(h, 4.0, false)
	ok(h[0].duel.outgoing.is_empty() and h[1].duel.incoming.is_empty() and h[2].hearts == 5.0, "and the first car is left alone")
	for m in h:
		m._go_home()
		done(m)
	# Rubbish and random taps never break it
	var r := RandomNumberGenerator.new()
	r.seed = shard
	var j := packers(FakePack.group(4, 3, net[1], net[2], net[3]))
	both(j, 0.5, false)
	j[0].duel.tap("vs_go")
	for i in 1500:
		for k in 4:
			var bytes := PackedByteArray()
			for n in r.randi_range(1, 90):
				bytes.append(r.randi_range(0, 255) if n > 0 else r.randi_range(0, 12))
			if j[k].duel.link != null and int(bytes[0]) != 9: # BYE would simply end it
				j[k].duel.link._mail.append([r.randi_range(0, 6), bytes])
			if j[k].state == j[k].State.PLAYING:
				drive(j[k])
			j[k]._process(DT)
	ok(j.all(func(m): return sane(m) and m.duel.versus), "rubbish is thrown away")
	for m in j:
		m._go_home()
		done(m)

# Real sockets on this computer: find an open race, join it, five at once.
func test_packwire() -> void:
	var g: Array = []
	for i in 6:
		var m := Main.instantiate()
		root.add_child(m)
		m.set_process(false)
		m.sfx.enabled = false
		m.state = m.State.LOBBY
		m.duel.my_id = 2000 + i
		g.append(m)
	var a: Node = g[0]
	var open = a.duel.NetPack.new()
	open.open(2000, 0, 5, 47850, 47840)
	a.duel.enter_pack(open)
	var ask: Array[String] = ["127.0.0.1:47840"]
	for i in range(1, 6):
		var lan = a.duel.NetLan.new()
		lan.open(2000 + i, i % 2, 5, 47860 + i * 20, 47841 + i, ask)
		g[i].duel.link = lan
		g[i].duel.phase = g[i].duel.Phase.WIFI
	ok(await wait_for(func(): return g.slice(1).all(func(m): return m.duel.link.packs.has(2000)), 6.0, g), "pack: everyone sees the open race")
	for i in range(1, 5):
		g[i].duel.tap("vs_pack_2000")
	ok(await wait_for(func(): return a.duel.link.ready() and a.duel.link.roster.size() == 5, 8.0, g), "pack: five are in and all connected")
	g[5].duel.tap("vs_pack_2000")
	ok(await wait_for(func(): return g[5].duel.notice == "RACE IS FULL", 6.0, g), "pack: number six is told it is full, got '%s'" % g[5].duel.notice)
	# One leaves the lobby and number six takes the place
	g[2]._go_home()
	ok(await wait_for(func(): return a.duel.link.roster.size() == 4 and a.duel.link.ready(), 8.0, g), "pack: someone leaves the lobby")
	g[5].duel._open_pack({"ip": "127.0.0.1", "port": a.duel.link._port})
	ok(await wait_for(func(): return a.duel.link.roster.size() == 5 and a.duel.link.ready(), 8.0, g), "pack: and someone else comes")
	var five := [g[0], g[1], g[3], g[4], g[5]]
	a.duel.tap("vs_go")
	ok(await wait_for(func(): return five.all(func(m): return m.duel.versus and m.distance > 30.0 and m.duel.rivals.size() == 4), 12.0, five), "pack: all five race")
	var numbers := {}
	for m in five:
		numbers[m.duel.slot] = true
	ok(numbers.size() == 5, "pack: five different numbers")
	g[2].duel._open_pack({"ip": "127.0.0.1", "port": a.duel.link._port})
	ok(await wait_for(func(): return g[2].duel.notice == "RACE IS FULL", 7.0, g), "pack: nobody joins during a race, got '%s'" % g[2].duel.notice)
	# The opener leaves: the others stay connected
	a._go_home()
	var four := [g[1], g[3], g[4], g[5]]
	ok(await wait_for(func(): return four.all(func(m): return m.duel.racing() and m.duel.rivals.size() == 3), 9.0, four), "pack: the opener leaves and four race on")
	ok(four.filter(func(m): return m.duel.link.is_host).size() == 1, "pack: exactly one leads the clock")
	for m in g:
		m._go_home()
		done(m)
	# The opener closes the lobby
	var x := Main.instantiate()
	var y := Main.instantiate()
	for m in [x, y]:
		root.add_child(m)
		m.set_process(false)
		m.sfx.enabled = false
		m.state = m.State.LOBBY
	x.duel.my_id = 1
	y.duel.my_id = 2
	x.duel._open_pack()
	y.duel._open_pack({"ip": "127.0.0.1", "port": x.duel.link._port})
	ok(await wait_for(func(): return x.duel.link.ready(), 6.0, [x, y]), "pack: two are enough")
	x._go_home()
	ok(await wait_for(func(): return y.duel.notice == "RACE CLOSED" and y.duel.phase == y.duel.Phase.WIFI, 8.0, [y]), "pack: the lobby closes, got '%s'" % y.duel.notice)
	for m in [x, y]:
		m._go_home()
		done(m)
	# The same over the internet program, with a code
	var port := 47791
	var pid := OS.create_process("python3", [ProjectSettings.globalize_path("res://server/relay.py"), "--port", str(port)])
	OS.set_environment("RR_RELAY", "ws://127.0.0.1:%d" % port)
	await create_timer(1.0).timeout
	g = []
	for i in 6:
		var m := Main.instantiate()
		root.add_child(m)
		m.set_process(false)
		m.sfx.enabled = false
		m.duel.my_id = 3000 + i
		m.car_id = ["volt_hatch", "pony_gt"][i % 2]
		g.append(m)
	a = g[0]
	a.duel.open_lobby()
	a.duel.tap("vs_online")
	a.duel.tap("vs_room")
	ok(await wait_for(func(): return a.duel.share_url() != "", 5.0, g), "room: the opener gets a code and a link")
	var code: String = a.duel.link.code
	for i in range(1, 5):
		ok(g[i].duel.join_link(code), "room: the link opens")
	ok(await wait_for(func(): return a.duel.link.ready() and a.duel.link.roster.size() == 5 and g.slice(1, 5).all(func(m): return m.duel.phase == m.duel.Phase.PACK and m.duel.link.roster.size() == 5), 6.0, g), "room: five are in and know each other")
	g[5].duel.join_link(code)
	ok(await wait_for(func(): return g[5].duel.link == null, 6.0, g) and g[5].duel.notice == "RACE IS FULL", "room: number six is told, got '%s'" % g[5].duel.notice)
	a.duel.want_knockout = true
	a.duel.tap("vs_go")
	five = g.slice(0, 5)
	ok(await wait_for(func(): return five.all(func(m): return m.duel.versus and m.duel.knockout and m.distance > 60.0 and m.duel.rivals.size() == 4), 12.0, five), "room: all five race")
	ok(five.all(func(m): return m.duel.people.size() == 5 and range(5).all(func(k): return m.duel.car_of(k) == k % 2)), "room: everyone knows the cars")
	var worst := 0.0
	for m in five:
		for who in m.duel.rivals:
			worst = maxf(worst, absf(m.duel.at_of(m.duel.rivals[who]) - five.filter(func(q): return q.duel.slot == who)[0].distance))
	ok(worst < 10.0, "room: cars are where they should be, off by %.1f m" % worst)
	a._go_home()
	ok(await wait_for(func(): return five.slice(1).all(func(m): return m.duel.racing() and m.duel.rivals.size() == 3), 6.0, five.slice(1)), "room: the opener leaves and four race on")
	OS.kill(pid)
	ok(await wait_for(func(): return five.slice(1).all(func(m): return m.duel.link == null and m.duel.versus), 8.0, five.slice(1)), "room: the program stops and everyone drives on alone")
	for m in g:
		m._go_home()
		done(m)
	OS.set_environment("RR_RELAY", NOWHERE)

# Two ordinary drivers, to see if either team is favoured and if races stay close.
func test_balance() -> void:
	var total := 10
	var ev := 0
	var swaps := 0
	var end_gap := 0.0
	var touches := 0
	for n in total:
		var g := duelists(FakeLink.pair(shard * 50 + n, 0.03, 0.02, 0.02), n % 2)
		seed(shard * 50 + n)
		var r := RandomNumberGenerator.new()
		r.seed = shard * 50 + n
		var lane := [1, 2]
		var look := [0.0, 0.0]
		var ahead := 0
		var t := 0.0
		while t < 260.0 and (g[0].duel.verdict == "" or g[1].duel.verdict == ""):
			for i in 2:
				var m: Node = g[i]
				look[i] -= DT
				if look[i] <= 0.0:
					look[i] = r.randf_range(0.3, 0.65)
					lane[i] = pick_lane(m) if r.randf() < 0.8 else r.randi_range(0, 3)
				if m.state == m.State.PLAYING:
					steer(m, lane[i])
					if m.boost >= 60.0 and r.randf() < 0.01:
						m._try_activate_boost()
					touches += 1 if m.duel._touch_cd > 0.445 else 0
				m._process(DT)
			t += DT
			var gap: float = g[0].distance - g[1].distance
			if absf(gap) > 3.0 and int(signf(gap)) != ahead:
				swaps += 1 if ahead != 0 else 0
				ahead = int(signf(gap))
		ok(g[0].duel.verdict != "" and g[1].duel.verdict != "" and g[0].duel.verdict != g[1].duel.verdict, "race %d ends with one winner" % n)
		ev += 1 if (g[0].duel.verdict == "WIN") == (g[0].car_id == "volt_hatch") else 0
		end_gap += absf(g[0].duel.my_finish - g[1].duel.my_finish)
		for m in g:
			done(m)
	print("BOT balance: EV won %d of %d, lead changed %.1f times a race, %.1f contacts, won by %.1fs on average" % [ev, total, float(swaps) / total, float(touches) / total, end_gap / total])

# Random and damaged packets, random taps, app switching and drop-outs, all at once.
func test_junk() -> void:
	for n in 5:
		var id := shard * 5 + n
		var r := RandomNumberGenerator.new()
		r.seed = id
		seed(id)
		var links := FakeLink.pair(id, 0.05, 0.1, 0.1)
		var g := duelists(links)
		var last: Array[PackedByteArray] = []
		var good := true
		for i in 5000:
			for k in 2:
				var m: Node = g[k]
				if m.state == m.State.PLAYING:
					drive(m)
				m._process(DT if r.randf() < 0.97 else r.randf_range(0.0, 1.5))
				if not sane(m):
					ok(false, "seed %d frame %d: impossible state" % [id, i])
					good = false
			if not good:
				break
			for l in links:
				if l._flying.size() > 0 and r.randf() < 0.1:
					last.append(l._flying[-1][1].duplicate())
					if last.size() > 40:
						last.pop_front()
			if r.randf() < 0.25:
				var junk := PackedByteArray()
				if r.randf() < 0.5 and last.size() > 0: # a real packet with damage
					junk = last[r.randi_range(0, last.size() - 1)].duplicate()
					for c in r.randi_range(1, 4):
						junk[r.randi_range(1, junk.size() - 1) if junk.size() > 1 else 0] = r.randi_range(0, 255)
					if junk[0] == 1 or junk[0] == 9: # those two are allowed to hang up
						junk[0] = 3
				else:
					junk.resize(r.randi_range(1, 400))
					for c in junk.size():
						junk[c] = r.randi_range(0, 255)
					junk[0] = r.randi_range(2, 8)
				links[r.randi_range(0, 1)]._receive(junk)
			var m: Node = g[r.randi_range(0, 1)]
			var x := r.randf()
			if x < 0.02:
				touch(m, true, Vector2(r.randf_range(0, 540), r.randf_range(0, 900)), r.randi_range(0, 3))
			elif x < 0.024:
				m._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
			elif x < 0.06:
				m._resume()
			elif x < 0.062:
				m.distance = minf(7400.0, m.distance + 900.0)
			elif x < 0.08:
				m.duel.again()
		ok(good, "seed %d survived" % id)
		ok(g[0].duel.link != null, "seed %d: junk never ends a race" % id)
		links[0].close()
		both(g, 1.0)
		for m in g:
			m._go_home()
			done(m)
	# Different versions of the game say so and stay in the lobby
	var pair := FakeLink.pair(1, 0.01, 0.0, 0.0)
	var v := duelists(pair)
	pair[0].inbox.append(PackedByteArray([1, 99, 0, 0, 0, 0, 0]))
	v[0]._process(DT)
	ok(v[0].duel.notice == "UPDATE BOTH GAMES" and v[0].state == v[0].State.LOBBY, "version mismatch is explained")
	for m in v:
		m._go_home()
		done(m)

# The real thing: actual sockets on this computer, for same Wi-Fi and for the relay.
func wait_for(what: Callable, seconds: float, g: Array) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		for m in g:
			m._process(DT)
		if what.call():
			return true
		await create_timer(DT).timeout
	return false

func test_wire() -> void:
	var g: Array = []
	for i in 2:
		var m := Main.instantiate()
		root.add_child(m)
		m.set_process(false)
		m.sfx.enabled = false
		m.state = m.State.LOBBY
		m.duel.my_id = 1000 + i
		g.append(m)
	var a: Node = g[0]
	var b: Node = g[1]
	for both_tap in [false, true]:
		for i in 2:
			g[i].duel.leave()
			g[i].state = g[i].State.LOBBY
			var lan = a.duel.NetLan.new()
			var other_port: Array[String] = ["127.0.0.1:%d" % (47711 + (1 - i) * 10)]
			lan.open(1000 + i, i, 1, 47710 + i * 10, 47711 + i * 10, other_port)
			g[i].duel.link = lan
			g[i].duel.phase = g[i].duel.Phase.WIFI
		ok(await wait_for(func(): return a.duel.link.found.has(1001) and b.duel.link.found.has(1000), 6.0, g), "wifi: both see each other")
		b.duel.tap("vs_join_1000")
		if both_tap:
			a.duel.tap("vs_join_1001")
		ok(await wait_for(func(): return a.duel.versus and b.duel.versus and a.distance > 1.0 and b.distance > 1.0 and not a.duel.rival.is_empty() and not b.duel.rival.is_empty(), 8.0, g), "wifi: race starts, both tapped: %s" % both_tap)
		ok(a.duel.link != null and b.duel.link != null and a.duel.link.is_host != b.duel.link.is_host, "wifi: exactly one host")
		b._go_home()
		ok(await wait_for(func(): return a.duel.link == null, 8.0, [a]), "wifi: goodbye arrives")
		a._go_home()

	var port := 47790
	var pid := OS.create_process("python3", [ProjectSettings.globalize_path("res://server/relay.py"), "--port", str(port)])
	OS.set_environment("RR_RELAY", "ws://127.0.0.1:%d" % port)
	await create_timer(1.0).timeout
	a.duel.open_lobby()
	ok(a.duel.phase == a.duel.Phase.CHOOSE, "online is offered when a relay is set")
	a.duel.tap("vs_new")
	ok(await wait_for(func(): return a.duel.link.code != "", 6.0, [a]), "relay: gives a code")
	b.duel.open_lobby()
	b.duel._open_online("BBBB" if a.duel.link.code != "BBBB" else "CCCC")
	ok(await wait_for(func(): return b.duel.notice == "NO SUCH RACE", 6.0, g), "relay: wrong code is explained, got '%s'" % b.duel.notice)
	b.duel.tap("vs_type")
	for ch in a.duel.link.code:
		b.duel.tap("vs_key_" + ch)
	ok(await wait_for(func(): return a.duel.versus and b.duel.versus and a.distance > 60.0 and b.distance > 60.0 and not a.duel.rival.is_empty(), 12.0, g), "relay: race runs")
	ok(a.duel.link != null and a.duel.link.is_host and absf(a.duel.rival_at() - b.distance) < 8.0, "relay: friend is where they should be")
	b._go_home()
	ok(await wait_for(func(): return a.duel.link == null and a.duel.versus, 8.0, [a]), "relay: friend leaving is noticed")
	a._go_home()
	# A link: the friend arrives while you are still in the chat app, for longer than a silence is allowed
	a.duel.open_lobby()
	a.duel.tap("vs_new")
	ok(await wait_for(func(): return a.duel.share_url() != "", 6.0, [a]), "link: there is one")
	var link_url: String = a.duel.share_url()
	var shape := RegEx.create_from_string("^https://[a-z.]+/games/rager/race#[BCDFGHJKLMNPQRSTVWXZ]{4}-(VOLT|PONY)-[1-9][0-9]$")
	ok(shape.search(link_url) != null, "link: " + link_url)
	for bad: String in ["", "ABCD", "BBB", "BBBBB", "'+1+'", "BB B"]:
		ok(not b.duel.join_link(bad), "link: '%s' is no code" % bad)
	ok(b.duel.join_link(link_url.get_slice("#", 1).left(4).to_lower()), "link: opens the room")
	await wait_for(func(): return false, 12.0, [b])
	ok(b.duel.phase == b.duel.Phase.MEET and b.duel.away(), "link: the friend waits for you")
	b.queue_redraw()
	ok(await wait_for(func(): return a.duel.versus and b.duel.versus and a.distance > 60.0 and b.distance > 60.0, 14.0, g), "link: you come back and the race runs")
	b._go_home()
	await wait_for(func(): return a.duel.link == null, 8.0, [a])
	a._go_home()
	# Anyone
	a.duel.open_lobby()
	a.duel.tap("vs_online")
	ok(await wait_for(func(): return a.duel.link != null and a.duel.link.looking == 0, 6.0, [a]), "anyone: the menu knows that nobody is looking")
	a.duel.tap("vs_any")
	b.duel.open_lobby()
	b.duel.tap("vs_online")
	ok(await wait_for(func(): return b.duel.link != null and b.duel.link.looking == 1, 6.0, g), "anyone: the other sees one person looking")
	b.duel.tap("vs_any")
	ok(await wait_for(func(): return a.duel.versus and b.duel.versus and a.distance > 60.0 and b.distance > 60.0 and not a.duel.rival.is_empty() and not b.duel.rival.is_empty(), 12.0, g), "anyone: race runs")
	ok(a.duel.link != null and b.duel.link != null and a.duel.link.is_host and not b.duel.link.is_host and absf(a.duel.rival_at() - b.distance) < 8.0, "anyone: one host, and both are where they should be")
	b._go_home()
	ok(await wait_for(func(): return a.duel.link == null and a.duel.versus, 8.0, [a]), "anyone: leaving is noticed")
	a._go_home()
	for i in 6: # in and out of the menu, quickly
		a.duel.open_lobby()
		for id: String in ["vs_online", "vs_any", "vs_type", "vs_online", "vs_any"]:
			a.duel.tap(id)
			await wait_for(func(): return false, 0.05 * float(i % 3), [a])
		a._go_home()
	ok(a.duel.link == null and a.repairs == 0, "anyone: changing your mind is fine")
	OS.kill(pid)
	await create_timer(0.3).timeout
	a.duel.open_lobby()
	a.duel.tap("vs_online")
	a.duel.tap("vs_new")
	ok(await wait_for(func(): return a.duel.notice == "NO INTERNET", 10.0, [a]), "relay down is explained, got '%s'" % a.duel.notice)
	a.duel.tap("vs_online")
	a.duel.tap("vs_any")
	ok(await wait_for(func(): return a.duel.notice == "NO INTERNET", 10.0, [a]) and a.duel.phase == a.duel.Phase.ONLINE, "and so it is for anyone, on the same screen")
	for m in g:
		m._go_home()
		done(m)

# Every clip goes through the real mixer until it has looped or ended. On the Mac, run_all.sh runs
# this and "memory" under Guard Malloc, where reading one byte too far is an instant crash.
func test_sound() -> void:
	var fx: Node = load("res://scripts/sound_fx.gd").new()
	root.add_child(fx)
	await process_frame
	var loops: Array = [fx._ev_loop, fx._gas_loop, fx._tire.stream]
	loops.append_array(fx._music_clips.values())
	for wav: AudioStreamWAV in loops:
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			continue
		var frames := wav.data.size() / 2
		ok(wav.loop_end < frames, "loop end %d is inside a clip of %d" % [wav.loop_end, frames])
		ok(wav.data.decode_s16(wav.loop_end * 2) == wav.data.decode_s16(0), "loop joins without a click")
	for mode in [1, 2, 3]:
		fx._music.pitch_scale = 9.37
		fx.set_music(mode)
		var i := 0
		for id: String in fx.SWEEPS:
			i += 1
			fx.play(id)
			fx.set_engine(true, i * 0.07, i % 2 == 0, i % 3 == 0, i % 5 < 3)
			await create_timer(0.05).timeout
		ok(true, "music %d looped" % mode)
	for i in 60: # phone calls, app switches and the mute button, mid-sound
		fx.set_suspended(i % 3 == 0)
		fx.enabled = i % 7 != 0
		fx.set_music(i % 4)
		fx.set_engine(i % 5 != 0, 0.8, i % 2 == 0, false, true)
		fx.play("damage")
		await create_timer(0.01).timeout
	fx.free()
	ok(true, "survived app switching")

# Whole races with sound on, thrown away and restarted.
func test_memory() -> void:
	for run in 3:
		var m := game(500 + shard * 10 + run, "pony_gt" if run % 2 == 0 else "volt_hatch")
		m.sfx.enabled = true
		m.sfx._music.pitch_scale = 6.0
		var t := 0
		while m.state != m.State.WIN and m.state != m.State.EMPTY and t < 60 * 150:
			drive(m)
			m._process(DT)
			t += 1
			if t % 60 == 0:
				await process_frame
			if t % 1500 == 0:
				m._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
				m.state = m.State.PLAYING if m.state == m.State.PAUSED else m.state
				m.sfx.set_suspended(false)
		ok(m.state == m.State.WIN or m.state == m.State.EMPTY, "race ends, with sound")
		done(m)

# No car may ever be seen inside another. Counts frames where two drawn cars overlap by more than a
# few pixels both ways, over whole races with a sloppy driver who bumps into everything.
func overlaps(m: Node) -> Array:
	var cars: Array = [["you", m.player_x, m.player_y, 36.0, 68.0]]
	if m.boss.get("active", false):
		cars.append(["boss", m.boss["x"], m.boss["y"], m.boss["w"], m.boss["h"]])
	for tc in m.traffic:
		cars.append(["wreck" if tc["wrecked"] else "car", tc["x"], tc["y"], tc["w"], tc["h"]])
	var out: Array = []
	for i in cars.size():
		for j in i:
			var a: Array = cars[i]
			var b: Array = cars[j]
			var ox: float = (a[3] + b[3]) * 0.5 - absf(a[1] - b[1])
			var oy: float = (a[4] + b[4]) * 0.5 - absf(a[2] - b[2])
			if ox > 6.0 and oy > 8.0:
				out.append([b[0] + "/" + a[0], minf(ox, oy)])
	return out

func test_solid() -> void:
	var frames := 0
	var seen := {}
	var deepest := {}
	for run in 14:
		var id := shard * 100 + run
		var m := game(id, "pony_gt" if run % 2 == 0 else "volt_hatch")
		m.style_mode = "VECTOR" if run % 4 < 2 else "SYNTH"
		var r := RandomNumberGenerator.new()
		r.seed = id
		var lane := 1
		var t := 0
		while m.state != m.State.WIN and t < 60 * 100:
			if t % 40 == 0:
				lane = r.randi_range(0, 3)
				if m.traffic.size() > 0 and r.randf() < 0.6: # aim at somebody
					lane = m._nearest_lane(m.traffic[r.randi_range(0, m.traffic.size() - 1)]["x"])
			if m.state == m.State.PLAYING:
				m.hearts = maxf(m.hearts, 3.0)
				m.energy = 80.0
				steer(m, lane)
				m.drag_throttle = [0.9, 0.4, -0.5][(t / 200) % 3]
				if r.randf() < 0.004:
					m._try_activate_boost()
			m._process(DT)
			t += 1
			if m.state == m.State.PLAYING:
				frames += 1
				for o in overlaps(m):
					seen[o[0]] = int(seen.get(o[0], 0)) + 1
					deepest[o[0]] = maxf(deepest.get(o[0], 0.0), o[1])
		done(m)
	print("BOT solid: %d frames, overlapping %s, deepest %s" % [frames, seen, deepest])
	var total := 0
	for k in seen:
		total += seen[k]
	ok(total * 1000 <= frames, "cars pass through each other in %d of %d frames" % [total, frames])

# SHARD 0: rules, saves and the nitro button. SHARDs 1 to 4: a person-like driver on three levels each.
func test_levels() -> void:
	var levels: Array = load("res://scripts/game_data.gd").LEVELS
	if shard > 0:
		for lv in range((shard - 1) * 3, shard * 3):
			var won := 0
			var boss := 0
			var hearts := 0.0
			var secs := 0.0
			for run in 8:
				var m := Main.instantiate()
				root.add_child(m)
				m.set_process(false)
				m.sfx.enabled = false
				m.save.data["levels"] = "333333333333"
				m.car_id = "pony_gt" if run % 2 else "volt_hatch"
				m._pick_level(lv)
				m._start_run(lv * 50 + run)
				ok(is_equal_approx(m.stage_len, levels[lv]["length"]) and m.style_mode == levels[lv]["look"], "level %d is itself" % (lv + 1))
				var r := RandomNumberGenerator.new()
				r.seed = run
				var lane := 1
				var t := 0
				while m.state != m.State.WIN and m.state != m.State.EMPTY and t < 60 * 200:
					if m.state == m.State.PLAYING:
						if t % 28 == 0:
							lane = pick_lane(m) if r.randf() < 0.8 else r.randi_range(0, 3)
						steer(m, lane)
						if m.boost >= 99.0 and r.randf() < 0.01:
							m._try_activate_boost()
					m._process(DT)
					t += 1
				ok(m.state == m.State.WIN or m.state == m.State.EMPTY, "level %d ends" % (lv + 1))
				if m.state == m.State.WIN:
					won += 1
					hearts += m.hearts
					ok(m.save.level_stars(lv) == 3 and m.boss_spawned, "level %d keeps its best stars and has a boss" % (lv + 1))
				boss += 1 if m.boss_defeated else 0
				secs += t * DT
				done(m)
			print("BOT level %d: %d/8 finished, boss beaten %d, %.1f hearts left, %.0f s" % [lv + 1, won, boss, hearts / maxf(1.0, won), secs / 8.0])
			ok(won >= 5, "level %d can be finished (%d of 8)" % [lv + 1, won])
		return

	# Old saves, broken saves and unlocking
	var s := SaveManager.new("user://lv/")
	s.data["levels"] = ""
	ok(s.level_open(0) and not s.level_open(1) and s.level_stars(5) == 0 and s.level_stars(-1) == 0, "a new player starts at level 1")
	s.set_level_stars(0, 2)
	ok(s.level_open(1) and not s.level_open(2) and s.data["levels"] == "2", "one star opens the next level")
	s.set_level_stars(0, 1)
	ok(s.level_stars(0) == 2, "a worse race keeps the better stars")
	s.set_level_stars(3, 9)
	ok(s.data["levels"] == "2003", "stars stay between 0 and 3")
	for junk: String in ["99999", "-1-2", "abc", "3 3", ""]:
		s.data["levels"] = junk
		for i in 14:
			ok(s.level_stars(i) >= 0 and s.level_stars(i) <= 3, "junk level save is harmless")
	DirAccess.make_dir_recursive_absolute("user://lv")
	var f := FileAccess.open("user://lv/save.json", FileAccess.WRITE)
	f.store_string("{\"best_stars\":3,\"coins\":55,\"runs\":9}")
	f.close()
	s = SaveManager.new("user://lv/")
	ok(s.level_stars(0) == 3 and s.level_open(1) and int(s.data["coins"]) == 55, "an old save keeps its stars and coins")

	var m := game()
	for bad: int in [-1, 12, 99]:
		m._pick_level(bad)
		ok(m.level >= 0 and m.level < levels.size(), "no such level")
	m.save.data["levels"] = ""
	m.level = 0
	m._pick_level(4)
	ok(m.level == 0, "a locked level stays locked")

	# Nitro: one tap, either corner, and it never takes the steering away
	m.save.data["nitro_left"] = true
	m.boost = 60.0
	var o := Vector2(m._ox(), 0.0)
	touch(m, true, Vector2(420, 900) + o, 0)
	touch(m, true, m._nitro_center() + o, 1)
	ok(m.boosting and m.pointer_id == 0, "second thumb fires nitro, first keeps steering")
	touch(m, false, m._nitro_center() + o, 1)
	touch(m, false, Vector2(420, 900) + o, 0)
	m.boosting = false
	m.boost = 60.0
	touch(m, true, m._nitro_center() + o, 0)
	ok(m.boosting and m.pointer_id == 0, "one thumb can fire it and carry on steering")
	touch(m, false, m._nitro_center() + o, 0)
	m.boosting = false
	m.boost = 10.0
	touch(m, true, m._nitro_center() + o, 0)
	ok(not m.boosting and m.pointer_id == 0, "an empty button still steers")
	touch(m, false, m._nitro_center() + o, 0)
	touch(m, true, Vector2(60, 700) + o, 0)
	ok(m._nitro_center().x > 270.0, "button moves away from a left thumb")
	touch(m, false, Vector2(60, 700) + o, 0)
	touch(m, true, Vector2(480, 700) + o, 0)
	ok(m._nitro_center().x < 270.0, "and from a right thumb")
	done(m)

# Breaks the running game on purpose, one way at a time. After each it must be playable again within 3 seconds.
func test_break() -> void:
	var dir := "user://"
	var ways := {
		"empty car": func(m): m.traffic.append({}),
		"half a car": func(m): m.traffic.append({"x": 200.0, "y": 300.0}),
		"car nowhere": func(m): car_at(m, 200.0, NAN, 100.0),
		"car that is null": func(m): m.traffic.append(null),
		"car with text for speed": func(m): car_at(m, 200.0, 300.0, 100.0)["spd"] = "fast",
		"half a boss": func(m): m.boss = {"active": true},
		"boss nowhere": func(m): m._spawn_stage_boss(); m.boss["x"] = INF,
		"empty hazard": func(m): m.hazards.append({}),
		"empty robot": func(m): m.robots.robots.append({}),
		"broken robot": func(m): m.robots.robots.append({"kind": "police", "x": NAN, "y": 200.0, "target_x": 0.0, "hp": 1, "t": 0.0, "hit_cd": 0.0, "aim": 0.0, "spin": 0.0}),
		"empty shot": func(m): m.robots.shots.append({}),
		"empty trap": func(m): m.robots.traps.append({}),
		"unknown weapon": func(m): m.robots.weapon = "banana"; m.robots.ammo = 3,
		"lost drone": func(m): m.robots.drone_time = 5.0; m.robots.drone_at = Vector2(NAN, 0.0),
		"empty part": func(m): m.parts.append({}),
		"broken part": func(m): m.parts.append({"x": NAN, "y": 200.0}),
		"odd service car": func(m): m.traffic.append({"service": "taxi", "x": 200.0, "y": 300.0}),
		"half a pickup": func(m): m.pickups.append({"y": 100.0}),
		"empty sparks": func(m): m.sparks.append({}); m.smoke_puffs.append({"y": 1.0}); m.popups.append({"y": 5.0}),
		"half an ambulance": func(m): m.emergency_scenes.append({"y": 10.0}),
		"broken palm": func(m): m.roadside_items.append({"kind": 7}),
		"player nowhere": func(m): m.player_x = NAN,
		"endless speed": func(m): m.speed = INF,
		"endless distance": func(m): m.distance = NAN,
		"endless freeze": func(m): m.hitstop_timer = INF,
		"endless boss card": func(m): m.boss_intro_timer = INF; m.state = m.State.BOSS_INTRO,
		"slow boss card": func(m): m.boss_intro_timer = 9999.0; m.state = m.State.BOSS_INTRO,
		"slow countdown": func(m): m._pause(); m._resume(); m.countdown_timer = 5000.0,
		"slow wreck": func(m): m._take_damage(9.0); m.dying_timer = 5000.0,
		"no such car": func(m): m.car_id = "nope",
		"no such look": func(m): m.style_mode = "nope",
		"no such level": func(m): m.level = 400,
		"empty save": func(m): m.save.data = {},
		"junk save": func(m): m.save.data = {"levels": 7, "coins": "x", "level": null},
		"no road": func(m): m.stage_len = 0.0,
		"junk friend": func(m): m.duel.versus = true; m.duel.rival = {"x": 1},
		"zoom gone": func(m): m.world_zoom = NAN,
	}
	for name: String in ways:
		var m := game(4)
		steps(m, 2.0)
		var cars: int = m.save.data["coins"]
		ways[name].call(m)
		var playing := false
		for i in 60 * 22:
			m._process(DT)
			if i % 20 == 0:
				m.queue_redraw()
				await process_frame
		if m.state != m.State.PLAYING and m.state != m.State.DYING:
			m._go_home()
			m.queue_redraw()
			await process_frame
			await process_frame
			ok(m.tap_buttons.has("start"), "%s: the title still works" % name)
			m._start_run(5)
		m.hearts = 5.0
		m.energy = 90.0
		m.state = m.State.PLAYING if m.state == m.State.DYING else m.state
		var from: float = m.distance
		var errors: int = m.guard.errors()
		var fixed: int = m.repairs
		steps(m, 1.0)
		m.queue_redraw()
		await process_frame
		await process_frame
		playing = m.distance > from + 15.0
		ok(playing, "%s: the race goes on (state %d, %.0f m)" % [name, m.state, m.distance - from])
		ok(m.guard.errors() == errors and m.repairs == fixed, "%s: no more errors after the repair" % name)
		ok(int(m.save.data["coins"]) >= mini(cars, 0) and typeof(m.save.data["levels"]) == TYPE_STRING, "%s: save is whole" % name)
		done(m)
	ok(FileAccess.file_exists(dir + "errors.log"), "the log was written")
	ok(FileAccess.get_file_as_string(dir + "errors.log").split("\n").size() <= 62, "the log stays small")

	# A crash mid-race is noticed next time. A normal exit is not.
	var Guard: GDScript = load("res://scripts/guard.gd")
	for f in ["racing.txt"]:
		if FileAccess.file_exists(dir + f):
			DirAccess.remove_absolute(dir + f)
	var g: Variant = Guard.new(dir)
	g.mark(true)
	g = Guard.new(dir)
	ok(g.bad_exits == 1, "one crash is noticed")
	g.mark(true)
	var m := Main.instantiate()
	root.add_child(m)
	ok(m.guard.bad_exits == 2 and not m.sfx.enabled, "after two crashes in a row it starts without sound")
	ok(bool(m.save.data["sound_enabled"]), "and the sound setting is kept")
	m._start_run(3)
	steps(m, 0.5)
	m._pause()
	done(m)
	ok(Guard.new(dir).bad_exits == 0, "a normal exit clears it")

# ─── AUDIENCE ─────────────────────────────────────────────────────────────────

# Nothing is sent here: there is no web page and no HTTP node.
func test_audience() -> void:
	ok(not Audience.wanted(), "tests and debug builds are never counted")
	var file := "user://audience_test.json"
	var fresh := func(zone: String) -> Node:
		var a := Audience.new(null)
		a.path = file
		a.key = Audience._random()
		a._open(zone)
		return a
	DirAccess.remove_absolute(file)
	var a: Node = fresh.call("Africa/Lusaka")
	ok(a.key.length() == 16 and a.waiting[0][0] == "visit", "a visit is told first")
	ok(a.waiting[0][2]["known"] == 0 and a.waiting[0][2]["away"] == -1 and a.waiting[0][2]["times"] == 1, "first time")
	a.free()
	var long_ago := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(Audience._today())) - 5 * 86400)
	put(file, JSON.stringify({"first": long_ago, "last": long_ago, "times": 2, "waiting": [["more", "00", {}], 7]}))
	a = fresh.call("Africa/Lusaka")
	ok(a.waiting.size() == 3 and a.waiting[1][2]["known"] == 5 and a.waiting[1][2]["away"] == 5 and a.waiting[1][2]["times"] == 3, "back after five days, old messages kept")
	a.free()
	a = fresh.call("Europe/Paris")
	ok(a.waiting[-2][2]["known"] == -1 and not FileAccess.get_file_as_string(file).contains("first"), "Europe is not remembered")
	for i in 100:
		a._say("more", {"seconds": 1})
	ok(a.waiting.size() == Audience.MOST, "a phone that is always offline keeps a short list")
	a.free()
	var bad: Array[String] = ["", "null", "[]", "{", "{\"first\":5,\"last\":null,\"waiting\":{}}", "{\"first\":\"yesterday!\",\"last\":\"2026-13-99\",\"times\":\"x\"}"]
	for text in bad:
		put(file, text)
		a = fresh.call("Asia/Tokyo")
		ok(a.waiting[0][2]["known"] == 0, "a broken file starts again: " + text)
		a.free()

	# A real race, start to end.
	var m := game(5)
	m.audience = Audience.new(m)
	m.audience.path = file
	m.audience.key = "0123456789abcdef"
	m._pick_level(0)
	m._start_run(5)
	steps(m, 2.0)
	m._try_activate_boost()
	m.audience.tapped("pause")
	m.audience.tapped("lvl_3") # not worth telling
	m._start_run(6) # started over
	m._finish_run(false, "0% BATT")
	m._go_home() # already told
	var told: Array = m.audience.waiting.filter(func(w: Array) -> bool: return w[0] == "race")
	var how: Array = told.map(func(w: Array) -> String: return w[2]["result"])
	ok(how == ["left", "quit", "left", "lost"], "each race is told at its start and its end: %s" % [how])
	ok(told[0][2]["race"] == told[1][2]["race"] and told[1][2]["race"] != told[2][2]["race"], "one name per race")
	ok(told[1][2]["level"] == 1 and told[1][2]["seconds"] >= 1 and told[3][2]["reason"] == "0 percent BATT", "what happened in it")
	ok(told[1][2]["nitros"] == 1 and told[3][2]["nitros"] == 0 and told[1][2]["boss"] == 0, "nitro and boss are told for each race")
	var taps: Array = []
	for w: Array in m.audience.waiting:
		taps.append_array(w[2].get("did", []))
	taps.append_array(m.audience._did)
	ok(taps == ["Paused"], "what they tapped, once: %s" % [taps])
	m.audience._did.clear()
	m.audience._memory = {"played": 100.0}
	m.audience._since = Time.get_ticks_msec() - 5000 if Time.get_ticks_msec() > 5000 else 1
	m.audience._did.append_array(["Paused", "Paused"])
	m.audience._tell_time()
	var last: Array = m.audience.waiting[-1]
	ok(last[0] == "more" and last[2]["did"] == ["Paused", "Paused"] and int(m.audience._memory["played"]) == 100 + int(last[2]["seconds"]) and m.audience._did.is_empty(), "play time adds up on the phone")
	m.audience.free()
	m.audience = null
	done(m)
	DirAccess.remove_absolute(file)

# One road after the other, until you are out.
func test_endless() -> void:
	if shard > 0:
		var roads := 0
		var km := 0.0
		var secs := 0.0
		for run in 8:
			var m := game(run, "pony_gt" if run % 2 else "volt_hatch")
			m._start_run(run + shard * 40, false, true)
			var r := RandomNumberGenerator.new()
			r.seed = run
			var lane := 1
			var t := 0
			while m.state != m.State.EMPTY and t < 60 * 900:
				if m.state == m.State.PLAYING:
					if t % 28 == 0:
						lane = pick_lane(m) if r.randf() < 0.85 else r.randi_range(0, 3)
					steer(m, lane)
					if m.boost >= 99.0 and r.randf() < 0.01:
						m._try_activate_boost()
				m._process(DT)
				t += 1
				if t % 600 == 0:
					ok(sane(m), "endless stays sane")
			ok(m.state == m.State.EMPTY, "every endless race ends some time")
			ok(m.repairs == 0, "and never needs a repair")
			roads += m.leg + 1
			km += m.total_distance() / 1000.0
			secs += t * DT
			done(m)
		print("BOT endless: %.1f roads, %.1f km, %.0f s on average" % [roads / 8.0, km / 8.0, secs / 8.0])
		ok(roads >= 16, "a casual driver sees at least two roads")
		return

	var m := game()
	m.save.data["best_endless_m"] = 0
	m.save.data["best_score"] = 77
	m.level = 1
	m._start_run(5, false, true)
	ok(m.endless and m.style_mode == GD.LEVELS[GD.QUALIFIERS]["look"] and m.stage_len == GD.LEG, "endless starts on the first coast road")
	var seen := {}
	var last_heat := -1.0
	for i in 18: # more than twice around
		seen[m.style_mode] = true
		ok(m.level_heat.x >= last_heat and m.level_heat.y < 1.41, "road %d is not easier" % (i + 1))
		last_heat = m.level_heat.x
		m.hearts = 5.0
		m.energy = 90.0
		m.boss_intro_done = true
		m.robots.robots.clear()
		m.distance = m.stage_len - 2.0
		var before: int = m.leg
		var cars: int = m.traffic.size()
		for t in 60:
			m.invuln_timer = 1.0
			m._process(DT)
			if m.leg > before:
				break
		ok(m.leg == before + 1 and m.state == m.State.PLAYING and m.distance < 5.0, "gate %d leads on" % (i + 1))
		ok(is_finite(m.gate_y) and m.gate_y < m.player_y + 60.0 and m.traffic.size() >= cars - 1, "the gate and the cars stay where they were")
		steps(m, 0.4)
	ok(seen.size() == 8, "all eight coast roads come by")
	ok(m.total_distance() > 18.0 * GD.LEG and m.repairs == 0, "the metres add up")
	# An unbeaten boss comes along, and no second one joins
	m._spawn_stage_boss()
	m.boss["from_behind_intro"] = false
	m.distance = m.stage_len - 1.0
	m.invuln_timer = 3.0
	steps(m, 0.3)
	ok(m.boss["active"] and m.boss_intro_done, "an unbeaten boss follows you through the gate")
	# The end
	m._finish_run(false, "WRECKED")
	var best: int = m.save.data["best_endless_m"]
	ok(m.state == m.State.EMPTY and best == int(m.total_distance()) and m.last_run_summary["new_best"], "the best distance is kept")
	ok(m.save.data["best_score"] == 77 and m.save.level_stars(1) == 0, "scores and stars of the levels are left alone")
	ok("\"mode\":\"endless\"" in JSON.stringify(m.save.sync_queue[-1]), "and it is reported as endless")
	m._again()
	ok(m.endless and m.leg == 0 and m.trip == 0.0, "AGAIN is endless again")
	m._go_home()
	ok(not m.endless, "home ends it")
	m._start_run(5)
	ok(not m.endless and m.stage_len == GD.LEVELS[1]["length"] and m.style_mode == GD.LEVELS[1]["look"], "and a normal race is normal")
	done(m)

# Two players, no finish line: the last one driving wins.
func test_knockout() -> void:
	var net: Array = NETS[shard % 4]
	var secs := 0.0
	var km := 0.0
	for n in 4:
		var links := FakeLink.pair(n + 21, net[1], net[2], net[3])
		var g := duelists(links, n / 2)
		g[n % 2].duel.want_knockout = true # one of the two is enough
		g[n % 2].duel._hello()
		seed(shard * 100 + n)
		both(g, 4.0, false)
		ok(g[0].duel.knockout and g[1].duel.knockout and g[0].endless and g[1].endless, "%s %d: both drive a knockout" % [net[0], n])
		ok(str(g[0].duel.track) == str(g[1].duel.track) and g[0].duel.track.size() > 200, "%s %d: same long road" % [net[0], n])
		var r := RandomNumberGenerator.new()
		r.seed = n
		var lanes := [1, 2]
		var t := 0
		var alive := true
		var gates := 0
		while t < 60 * 700 and (g[0].duel.verdict == "" or g[1].duel.verdict == ""):
			for i in 2:
				var m: Node = g[i]
				if m.state == m.State.PLAYING:
					if t % 28 == 0:
						lanes[i] = pick_lane(m) if r.randf() < 0.8 else r.randi_range(0, 3)
					steer(m, lanes[i])
				m._process(DT)
				gates = maxi(gates, m.leg)
				if alive and not sane(m):
					alive = false
					ok(false, "%s %d: impossible state" % [net[0], n])
			t += 1
		var v := [g[0].duel.verdict, g[1].duel.verdict]
		ok(v == ["WIN", "LOSE"] or v == ["LOSE", "WIN"], "%s %d: both agree who is left, got %s after %d s" % [net[0], n, v, t / 60])
		var loser: int = 0 if v[0] == "LOSE" else 1
		ok(g[loser].state == g[loser].State.EMPTY and g[1 - loser].state == g[1 - loser].State.WIN, "%s %d: one is out, one wins" % [net[0], n])
		ok(g[0].repairs == 0 and g[1].repairs == 0, "%s %d: nothing broke" % [net[0], n])
		ok(int(g[0].save.data["best_endless_m"]) == 0 and int(g[0].save.data["best_score"]) == 0, "%s %d: solo bests untouched" % [net[0], n])
		secs += t * DT
		km += g[1 - loser].distance / 1000.0
		# Rematch, still a knockout
		g[0].duel.again()
		g[1].duel.again()
		both(g, 4.0)
		ok(g[0].duel.knockout and g[1].duel.knockout and g[0].duel.verdict == "" and g[0].leg == 0 and g[0].distance > 1.0 and g[1].distance > 1.0, "%s %d: rematch runs" % [net[0], n])
		for m in g:
			done(m)
	print("BOT knockout %s: %.0f s and %.1f km on average" % [net[0], secs / 4.0, km / 4.0])
	ok(secs / 4.0 > 60.0 and secs / 4.0 < 420.0, "%s: neither over at once nor for ever" % net[0])

	# Gates: the metres run on, both see the same new road
	var g := duelists(FakeLink.pair(31, net[1], net[2], 0.0))
	g[0].duel.want_knockout = true
	g[0].duel._hello()
	both(g, 4.0, false)
	for m in g:
		m.distance = GD.LEG - 20.0
		m.invuln_timer = 9.0
		m.duel._track_i = 9999
	both(g, 1.5, false)
	ok(g[0].leg == 1 and g[1].leg == 1 and g[0].distance > GD.LEG and g[0].style_mode == g[1].style_mode and g[0].style_mode == GD.LEVELS[GD.QUALIFIERS + 1]["look"], "%s: both drive on to the same road" % net[0])
	ok(g[0].leg_share(g[0].distance) < 0.1, "the bar starts again")
	# Both crash in the same moment: they still agree
	for m in g:
		m.invuln_timer = 0.0
		m.hearts = 0.1
		m._take_damage(1.0)
	both(g, 6.0, false)
	var v := [g[0].duel.verdict, g[1].duel.verdict]
	ok(v == ["WIN", "LOSE"] or v == ["LOSE", "WIN"], "%s: crashing together still has one winner, got %s" % [net[0], v])
	for m in g:
		done(m)
	# The friend leaves: you may drive on, and then it just ends
	g = duelists(FakeLink.pair(32, net[1], net[2], 0.0))
	g[0].duel.want_knockout = true
	g[0].duel._hello()
	both(g, 4.0, false)
	g[1]._go_home()
	both([g[0]], 12.0)
	ok(g[0].duel.link == null and g[0].duel.verdict == "", "%s: driving on alone" % net[0])
	g[0].invuln_timer = 0.0
	g[0].energy = 0.0
	both([g[0]], 5.0, false)
	ok(g[0].state == g[0].State.EMPTY and g[0].duel.verdict == "ALONE", "%s: and out alone, got %s" % [net[0], g[0].duel.verdict])
	g[0]._go_home()
	g[0]._start_run(3)
	steps(g[0], 1.0)
	ok(not g[0].duel.knockout and not g[0].endless and g[0].state == g[0].State.PLAYING, "solo works afterwards")
	for m in g:
		done(m)

# The burning biker and the UFO: what hurts, what does not, and that both can be beaten.
# They remember what beat them, stay away for a while, and never leave a road without a boss.
func test_villains() -> void:
	for id: String in GD.BOSSES:
		var lines: Dictionary = load("res://scripts/villains.gd").LINES[id]
		ok(lines["again"].size() == 3 and lines["first"].size() == 2, id + " has all its lines")
		for pair: Array in lines["first"] + lines["again"] + [lines["gloat"]]:
			for line: String in pair:
				ok(line.length() <= 28 and line == line.to_upper(), "fits: " + line)
	var m := game(5)
	var v = m.villains
	m.save.data["villains"] = {}
	var away := {}
	for turn in 80: # beaten every single time
		m.level_rules = GD.road(turn % GD.road_count())
		v.announce()
		var who: String = v.who
		ok(not away.has(who) or turn - int(away[who]) > 4, "%s was away long enough before turn %d" % [who, turn])
		away[who] = turn
		m._spawn_stage_boss()
		ok(m.boss["who"] == who and m.boss["ready"] == v.ready(who), "the announced one comes")
		m.boss["hp"] = 0.1
		m._damage_boss(1.5, 1 + turn % 3)
		ok(not m.boss["active"] and v.ready(who) == 1 + turn % 3, "%s learns" % who)
	ok(away.size() == GD.BOSSES.size(), "everybody turns up")
	# Prepared: the same trick does less, any other does all
	for how in [1, 2, 3]:
		m.save.data["villains"] = {"rivet_beat": 1, "rivet_by": how, "bosses": 9}
		m.level_rules = {"who": "rivet", "boss": 4.0}
		v.announce()
		m._spawn_stage_boss()
		ok(m.boss["max_hp"] == 5.0 and v.talk == v.LINES["rivet"]["again"][how - 1], "tougher, and says why")
		m._damage_boss(1.0, how)
		ok(is_equal_approx(m.boss["hp"], 4.4), "prepared for %d" % how)
		m._damage_boss(1.0, how % 3 + 1)
		ok(is_equal_approx(m.boss["hp"], 3.4), "not for the others")
	# It won, so it gloats next time
	m.rage_time = 0.0
	m.hearts = 0.1
	m.state = m.State.PLAYING
	m.invuln_timer = 0.0
	m._take_damage(1.0)
	m.boss = {"active": false}
	v.announce()
	ok(v.talk == v.LINES["rivet"]["gloat"], "it gloats once")
	v.announce()
	ok(v.talk != v.LINES["rivet"]["gloat"], "only once")
	# Junk in the save
	for junk: Variant in [7, null, [], "x", {"rivet_beat": -4, "rivet_by": 99, "bosses": INF}, {"rivet_beat": "many"}, {"rivet_beat": 1e18, "rivet_by": 1e18, "rivet_met": 1e18}]:
		m.save.data["villains"] = SaveManager.coerce(junk, {})
		v.announce()
		m._spawn_stage_boss()
		ok(GD.BOSSES.has(v.who) and is_finite(m.boss["hp"]) and m.boss["hp"] > 0.0 and m.boss["hp"] < 12.0, "a boss comes whatever the save says")
	done(m)
	# Every one of them, played for real, prepared or not
	for id: String in GD.BOSSES:
		for how in 4:
			var g := game(6 + how)
			g.save.data["levels"] = "3".repeat(17)
			g._pick_level(6)
			g._start_run(6 + how)
			g.save.data["villains"] = {} if how == 0 else {id + "_beat": 1, id + "_by": how, "bosses": 9}
			g.level_rules = g.level_rules.duplicate()
			g.level_rules["who"] = id
			g.distance = g.stage_len * g.boss_at
			for i in 60 * 24:
				g.hearts = 5.0
				g.energy = 100.0
				g.player_vx += sin(float(i) * 0.07) * 40.0
				if i % 240 == 0:
					g.boost = 100.0
					g._try_activate_boost()
				g._process(DT)
				if i % 60 == 0:
					g.queue_redraw()
				if g.state == g.State.WIN:
					break
			ok(g.boss_intro_done and g.repairs == 0 and g.villains.trail.size() <= 90, "%s with %d: all well" % [id, how])
			done(g)

# Close calls fill it, a hit empties it, and while it lasts nothing hurts you. Never with a friend.
func test_rage() -> void:
	var m := game(3)
	m._start_run(3)
	m.fill_rage(60.0)
	ok(m.rage == 60.0 and m.rage_time == 0.0, "part of the way")
	m._take_damage(1.0)
	ok(m.rage == 0.0, "a hit empties it")
	m.invuln_timer = 0.0
	m.hearts = 4.0
	m.fill_rage(120.0)
	ok(m.rage_time > 5.0 and m.ramming(), "full: rage")
	m._take_damage(1.0)
	ok(m.hearts == 4.0, "nothing hurts")
	var before: float = m.rage_time
	m.fill_rage(100.0)
	ok(m.rage_time == before, "it cannot be made longer")
	for i in 60 * 7:
		m.traffic.clear()
		m.hazards.clear()
		m._process(DT)
	ok(m.rage_time == 0.0 and m.rage < 100.0 and not m.ramming(), "it ends")
	m.duel.versus = true
	m.rage = 0.0
	m.fill_rage(500.0)
	ok(m.rage == 0.0, "not with a friend")
	m.duel.versus = false
	done(m)
	# A pothole stays, and counts once
	m = game(3)
	m._start_run(3)
	m.traffic.clear()
	m.hazards.assign([{"kind": "pothole", "x": m.player_x, "y": m.player_y - 12.0, "r": 19.0, "seed": 1.0}])
	for i in 8:
		m._update_entities(DT, 60.0)
	ok(m.hazards.size() == 1 and m.pothole_hits == 1, "the hole is still there, counted once (%d)" % m.pothole_hits)
	done(m)

# One big moment on every solo road: it comes, it goes, it never hurts.
func test_surprise() -> void:
	for lv in GD.road_count():
		for run in 2:
			var m := game(20 + run)
			m.save.data["levels"] = "3".repeat(17)
			m._pick_level(lv)
			m._start_run(20 + run)
			var had := ""
			var closest := 5.0
			for i in 60 * 80:
				m.energy = 100.0
				m.hearts = 5.0
				m.guests.next = ""
				m._process(DT)
				if m.surprise.kind != "":
					had = m.surprise.kind
				if m.distance / m.stage_len > m.boss_at - 0.02:
					break
			ok((had != "") != bool(GD.road(lv).get("herd", false)), "%s: %s" % [GD.road(lv)["place"], had])
			ok(m.repairs == 0, "nothing broke")
			done(m)
	for what: String in ["leap", "melons", "ball"]:
		var m := game(4)
		m.save.data["levels"] = "3".repeat(17)
		m._pick_level(8)
		m._start_run(4)
		steps(m, 3.0)
		m.traffic.clear()
		m.hazards.clear()
		m.surprise.arrive(what)
		for i in 60 * 45:
			m.spawn_timer = 9.0
			m.rear_spawn_timer = 9.0
			m.hazard_timer = 9.0
			m.next_service_dist = INF
			m.robots.plan.clear()
			m.guests.next = ""
			m.distance = 900.0
			m.energy = 100.0
			m.player_x = 270.0 + sin(float(i) * 0.02) * 120.0
			m._process(DT)
			m.queue_redraw()
			if m.surprise.kind == "":
				break
		ok(m.surprise.kind == "" and m.hearts == 5.0, "%s leaves and nobody is hurt" % what)
		m.surprise.arrive(what)
		for one: Dictionary in m.surprise.things:
			one["x"] = NAN
		m.surprise.at = NAN
		m.surprise.age = INF
		m._process(DT)
		ok(m.repairs == 0, "strange numbers are swept up")
		done(m)

func test_bosses() -> void:
	for who: String in GD.BOSSES:
		var used := false
		for lv in GD.LEVELS:
			used = used or lv.get("who", "") == who
		ok(used, "%s waits on some road" % who)
	var lone := func(who: String) -> Node:
		var m := game(5)
		m.level_rules = m.level_rules.duplicate()
		m.level_rules["who"] = who
		m.boss_intro_done = true
		m.traffic.clear()
		m.hazards.clear()
		m._spawn_stage_boss()
		m.boss["from_behind_intro"] = false
		return m
	var quiet := func(m: Node) -> void:
		m.spawn_timer = 99.0
		m.rear_spawn_timer = 99.0
		m.hazard_timer = 99.0
		m.pickup_timer = 99.0
		m.next_service_dist = INF
		m.robots.plan.clear()
		m.distance = 1000.0
		m.energy = 100.0
	# Beam: warns first, hurts who stays, misses who moves
	for moves: bool in [false, true]:
		var m: Node = lone.call("ufo")
		m.hearts = 5.0
		var warned := 0
		var beamed := 0
		var hurt := 0.0
		for i in 60 * 6:
			quiet.call(m)
			var fly := int(m.boss.get("fly", 0))
			if fly == 0:
				m.boss["beam_cd"] = 0.0
			if fly == 2:
				warned += 1
			if fly == 3:
				beamed += 1
			m.invuln_timer = 0.0 if fly == 3 else 9.0
			if moves and fly >= 2:
				m.player_x = clampf(m.boss["x"] + (95.0 if m.boss["x"] < 270.0 else -95.0), m.ROAD_LEFT + 24.0, m.ROAD_RIGHT - 24.0)
			var before: float = m.hearts
			m._process(DT)
			hurt += before - m.hearts
			if beamed > 0 and fly == 0:
				break
		ok(warned >= 30 and beamed > 10, "the beam warns first (%d frames, then %d)" % [warned, beamed])
		ok(hurt < 0.01 if moves else (hurt > 0.5 and hurt < 1.0), "beam: %s, lost %.2f" % ["moved away" if moves else "stayed", hurt])
		ok(m.repairs == 0, "ufo breaks nothing")
		done(m)
	# Flames
	var b: Node = lone.call("blaze")
	var most := 0
	for i in 60 * 8:
		quiet.call(b)
		b.invuln_timer = 9.0
		b._process(DT)
		var count := 0
		for hz in b.hazards:
			count += 1 if hz["kind"] == "fire" else 0
		most = maxi(most, count)
	ok(most >= 1 and most <= 6, "the biker leaves flames, never more than six (%d)" % most)
	b.hazards.clear()
	b.boss = {"active": false}
	b.invuln_timer = 0.0
	b.hearts = 5.0
	b.hazards.append({"kind": "fire", "x": b.player_x, "y": b.player_y, "r": 14.0, "seed": 0.0})
	b._process(DT)
	ok(b.hearts < 5.0 and b.hearts > 4.0 and b.hazards.is_empty(), "a flame burns once (%.2f)" % b.hearts)
	done(b)
	# Thrown at the kerb: hurt while strong, over it when nearly done
	for hp: float in [5.0, 2.0]:
		for side: float in [-1.0, 1.0]:
			var m: Node = lone.call("car")
			quiet.call(m)
			m.invuln_timer = 9.0
			m.boss["hp"] = hp
			m.boss["y"] = m.player_y - 200.0
			m.boss["x"] = m.ROAD_LEFT + 60.0 if side < 0.0 else m.ROAD_RIGHT - 60.0
			m.boss["vx"] = side * 540.0
			m.boss["stun_timer"] = 0.85
			for i in 20:
				m._process(DT)
			if hp > 2.0:
				ok(m.boss["active"] and is_equal_approx(m.boss["hp"], hp - 1.0), "a strong boss bounces off the kerb (%.1f)" % m.boss["hp"])
			else:
				ok(m.boss_defeated and m.traffic.size() >= 1, "a weak boss goes over the kerb")
				var far := 0.0
				for i in 60:
					m._process(DT)
					for tc in m.traffic:
						if tc["wrecked"]:
							far = maxf(far, (tc["x"] - 270.0) * side)
				ok(far > m.ROAD_RIGHT - 270.0 + 20.0, "and ends up off the road (%.0f)" % far)
			ok(m.repairs == 0, "the kerb breaks nothing")
			done(m)
	# Into another car, but never an ambulance
	for service: bool in [false, true]:
		var m: Node = lone.call("car")
		quiet.call(m)
		m.invuln_timer = 9.0
		m._spawn_traffic_car(0.5, false)
		var tc: Dictionary = m.traffic[0]
		if service:
			tc["service"] = "ambulance"
		m.boss["x"] = 200.0
		m.boss["y"] = 300.0
		m.boss["vx"] = 500.0
		m.boss["stun_timer"] = 0.85
		tc["x"] = 262.0
		tc["target_x"] = 262.0
		tc["y"] = 300.0
		for i in 12:
			m._process(DT)
		ok(tc["wrecked"] == (not service), "thrown into %s" % ("an ambulance: spared" if service else "a car: wrecked"))
		ok((m.boss["hp"] < m.boss["max_hp"]) == (not service), "the boss %s" % ("is fine" if service else "is hurt too"))
		ok(m.repairs == 0, "a pile-up breaks nothing")
		done(m)
	# Everyone can be beaten, and stays as a wreck
	for who: String in GD.BOSSES:
		var m: Node = lone.call(who)
		var t := 0.0
		while m.boss.get("active", false) and t < 60.0:
			quiet.call(m)
			m.hearts = 5.0
			m.boost = 100.0
			drive(m)
			m.player_vx = clampf((m.boss["x"] - m.player_x) * 7.0, -330.0, 330.0)
			m._process(DT)
			t += DT
		print("BOT boss %s: beaten in %.0f s by someone who chases it" % [who, t])
		ok(m.boss_defeated and t < 30.0 and m.repairs == 0, "%s can be beaten, in %.0f s" % [who, t])
		var left := false
		for tc in m.traffic:
			left = left or tc["wrecked"]
		ok(left, "%s stays as a wreck" % who)
		m.queue_redraw()
		steps(m, 2.0)
		done(m)
	# Stories: every third road, short enough for the screen
	for i in GD.LEVELS.size():
		var story: Array = GD.LEVELS[i].get("story", [])
		ok((story.size() == 2) == (i % 3 == 0), "road %d %s a story" % [i + 1, "has" if i % 3 == 0 else "has no"])
		for line: String in story:
			ok(line.length() <= 34, "story fits: " + line)

# The missile for number 1: warns, can be dodged, hurts once, and both games agree.
func test_missile() -> void:
	var net: Array = NETS[shard % 4]
	for dodge: bool in [false, true]:
		for who in 2: # the host behind, then the guest
			var name := "%s %s %s" % [net[0], "dodge" if dodge else "stay", "host" if who == 0 else "guest"]
			var g := duelists(FakeLink.pair(50 + who, net[1], net[2], net[3]))
			both(g, 4.0, false)
			var back: Node = g[who]
			var front: Node = g[1 - who]
			for m in g:
				m.traffic.clear()
				m.hazards.clear()
				m.pickups.clear()
				m.duel._track_i = 99999
				m.spawn_timer = 99.0
				m.rear_spawn_timer = 99.0
				m.hearts = 5.0
			front.distance = back.distance + 200.0
			both(g, 0.6, false)
			for m in g:
				m.boost = 0.0
			front.duel.open_crate()
			ok(front.boost >= 50.0 and not front.robots.armed(), "%s: in front the crate is nitro" % name)
			front.robots.weapon = "missile"
			front.robots.ammo = 1
			front.robots.fire()
			ok(front.duel.outgoing.is_empty() and front.robots.ammo == 1, "%s: number 1 cannot fire" % name)
			front.robots.weapon = ""
			back.duel.open_crate()
			ok(back.robots.armed() and back.robots.ammo == 1, "%s: behind it is a missile" % name)
			back.robots.fire()
			ok(not back.duel.outgoing.is_empty() and not back.robots.armed(), "%s: it flies" % name)
			var warned := 0
			var hurt := 0.0
			var side := 1.0
			for i in 60 * 6:
				for m in g:
					m.spawn_timer = 99.0
					m.rear_spawn_timer = 99.0
					m.traffic.clear()
					m.invuln_timer = 0.0
				if not front.duel.incoming.is_empty():
					warned += 1
					var left: float = front.duel.incoming["t"] - front.duel.clock
					if left > front.duel.LOCK:
						side = 1.0 if front.player_x < 270.0 else -1.0
					elif dodge:
						front.player_vx = side * 330.0
				var before: float = front.hearts
				both(g, DT, false)
				hurt += maxf(0.0, before - front.hearts)
			ok(warned >= 45, "%s: warned for %d frames" % [name, warned])
			ok(hurt < 0.01 if dodge else absf(hurt - 1.0) < 0.01, "%s: lost %.2f" % [name, hurt])
			ok(back.duel.outgoing.is_empty() and front.duel.incoming.is_empty(), "%s: nothing left in the air" % name)
			ok((back.score >= 500) == (not dodge) or back.takedown_banner_text == ("MISSED" if dodge else "HIT!"), "%s: the shooter hears how it went, '%s'" % [name, back.takedown_banner_text])
			# Paused when it lands: it misses, and nothing breaks
			back.distance = front.distance - 200.0
			both(g, 0.6, false)
			back.duel.open_crate()
			back.robots.fire()
			both(g, 0.7, false)
			front._pause()
			var kept: float = front.hearts
			both(g, 4.0, false)
			ok(front.hearts == kept and front.duel.incoming.is_empty() and back.duel.outgoing.is_empty() and front.repairs == 0 and back.repairs == 0, "%s: harmless while paused" % name)
			# The friend leaves with a missile in the air
			front._resume()
			both(g, 4.0, false)
			front.distance = back.distance + 200.0
			both(g, 0.6, false)
			back.duel.open_crate()
			back.robots.fire()
			back._go_home()
			both([front], 12.0, false)
			ok(front.duel.incoming.is_empty() and front.duel.link == null and front.repairs == 0, "%s: gone with the friend" % name)
			for m in g:
				done(m)

# Off the road: open on flat land only, slower, trees hurt, animals and ambulances are safe.
func test_verge() -> void:
	var push := func(m: Node, secs: float) -> void:
		for i in int(secs * 60.0):
			m.traffic.clear()
			m.hazards.clear()
			m.robots.plan.clear()
			m.spawn_timer = 99.0
			m.rear_spawn_timer = 99.0
			m.energy = 100.0
			m.player_vx = -300.0
			m._process(DT)
	for style: String in GD.STYLES:
		var m := game(5)
		m.level_rules = {}
		m.style_mode = style
		m.roadside_items.clear()
		m.boss_intro_done = true
		m.boss_spawned = true
		m.next_service_dist = INF
		var land: String = m.scenery.land(m._style())
		push.call(m, 2.0)
		var flat: bool = land in m.FLAT_LANDS
		ok(m.off_road() == flat, "%s (%s): %s" % [style, land, "you can leave the road" if flat else "there is a wall"])
		ok(m.player_x >= m.left_limit() - 0.1, "%s: never past the edge" % style)
		if flat:
			ok(m.hearts == 5.0 or m.hearts == m.MAX_HEARTS, "%s: leaving the road is free (%.1f)" % [style, m.hearts])
			push.call(m, 2.0)
			ok(m.speed < m._current_car()["max_speed"] * 0.7, "%s: slower off the road (%.0f)" % [style, m.speed])
			# A tree is hard, a cow steps aside
			for kind: String in ["palm", "cow", "bush"]:
				var before: float = m.hearts
				m.invuln_timer = 0.0
				m.verge_cd = 0.0
				m.roadside_items = [{"y": m.player_y - 250.0, "kind": kind, "offset": 14.0, "scale": 1.0, "fronds": 6, "lean": 0.0, "rot": 0.0, "color": Color.RED}]
				push.call(m, 0.9)
				ok(absf(before - m.hearts - (0.4 if kind == "palm" else 0.0)) < 0.01, "%s: %s costs %.2f" % [style, kind, before - m.hearts])
				m.roadside_items.clear()
				push.call(m, 1.5)
			# An ambulance at work: you are steered back before you reach it
			var es := {"y": m.player_y - 700.0, "smoke_t": 0.0, "seed": 0.0, "crash_col": Color.RED, "is_ambulance": true}
			m.emergency_scenes = [es]
			var closest := INF
			for i in 200:
				push.call(m, 0.02)
				if not m.emergency_scenes.is_empty() and absf(es["y"] - m.player_y) < 100.0:
					closest = minf(closest, m.player_x)
			ok(is_finite(closest) and closest > m.ROAD_LEFT - 6.0, "%s: steered clear of the ambulance (%.0f)" % [style, closest])
		ok(m.repairs == 0, "%s: nothing breaks" % style)
		m.queue_redraw()
		done(m)
	# With a friend the edge is still an edge
	var g := duelists(FakeLink.pair(4, 0.0, 0.0, 0.0))
	both(g, 4.0, false)
	ok(g[0].left_limit() > g[0].ROAD_LEFT, "two players stay on the road")
	for m in g:
		done(m)

# Rare visitors: rare, helpful, never in the lessons or with a friend, and never in the way.
func test_guests() -> void:
	var seen := {}
	var came := 0
	for i in 200:
		var m := game(i)
		if i == 0:
			for lv in 4:
				m.level = lv
				for k in 40:
					m.guests.plan_ahead()
					ok(m.guests.next == "" or k < 0, "no visitors in lesson %d" % (lv + 1)) if m.guests.next != "" else null
		m.level = 5
		m.guests.start()
		if m.guests.next != "":
			came += 1
			seen[m.guests.next] = true
		done(m)
	ok(came > 80 and came < 140, "a visitor on some roads only (%d of 200)" % came)
	ok(seen.size() == 7, "all seven turn up")
	for id: String in ["nyami", "bird", "time"]:
		var m := game(7)
		m.level = 5
		steps(m, 3.0)
		m.traffic.clear()
		m.hazards.clear()
		m.pickups.clear()
		for i in 4:
			m.hazards.append({"kind": "oil", "x": 200.0, "y": m.player_y - 300.0 - 120.0 * i, "r": 24.0, "seed": 0.0})
		m._spawn_traffic_car(0.5, false)
		var tc: Dictionary = m.traffic[-1]
		var spared := false
		if id == "bird":
			tc["y"] = m.player_y - 300.0
			tc["spd"] = m.speed
			m._spawn_traffic_car(0.5, false)
			if m.traffic.size() > 1:
				m.traffic[-1].merge({"service": "ambulance", "x": 420.0, "target_x": 420.0, "y": m.player_y - 150.0, "spd": m.speed}, true)
				spared = true
		m.guests.arrive(id)
		var hearts: float = m.hearts
		var drops := 0
		for i in 60 * 7:
			m.invuln_timer = 9.0
			m.spawn_timer = 99.0
			m.rear_spawn_timer = 99.0
			m.hazard_timer = 99.0
			m.pickup_timer = 99.0
			m.robots.plan.clear()
			m.speed = 150.0 if id == "nyami" else m.speed
			m._process(DT)
			drops = maxi(drops, m.pickups.size())
			m.queue_redraw()
		ok(m.guests.who == "", "%s leaves again" % id)
		ok(m.hearts >= hearts, "%s does no harm" % id)
		if id == "nyami":
			ok(m.hazards.is_empty(), "the wave clears the road")
		if id == "bird":
			ok(m.takedowns >= 1, "the bird strikes a car")
			for one in m.traffic:
				ok(not (one.get("service", "") == "ambulance" and one["wrecked"]), "but never an ambulance")
			ok(spared, "the ambulance was there")
		if id == "time":
			ok(drops >= 1, "the traveller leaves something")
		ok(m.guests.trail.size() <= 80 and m.repairs == 0, "%s breaks nothing" % id)
		m.guests.t = NAN
		steps(m, 0.1)
		ok(is_finite(m.guests.t), "%s: strange numbers are cleaned up" % id)
		done(m)
	var g := duelists(FakeLink.pair(4, 0.0, 0.0, 0.0))
	both(g, 4.0, false)
	ok(g[0].guests.next == "" and g[1].guests.next == "", "no visitors with a friend")
	for m in g:
		done(m)

# One goal on every road, a medal when it is met, kept for good.
func test_goals() -> void:
	for i in GD.LEVELS.size():
		var goal: Dictionary = GD.LEVELS[i].get("goal", {})
		var text: String = GD.goal_number(goal)
		ok(goal.size() == 1 and text.length() <= 5 and text.length() >= 2, "road %d: %s" % [i + 1, text])
		for met: bool in [true, false]:
			var m := game(3)
			m.save.data["levels"] = "3".repeat(12)
			m.save.data["medals"] = ""
			m._pick_level(i)
			m._start_run(3)
			m.hearts = float(goal.get("life", 1.0)) if met or not goal.has("life") else float(goal["life"]) - 0.2
			m.run_time = float(goal.get("time", 50.0)) - 1.0 if met or not goal.has("time") else float(goal["time"]) + 1.0
			m.energy = 0.0
			m.near_misses = 0
			m.score = int(goal.get("points", 0)) if met else 0
			m._finish_run(true, "FINISH!")
			ok(m.medal == met and m.save.has_medal(i) == met, "road %d: medal %s" % [i + 1, met])
			if met: # a worse race later does not take it away
				m._start_run(3)
				ok(not m.medal, "a new race starts without it")
				m._finish_run(false, "OUT")
				ok(not m.medal and m.save.has_medal(i) and not m.save.has_medal(i + 1), "road %d: the medal stays" % (i + 1))
			done(m)
	var e := game(3)
	e._start_endless() if e.has_method("_start_endless") else null
	e.endless = true
	e.level_rules = GD.LEVELS[0]
	e._finish_run(true, "FINISH!")
	ok(not e.medal, "no medals in endless")
	done(e)
	var s := SaveManager.new("user://gl/")
	for junk: String in ["", "x9-", "1".repeat(199), "01"]:
		s.data["medals"] = junk
		s.give_medal(3)
		ok(s.has_medal(3) and not s.has_medal(-1) and not s.has_medal(500) and s.data["medals"].length() <= 200, "odd medals '%s' are fine" % junk.left(5))

# Jr's story: a scene after every third road, once, that can always be left.
func test_scenes() -> void:
	var all: Dictionary = load("res://scripts/scenes.gd").SCENES
	for lv in GD.LEVELS.size():
		ok(all.has(lv) == (lv % 3 == 2), "road %d %s a scene" % [lv + 1, "has" if all.has(lv) else "has no"])
	for lv: int in all:
		ok(lv < GD.road_count() and not GD.is_trip(lv), "scenes belong to the coast road")
		for page: Array in all[lv]["pages"]:
			ok(page.size() == 2 and str(page[0]).length() <= 31 and str(page[1]).length() <= 31, "fits: " + str(page))
		for way: String in ["tap", "skip", "back", "keys", "wild"]:
			var m := game(4)
			m.save.data["levels"] = "3".repeat(maxi(12, lv))
			m.save.data["scenes"] = ""
			m._pick_level(lv)
			m._start_run(4)
			m._finish_run(true, "FINISH!")
			steps(m, 4.0)
			m._go_on()
			ok(m.state == m.State.SCENE and m.save.saw_scene(lv), "scene %d starts" % (lv + 1))
			steps(m, 0.5)
			var n := 0
			while m.state == m.State.SCENE and n < 40:
				n += 1
				match way:
					"tap":
						m.tap_buttons = {"scene_next": Rect2(0.0, 0.0, 540.0, 960.0)}
						m._handle_ui_tap(Vector2(270.0 + m._ox(), 300.0))
					"skip":
						m.tap_buttons = {"scene_skip": Rect2(0.0, 0.0, 540.0, 960.0)}
						m._handle_ui_tap(Vector2(270.0 + m._ox(), 300.0))
					"back":
						m._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
					"keys":
						var e := InputEventKey.new()
						e.keycode = KEY_ENTER
						e.pressed = true
						m._input(e)
					"wild": # left alone, sent away, paused, repaired
						m._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
						m._repair()
						steps(m, 20.0 if n < 3 else 1.0)
						if n > 2:
							m.scenes.page = 99
							m.scenes.road = 7 if n == 3 else lv
							steps(m, 0.2)
							m.scenes.tap()
							m._after_scene()
				if m.state == m.State.SCENE:
					steps(m, 0.1)
			var last := GD.beside(lv, 1) < 0
			ok(n <= 8 and m.state == (m.State.MAP if last else m.State.PLAYING if m.state == m.State.PLAYING else m.State.COUNTDOWN), "scene %d ends by %s after %d" % [lv + 1, way, n])
			ok(m.level == (lv if last else lv + 1) and (not last or m.map_season == mini(GD.season(lv) + 1, GD.SEASONS.size())), "and goes to the next road, or shows the next season")
			m._pick_level(lv)
			ok(not m.scenes.due(lv), "it plays once")
			done(m)
		# The product in the picture: from the pack, and with none, a stranger's or a broken one
		var m := game(4)
		var id: String = all[lv]["id"]
		m.save.data["signs_seen"] = {}
		m.scenes.start(lv)
		m.state = m.State.SCENE
		var mine: String = m.scenes.product.get("id", "")
		ok(mine != "" and m.scenes.product["scene"] == id and m.scenes._name().length() <= 14, id + " has a product")
		ok(int(m.save.data["signs_seen"].get(mine, 0)) == 1, "and it is counted once")
		var good: Array = m.signs.ads.duplicate()
		for pack: Array in [good, [], [{"id": "x", "kind": "product", "scene": id, "name": "NEW", "pic": null, "frames": 1}], good + [good.filter(func(a): return a["id"] == mine)[0].merged({"id": "sponsor", "name": ""}, true)]]:
			m.signs.ads = pack
			m.scenes.start(lv)
			m.state = m.State.SCENE
			ok(m.scenes._name() != "", "always a name")
			for page in 4:
				m.scenes.page = page
				for i in 8:
					m.scenes.step(0.4)
					m.queue_redraw()
					await process_frame
		ok(m.scenes.product["id"] == "sponsor", "a sponsor takes the place of the joke")
		ok(m.signs.put(300.0)["ad"]["kind"] != "product", "products stay off the road")
		done(m)

# A rival at the lights: fair, never in the way, and gone when it should be.
func test_sprint() -> void:
	var came := 0
	for i in 150:
		var m := game(i)
		m.level_rules = GD.LEVELS[1]
		m.level = 1
		m.sprint.start()
		came += 1 if m.sprint.at_share < 1.0 else 0
		m.level_rules = GD.LEVELS[2]
		m.sprint.start()
		ok(m.sprint.at_share > 1.0, "never where there is a time to beat") if m.sprint.at_share < 1.0 else null
		done(m)
	ok(came > 40 and came < 95, "a rival on some roads only (%d of 150)" % came)

	for car: String in ["volt_hatch", "pony_gt"]:
		var wins := {"idle": 0, "full": 0, "nitro": 0}
		for way: String in ["idle", "full", "nitro", "brake", "ram"]:
			for run in 20 if way != "brake" else 3:
				var m := game(run, car)
				m.level_rules = GD.LEVELS[1]
				steps(m, 2.0)
				m.traffic.clear()
				m.hazards.clear()
				m.robots.plan.clear()
				m.guests.next = ""
				m.sprint.dice.seed = run * 7
				m.sprint.at_share = 0.0
				m.hearts = 5.0
				var r := RandomNumberGenerator.new()
				r.seed = run
				var phases := {}
				var overlap := false
				var hearts: float = m.hearts
				for i in 60 * 22:
					m.energy = 90.0
					m.invuln_timer = 0.0
					m.pointer_down = true
					m.drag_throttle = 0.3 if way == "idle" else 1.0
					if way == "brake" and m.sprint.phase == "lights":
						m.drag_throttle = -1.0
					if way == "ram" and i % 25 == 0:
						m.player_vx = r.randf_range(-420.0, 420.0)
					if way == "nitro":
						m.boost = maxf(m.boost, 60.0) if m.sprint.phase == "lights" else m.boost
						if m.sprint.phase == "lights":
							m._try_activate_boost()
							ok(not m.boosting, "no nitro before the lights go out") if m.boosting else null
						elif m.sprint.phase == "sprint" and m.sprint.t > 0.6:
							m._try_activate_boost()
					elif way != "ram":
						m.boost = 0.0
						m.boosting = false
					m._process(DT)
					phases[m.sprint.phase] = true
					if m.sprint.phase in ["pull", "lights", "sprint", "gone"]:
						overlap = overlap or (absf(m.sprint.x - m.player_x) < 38.0 and absf(m.sprint.y - m.player_y) < 66.0)
						overlap = overlap or m.sprint.x < m.ROAD_LEFT or m.sprint.x > m.ROAD_RIGHT
					if phases.has("gone") and m.sprint.phase == "":
						break
				ok(not overlap, "%s %s %d: the cars never overlap" % [car, way, run])
				ok(phases.has("lights") and m.sprint.phase == "", "%s %s %d: it comes and it goes" % [car, way, run])
				ok(phases.has("sprint") == (way != "brake"), "%s %s %d: braking says no" % [car, way, run])
				ok(m.repairs == 0, "nothing to repair")
				if way == "full":
					ok(m.hearts >= hearts, "racing does no harm")
				if wins.has(way):
					wins[way] += m.sprint.wins
				if m.sprint.wins > 0 and way == "full":
					ok(m.boost > 0.0 or m.sprint.wins == 1, "the winner gets nitro")
				done(m)
		print("BOT sprint %s: idle %d/20, full throttle %d/20, with nitro %d/20" % [car, wins["idle"], wins["full"], wins["nitro"]])
		ok(wins["idle"] <= 5 and wins["full"] >= 9 and wins["full"] <= 17 and wins["nitro"] >= 18, "%s: driving well decides it" % car)
	# Cut short in every way
	for cut: String in ["die", "boss", "numbers", "pause", "home"]:
		for ph: String in ["pull", "lights", "sprint"]:
			var m := game(3)
			steps(m, 2.0)
			m.traffic.clear()
			m.sprint.at_share = 0.0
			var n := 0
			while m.sprint.phase != ph and n < 1500:
				m.traffic.clear()
				m.robots.plan.clear()
				m._process(DT)
				n += 1
			ok(m.sprint.phase == ph, "reaches " + ph)
			match cut:
				"die": m._begin_dying(true, "OUT")
				"boss": m.distance = m.stage_len * 0.79
				"numbers": m.sprint.v = NAN
				"pause":
					m._pause()
					steps(m, 1.0)
					m._resume()
				"home": m._go_home()
			steps(m, 25.0)
			m.queue_redraw()
			ok(m.sprint.phase == "" and m.repairs == 0 and is_finite(m.sprint.y + m.speed), "%s during %s" % [cut, ph])
			done(m)
	var g := duelists(FakeLink.pair(4, 0.0, 0.0, 0.0))
	both(g, 4.0, false)
	ok(g[0].sprint.at_share > 1.0 and g[1].sprint.at_share > 1.0, "no rival with a friend")
	for one in g:
		done(one)

# People: nobody is ever under a car, close calls cost points, bad guys pay.
func test_folk() -> void:
	for kind: String in ["person", "thief", "minister"]:
		var paid := 0
		for run in 25:
			var m := game(run, "volt_hatch" if run % 2 else "pony_gt")
			m.level_rules = GD.LEVELS[4]
			m.style_mode = "PEAK"
			steps(m, 2.5)
			m.traffic.clear()
			m.folk.folk.clear()
			m.folk.next_cross = 1e4
			m.folk.next_group = 1e4
			var one: Dictionary = m.folk.cross(m._world_bounds().position.y - 40.0, kind)
			var r := RandomNumberGenerator.new()
			r.seed = run
			var aim := run % 2 == 0
			var under := false
			var before: int = 0
			var charged := 0
			for i in 180:
				m.spawn_timer = 9.0
				m.rear_spawn_timer = 9.0
				m.robots.plan.clear()
				m.invuln_timer = 1.0
				m.boosting = run % 5 == 0
				m.boost = 50.0
				m.pointer_down = true
				m.drag_throttle = 1.0
				if aim: # straight at them
					m.player_vx = clampf((float(one["x"]) - m.player_x) * 14.0, -440.0, 440.0)
				else:
					m.player_vx = r.randf_range(-440.0, 440.0) if i % 20 == 0 else m.player_vx
				m._process(DT)
				if absf(float(one["y"]) - m.player_y) < 46.0 and absf(float(one["x"]) - m.player_x) < 24.0:
					under = true
			ok(not under, "%s %d: never under your car" % [kind, run])
			ok(m.repairs == 0 and m.folk.scares + m.folk.caught <= 1, "%s %d: counts once" % [kind, run])
			ok(m.folk.scares == 0 or kind == "person", "bad guys cost nothing")
			ok(m.folk.caught == 0 or kind != "person", "only bad guys pay")
			if aim:
				charged = m.folk.scares if kind == "person" else m.folk.caught
				paid += charged
			done(m)
		ok(paid >= 10, "%s: aiming at them counts (%d of 13)" % [kind, paid])
	# Whole races: other cars miss them too, nothing piles up, points never go below zero
	var met := 0
	for run in 6:
		var m := game(run)
		m.level = 7
		m.save.data["levels"] = "333333333333"
		m._pick_level(7)
		m._start_run(run)
		var hit := false
		for i in 60 * 70:
			m.invuln_timer = 1.0
			m.energy = 80.0
			if i % 28 == 0:
				steer(m, pick_lane(m))
			if run == 5:
				m.score = 0
			m._process(DT)
			if m.state != m.State.PLAYING and m.state != m.State.BOSS_INTRO:
				break
			for one: Dictionary in m.folk.folk:
				if float(one["pace"]) > 0.0:
					met += 1
				for tc: Dictionary in m.traffic:
					hit = hit or (float(one["pace"]) > 0.0 and absf(float(one["y"]) - float(tc["y"])) < 40.0 and absf(float(one["x"]) - float(tc["x"])) < 16.0)
			if m.folk.folk.size() > m.folk.MOST or m.score < 0:
				ok(false, "people pile up, or points below zero")
				break
			if i % 400 == 399:
				m.folk.folk.append({"kind": "person"}) # rubbish is thrown out
		ok(not hit and m.repairs == 0, "race %d: no car runs anyone over" % run)
		m.queue_redraw()
		m._go_home()
		ok(m.folk.folk.is_empty(), "nobody is left behind")
		done(m)
	ok(met > 100, "people do cross (%d frames)" % met)
	var g := duelists(FakeLink.pair(4, 0.0, 0.0, 0.0))
	both(g, 12.0, false)
	ok(g[0].folk.folk.is_empty() and g[1].folk.folk.is_empty(), "nobody crosses in a race with a friend")
	for one in g:
		done(one)

# Heroes help, villains can be beaten, nobody costs you life.
func test_legends() -> void:
	for car: String in ["volt_hatch", "pony_gt"]:
		for id: String in ["pothole", "gravity", "spider", "toko"]:
			for way: String in ["idle", "good", "wild"]:
				var beat := 0
				var stuck := 0
				var least := 999.0
				for run in 8:
					var m := game(run, car)
					m.level = 5
					steps(m, 3.0)
					m.traffic.clear()
					m.hazards.clear()
					m.pickups.clear()
					m.hearts = 5.0
					m.guests.arrive(id)
					var r := RandomNumberGenerator.new()
					r.seed = run
					var hit_hole := false
					var filled := 0
					var lifted := 0
					var most := 0
					for i in 60 * 11:
						m.energy = 90.0
						m.pickup_timer = 99.0
						m.rear_spawn_timer = 99.0
						m.next_service_dist = 1e6
						m.robots.plan.clear()
						m.folk.folk.clear()
						m.sprint.at_share = 2.0
						if id != "gravity" or way != "idle":
							m.spawn_timer = 99.0
						if id != "pothole":
							m.hazard_timer = 99.0
						match way:
							"good":
								if id == "toko" and m.guests.t > 0.9:
									m.player_vx = 260.0 if int(m.guests.t * 3.0) % 2 else -260.0
									if m.player_x < 150.0 or m.player_x > 390.0:
										m.player_vx = 60.0 * signf(270.0 - m.player_x)
								elif id == "spider" and m.guests.t > 5.2:
									m.player_vx = clampf((m.guests.legends.x - m.player_x) * 6.0, -300.0, 300.0)
							"wild":
								if i % 20 == 0:
									m.player_vx = r.randf_range(-420.0, 420.0)
								if r.randf() < 0.02:
									m._try_activate_boost()
						if way == "good" and id != "gravity":
							m.traffic.clear()
						m._process(DT)
						least = minf(least, m.speed)
						hit_hole = hit_hole or m.flat_tire_timer > 0.0
						filled = maxi(filled, m.guests.legends.patches.size())
						lifted = maxi(lifted, m.guests.legends.floating.size())
						most = maxi(most, m.guests.legends.webs.size() + m.guests.legends.patches.size() + m.guests.legends.floating.size())
						stuck += 1 if m.guests.legends.sticky > 0.0 else 0
						if i % 60 == 0:
							m.queue_redraw()
					beat += m.guests.legends.beaten
					ok(m.guests.who == "" and m.repairs == 0, "%s %s %d: comes and goes" % [id, way, run])
					ok(most < 20 and is_finite(m.player_x + m.speed), "%s %s: nothing piles up" % [id, way])
					ok(way == "wild" or (id == "gravity" and way == "idle") or m.hearts >= 5.0, "%s %s %d: costs no life (%.2f)" % [id, way, run, m.hearts])
					ok(m.state == m.State.PLAYING or way == "wild", "%s %s: the race goes on" % [id, way])
					if id == "pothole" and way != "wild":
						ok(filled > 0 and not hit_hole, "%d: holes are filled before you reach them" % run)
					if id == "gravity" and way == "idle":
						ok(lifted > 0, "%d: cars go up" % run)
					done(m)
				if id in ["spider", "toko"]:
					print("BOT %s %s %s: beaten %d/8, stuck %.1f s a visit" % [id, car, way, beat, float(stuck) / 480.0])
					ok(way != "good" or beat == 8, "%s can be beaten" % id)
					ok(way != "idle" or beat == 0, "%s is not beaten by doing nothing" % id)
	# A race that stops in the middle of it
	for id: String in ["pothole", "gravity", "spider", "toko"]:
		for cut: String in ["die", "home", "pause", "numbers", "boss"]:
			var m := game(4)
			m.level = 5
			steps(m, 3.0)
			m.guests.arrive(id)
			steps(m, 2.0)
			match cut:
				"die": m._begin_dying(true, "OUT")
				"home": m._go_home()
				"pause":
					m._pause()
					steps(m, 1.0)
					m._resume()
				"numbers": m.guests.legends.x = NAN
				"boss": m.distance = m.stage_len * 0.81
			steps(m, 12.0)
			m.queue_redraw()
			ok(m.repairs == 0 and is_finite(m.guests.legends.x + m.player_x), "%s survives %s" % [id, cut])
			done(m)

# Side trips: opened by a stop, with their own stars, and the coast road goes on as before.
# A pretend server with the same rules as rager/players.py on the website.
class Cloud:
	var up := true
	var signed := {} # link -> account number
	var keys := {} # key -> account number
	var kept := {} # account number -> [revision, progress as text]
	var asked: Array[String] = []
	var bent: Variant = null # an odd answer to give instead
	var made := 0

	func answer(what: String, body: Dictionary) -> Array:
		asked.append(what)
		if not up:
			return [0, null]
		if bent != null:
			return bent
		body = JSON.parse_string(JSON.stringify(body)) # over the wire everything is text
		match what:
			"collect":
				var link: String = str(body["secret"]).sha256_text()
				if not signed.has(link):
					return [200, {"wait": 1.0}]
				made += 1
				var key := str(made).sha256_text()
				keys[key] = signed[link]
				signed.erase(link)
				if not kept.has(keys[key]):
					kept[keys[key]] = [0, ""]
				return [200, {"key": key}]
			"sync":
				if not keys.has(body["key"]):
					return [401, {"no": "signed out"}]
				var row: Array = kept[keys[body["key"]]]
				if int(body["revision"]) != int(row[0]):
					return [200, {"revision": float(row[0]), "progress": JSON.parse_string(row[1]) if row[1] != "" else {}}]
				var text := JSON.stringify(body["progress"], "", true)
				if text != row[1]:
					row[0] += 1
					row[1] = text
				return [200, {"revision": float(row[0])}]
			"leave":
				keys.erase(body["key"])
			"forget":
				var who: Variant = keys.get(body["key"])
				if who == null:
					return [401, {"no": "signed out"}]
				kept.erase(who)
				for k: String in keys.keys():
					if keys[k] == who:
						keys.erase(k)
		return [200, {"ok": 1.0}]

func signed_game(cloud: Cloud, dir: String) -> Node:
	DirAccess.make_dir_recursive_absolute("user://" + dir)
	var m := game()
	m.save = SaveManager.new("user://%s/" % dir)
	m._go_home()
	m.account = m.Account.new(m)
	m.account.wire = cloud.answer
	m.add_child(m.account)
	return m

func wait(m: Node, secs: float) -> void:
	for i in int(secs * 10.0):
		m.account.step(0.1)

func sign_in(cloud: Cloud, m: Node, who := "ann") -> void:
	m.account.tap("cloud_in")
	cloud.signed[m.account.secret.sha256_text()] = who
	wait(m, 6.0)

func test_account() -> void:
	var cloud := Cloud.new()
	var a := signed_game(cloud, "a")
	var b := signed_game(cloud, "b")
	wait(a, 30.0)
	ok(cloud.asked.is_empty(), "who never signs in sends nothing")
	# Waiting for the page
	a.account.tap("cloud_open")
	a.account.tap("cloud_in")
	ok(a.account.secret.length() == 64 and a.account.code().length() == 4, "a secret, and a code to compare")
	wait(a, 30.0)
	ok(a.account.key == "" and cloud.asked.size() in range(4, 10), "it asks now and then (%d)" % cloud.asked.size())
	a.account.tap("cloud_cancel")
	var before := cloud.asked.size()
	wait(a, 30.0)
	ok(a.account.secret == "" and cloud.asked.size() == before, "cancelled")
	a.account.tap("cloud_in")
	wait(a, 610.0)
	ok(a.account.secret == "", "it gives up after ten minutes")
	# Two devices, one player
	a.save.data.merge({"levels": "3120", "medals": "01", "coins": 100, "best_time_ms": 90000, "villains": {"bosses": 4, "rivet_beat": 1}}, true)
	b.save.data.merge({"levels": "11033", "medals": "1", "coins": 70, "best_time_ms": 80000, "villains": {"bosses": 2, "bye_beat": 2}, "unlocked_cars": ["volt_hatch", "pony_gt", "dolphin"], "effects_volume": 3}, true)
	sign_in(cloud, a)
	ok(a.account.key != "" and a.account.secret == "" and int(cloud.kept["ann"][0]) == 1, "signed in and saved")
	sign_in(cloud, b)
	ok(b.save.data["levels"] == "31233" and b.save.data["medals"] == "11" and int(b.save.data["coins"]) == 100 and int(b.save.data["best_time_ms"]) == 80000, "the best of both")
	ok(b.save.data["villains"] == {"bosses": 4, "rivet_beat": 1, "bye_beat": 2} and int(b.save.data["effects_volume"]) == 3, "rivals too, and settings stay on the device")
	a.save.set_level_stars(5, 2)
	wait(a, 6.0)
	ok(a.save.data["levels"] == "312332" and a.save.data["unlocked_cars"].has("dolphin"), "and back again: " + a.save.data["levels"])
	before = cloud.asked.size()
	wait(a, 60.0)
	ok(cloud.asked.size() == before, "nothing new, nothing sent")
	# Not during a race
	a._pick_level(0)
	a._start_run(3)
	a.state = a.State.PLAYING
	a.save.set_level_stars(6, 3)
	wait(a, 60.0)
	ok(cloud.asked.size() == before, "never during a race")
	a._go_home()
	wait(a, 6.0)
	ok(cloud.asked.size() > before and str(cloud.kept["ann"][1]).contains("3123323"), "but right after it")
	# No connection
	cloud.up = false
	a.save.set_level_stars(7, 1)
	before = cloud.asked.size()
	wait(a, 1200.0)
	ok(a.account.trouble and a.account.key != "" and cloud.asked.size() - before in range(4, 12), "it tries less and less often (%d)" % (cloud.asked.size() - before))
	cloud.up = true
	wait(a, 330.0)
	ok(not a.account.trouble and str(cloud.kept["ann"][1]).contains("31233231"), "and catches up")
	# The key survives a restart, and the save file has none
	ok(not FileAccess.get_file_as_string("user://a/save.json").contains(a.account.key), "no key in the save")
	var again = a.Account.new(a)
	ok(again.key == a.account.key and again.revision == a.account.revision, "still signed in after a restart")
	again.free()
	# Odd answers never break or lose anything
	var stars: String = a.save.data["levels"]
	for odd: Array in [[200, null], [200, {}], [200, 7], [500, {"exc": "x"}], [429, null], [200, {"revision": "x"}], [200, {"revision": NAN, "progress": 7}], [200, {"revision": 1e30, "progress": {"levels": 5, "coins": "many", "villains": [1], "unlocked_cars": {"a": 1}, "best_time_ms": -4}}],
			[200, {"revision": 3.0, "progress": {"levels": "9999999999", "bow": "yes", "coins": NAN}}], [400, {"no": "odd progress"}]]:
		cloud.bent = odd
		a.account._agreed = ""
		a.account._next = 0.0
		wait(a, 20.0)
		ok(a.account.key != "" and a.account.revision >= 0, "survives %s" % [odd])
		for i in stars.length():
			ok(a.save.level_stars(i) >= stars[i].to_int() and a.save.level_stars(i) <= 3, "no star is lost")
		a.save.mend()
	cloud.bent = null
	wait(a, 700.0)
	ok(not a.account.trouble, "well again")
	# Google's logo on the menu
	a.account.open = false
	a._go_home()
	a.queue_redraw()
	await process_frame
	await process_frame
	ok(a.account._logo != null and a.tap_buttons.has("cloud_open") and a.tap_buttons["cloud_open"].size.y >= 44.0, "the logo is there and can be tapped")
	# The panel: big enough, apart, and nothing behind it
	for tall: float in [960.0, 1200.0]:
		root.size = Vector2i(540, int(tall))
		for mode: String in ["out", "waiting", "in", "sure", "gone"]:
			var k: String = b.account.key
			b.account.open = true
			b.account.key = k if mode in ["in", "sure"] else ""
			b.account.secret = "ab".repeat(32) if mode == "waiting" else ""
			b.account.sure = mode == "sure"
			b.account.gone = mode == "gone"
			b.queue_redraw()
			await process_frame
			await process_frame
			var rects: Array = b.tap_buttons.values()
			ok(rects.size() == (2 if mode in ["out", "gone"] else 3) and not b.tap_buttons.has("start"), "%s: the panel stands alone (%s)" % [mode, b.tap_buttons.keys()])
			for i in rects.size():
				ok(Rect2(0, 0, 540, b._vp().y).encloses(rects[i]) and rects[i].size.y >= 44.0, "it fits")
				for j in i:
					ok(not rects[i].intersects(rects[j]), "apart")
			b.account.key = k
	b.account.secret = ""
	b.account.gone = false
	b.account.sure = false
	# Signing out keeps the stars here
	stars = a.save.data["levels"]
	a.account.tap("cloud_out")
	ok(a.account.key == "" and a.save.data["levels"] == stars and cloud.keys.size() == 1, "signed out, stars stay")
	for file: String in ["account.json", "account.json.bak"]:
		var said: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://a/" + file))
		ok(typeof(said) == TYPE_DICTIONARY and said["key"] == "", "no key left in " + file)
	wait(a, 60.0)
	# Deleting asks once, needs a connection, and signs every device out
	sign_in(cloud, a)
	a.account.tap("cloud_yes")
	ok(cloud.kept.has("ann"), "not without asking")
	a.account.tap("cloud_delete")
	cloud.up = false
	a.account.tap("cloud_yes")
	ok(a.account.key != "" and a.account.trouble and cloud.kept.has("ann"), "no connection: not deleted, and it says so")
	cloud.up = true
	a.account.tap("cloud_yes")
	ok(a.account.key == "" and not cloud.kept.has("ann") and cloud.keys.is_empty(), "deleted")
	b.save.set_level_stars(9, 1)
	wait(b, 6.0)
	ok(b.account.key == "" and b.account.gone and b.save.level_stars(9) == 1 and cloud.kept.is_empty(), "the other device is signed out and keeps its stars")
	# Broken files
	for junk: String in ["", "{", "[]", "{\"key\":7}", "{\"key\":\"xyz\",\"revision\":-4}", "{\"key\":\"%s\",\"revision\":\"a\"}" % "z".repeat(64)]:
		for file: String in ["account.json", "account.json.bak"]:
			var f := FileAccess.open("user://a/" + file, FileAccess.WRITE)
			f.store_string(junk)
			f.close()
		var c = a.Account.new(a)
		ok(c.key == "" and c.revision == 0, "signed out by a broken file")
		c.free()
	done(a)
	done(b)

func test_seasons() -> void:
	var m := game(3)
	var s: Object = m.save
	var tags := ""
	var looks := {}
	var tunes := {}
	for which in range(1, GD.SEASONS.size() + 1):
		var stops := GD.roads_of(which, false)
		ok(stops.size() >= 8 and not GD.roads_of(which, true).is_empty(), "season %d has stops and side trips" % which)
		for k in stops.size():
			var i := stops[k]
			var road := GD.road(i)
			ok(GD.road_tag(i) == str(k + 1), "stops are counted in their season")
			ok(GD.beside(i, 1) == (stops[k + 1] if k + 1 < stops.size() else -1), "one after the other")
			if which == 1:
				continue
			# A season opens when the one before it is done, and not earlier
			var before: int = stops[k - 1] if k > 0 else GD.roads_of(which - 1, false)[-1]
			s.data["levels"] = "3".repeat(before)
			ok(not s.level_open(i), "%s is closed at first" % road["name"])
			s.data["levels"] = "3".repeat(before) + "1"
			ok(s.level_open(i), "%s opens after the road before it" % road["name"])
			ok(road["goal"].size() == 1 and str(road["place"]).length() <= 14 and str(road["country"]).length() in range(4, 20), "%s is complete" % road["name"])
			ok(GD.BOSSES.has(road["who"]), "%s has a boss" % road["name"])
			ok(not looks.has(road["look"]), "%s has its own look" % road["name"])
			looks[road["look"]] = true
			for j in k:
				var apart: Vector2 = (m._level_spot(i) - m._level_spot(stops[j])).abs()
				ok(maxf(apart.x, apart.y) >= 44.0, "%s is far enough from stop %d for a thumb (%s)" % [road["name"], j + 1, apart])
			s.data["levels"] = "3".repeat(i + 1)
			m._pick_level(i)
			m._start_run(3)
			ok(m.level == i and m.style_mode == road["look"] and is_equal_approx(m.stage_len, road["length"]), "it is itself")
			tunes[m.tune()] = true
			m.distance = m.stage_len
			ok(absf(m.bend_at(300.0)) < 0.01, "%s finishes straight" % road["name"])
			m._go_home()
	ok(tunes.has("MEDINA") and tunes.has("KORA") and tunes.has("HIGHLIFE") and tunes.has("HARBOUR"), "the music follows the coast: %s" % [tunes.keys()])
	# An old save of twelve stops, five trips: nothing moves, and season 2 is waiting
	s.data["levels"] = "33333333333331203"
	ok(s.level_stars(12) == 3 and s.level_stars(13) == 1 and s.level_stars(14) == 2 and s.level_stars(17) == 0 and s.level_open(18) and not s.level_open(19), "old stars stay where they were")
	m._pick_level(11)
	ok(m._next_stop() == -1 and m._beside(1) == 18, "the arrow goes on into season 2")
	m._pick_level(18)
	ok(m._beside(-1) == 11, "and back")
	s.data["levels"] = "3".repeat(11)
	m._pick_level(10)
	m._pick_level(11)
	ok(m._beside(1) == -1, "but not before season 1 is done")
	# The map: turn the page, never past the last
	m._open_map()
	ok(m.map_season == 1, "the map opens where you are")
	for id: String in ["season_next", "season_next", "season_next", "season_prev", "season_prev", "season_prev", "season_next"]:
		m.tap_buttons = {id: Rect2(0.0, 0.0, 540.0, 960.0)}
		m._handle_ui_tap(Vector2(270.0 + m._ox(), 300.0))
		ok(m.state == m.State.MAP and m.map_season in range(1, GD.SEASONS.size() + 1), "page %d" % m.map_season)
		m.queue_redraw()
	ok(m.map_season == 2, "season 2")
	done(m)

	# The turn-off to the Kalahari
	for way: String in ["left", "right", "endless", "duel", "locked"]:
		m = game(9)
		m.save.data["levels"] = "3".repeat(5 if way == "locked" else 12)
		m._pick_level(5)
		m._start_run(9, way == "duel", way == "endless")
		var worst := 0.0
		var seen := false
		var old: float = m.bend_at(300.0)
		for i in 60 * 45:
			if m.state in [m.State.COUNTDOWN, m.State.BOSS_INTRO]:
				m.state = m.State.PLAYING
			if m.state != m.State.PLAYING or m.distance > 2600.0:
				break
			m.hearts = 5.0
			m.energy = 90.0
			m.invuln_timer = 1.0
			steer(m, 0 if way == "left" else 3)
			m._process(DT)
			seen = seen or is_finite(m.passage.sign_y)
			worst = maxf(worst, absf(m.bend_at(300.0) - old))
			old = m.bend_at(300.0)
			var sh: float = m.passage.share()
			var inl: float = m.passage.inland()
			if not (sh >= 0.0 and sh <= 1.0 and inl >= 0.0 and inl <= 1.0 and is_finite(m.passage.slid())):
				ok(false, "the drift stays in its limits")
				break
		ok(seen == (way in ["left", "right"]), "%s: the sign %s" % [way, "hangs" if seen else "does not hang"])
		ok((m.level == 17) == (way == "left"), "%s: road %d" % [way, m.level])
		ok(m.repairs == 0 and worst < 4.0, "%s: the road never jumps (%.2f)" % [way, worst])
		done(m)
	# A whole drive: the sea goes, the sand comes, the dust blows, and it ends in the desert
	m = game(4)
	m.save.data["levels"] = "3".repeat(17)
	m._pick_level(17)
	m._start_run(4)
	var last := -1.0
	var back := 0.0
	var dusty := 0.0
	var lands := {}
	var jump := 0.0
	var before_col: Color = m.passage.colours()["sand"]
	for i in 60 * 150:
		if m.state in [m.State.COUNTDOWN, m.State.BOSS_INTRO]:
			m.state = m.State.PLAYING
		if m.state != m.State.PLAYING:
			break
		m.hearts = 5.0
		m.energy = 90.0
		m.invuln_timer = 1.0
		m._process(DT)
		var now: float = m.passage.inland()
		back = maxf(back, last - now)
		last = now
		dusty = maxf(dusty, m.passage.dust())
		lands[m.style_mode] = true
		var col: Color = m.passage.colours()["sand"]
		jump = maxf(jump, absf(col.r - before_col.r) + absf(col.g - before_col.g) + absf(col.b - before_col.b))
		before_col = col
	ok(lands.size() == 4 and last > 0.99 and back < 0.001, "the sea falls back and does not return (%s, %.2f)" % [lands.keys(), last])
	ok(dusty > 0.9 and jump < 0.03, "dust, and no jump of colour (%.3f)" % jump)
	# Nonsense is mended
	for junk: Array in [["NOWHERE", 100.0], ["VECTOR", INF], ["VECTOR", NAN], ["VECTOR", 1e9]]:
		m.passage.from = junk[0]
		m.passage.at = junk[1]
		m.passage.sign_y = NAN
		m.passage.mend()
		ok(m.passage.from == "" and not is_nan(m.passage.sign_y) and m.passage.share() == 1.0, "mended %s" % [junk])
	done(m)

func test_trips() -> void:
	var first: int = GD.LEVELS.size()
	if shard > 0: # can each one be finished, and is its goal fair?
		var i := first + shard - 1
		var won := 0
		var met := 0
		var hearts := 0.0
		var points: Array[int] = []
		var times: Array[int] = []
		var lives: Array[float] = []
		var walks := 0
		var bumps := 0
		for run in 16:
			var m := game(run, "pony_gt" if run % 2 else "volt_hatch")
			m.save.data["levels"] = "3".repeat(i)
			m._pick_level(i)
			m._start_run(i * 50 + run)
			ok(m.level == i, "the right road")
			var r := RandomNumberGenerator.new()
			r.seed = run
			var lane := 1
			var t := 0
			while m.state != m.State.WIN and m.state != m.State.EMPTY and t < 60 * 200:
				if m.state == m.State.PLAYING:
					if t % 28 == 0:
						lane = pick_lane(m) if r.randf() < 0.8 else r.randi_range(0, 3)
					steer(m, lane)
					if m.boost >= 99.0 and r.randf() < 0.01:
						m._try_activate_boost()
				m._process(DT)
				t += 1
			ok(m.state == m.State.WIN or m.state == m.State.EMPTY, "side trip %d ends" % i)
			ok(m.repairs == 0, "without repairs")
			walks += m.herd.crossings
			bumps += m.herd.bumps
			if m.state == m.State.WIN:
				won += 1
				hearts += m.hearts
				met += 1 if m.medal else 0
				points.append(m.score)
				times.append(int(m.run_time))
				lives.append(snappedf(m.hearts, 0.1))
			done(m)
		points.sort()
		times.sort()
		lives.sort()
		print("BOT trip %s: %d/16 finished, %.1f hearts, goal met %d, herds %d, bumps %d, points %s, times %s, life %s" % [GD.road_tag(i), won, hearts / maxf(1.0, won), met, walks, bumps, points, times, lives])
		ok(won >= 10, "side trip %d can be finished (%d of 16)" % [i, won])
		return

	var m := game(3)
	var s: Object = m.save
	s.data["levels"] = "3".repeat(first)
	for i in range(first, GD.road_count()):
		if not GD.is_trip(i): # a stop of a later season, see test_seasons
			continue
		var road: Dictionary = GD.road(i)
		var from := int(road["from"])
		s.data["levels"] = "3".repeat(from)
		ok(not s.level_open(i), "%s is closed at first" % road["name"])
		s.data["levels"] = "3".repeat(from) + "1"
		ok(s.level_open(i) and (GD.beside(from, 1) < 0 or s.level_open(GD.beside(from, 1))), "%s opens after stop %d" % [road["name"], from + 1])
		var before: String = s.data["levels"]
		s.set_level_stars(i, 2)
		ok(s.level_stars(i) == 2 and (s.data["levels"] as String).begins_with(before) and (GD.beside(from + 1, 1) < 0 or not s.level_open(GD.beside(from + 1, 1))), "its stars leave the coast alone")
		ok(GD.STYLES.has(road["look"]) and road["goal"].size() == 1 and str(road["place"]).length() <= 14 and str(road["country"]).length() in range(4, 20), "%s is complete" % road["name"])
		for land: String in road.get("lands", []):
			ok(GD.STYLES.has(land), "land " + land)
		if road.has("lands"): # it starts in the first land and gets to the last
			m._pick_level(i)
			m._start_run(3)
			m._change_land(0.99)
			ok(road["lands"][0] == road["look"] and m.style_mode == road["lands"][-1], "%s goes from land to land" % road["name"])
			m._go_home()
		for j in i:
			if GD.season(j) != GD.season(i): # another page of the map
				continue
			var apart: Vector2 = (m._level_spot(i) - m._level_spot(j)).abs()
			ok(maxf(apart.x, apart.y) >= 44.0, "%s is far enough from road %d for a thumb (%s)" % [road["name"], j + 1, apart])
		# Won: the result offers the map, and the arrows lead back to the coast
		s.data["levels"] = "3".repeat(maxi(first, i))
		m._pick_level(i)
		ok(m.level == i, "picked")
		m._start_run(3)
		ok(is_equal_approx(m.stage_len, road["length"]) and m.style_mode == road["look"], "it is itself")
		m.medal = false
		m._finish_run(true, "FINISH!")
		steps(m, 4.0)
		m.queue_redraw()
		ok(s.level_stars(i) >= 1 and m._next_stop() == -1 and not m.scenes.due(i), "stars, and no next stop")
		m._go_home()
		m._pick_level(m._beside(-1))
		ok(m.level == from, "back goes to the stop it came from")
		m._pick_level(i)
		ok(m._beside(1) == GD.beside(from, 1), "on goes to the stop after it")
		m._pick_level(from)
		s.data["levels"] = "3".repeat(maxi(first, i))
		ok(m._new_trip() == i, "the result card tells you about it")
		s.set_level_stars(i, 1)
		ok(m._new_trip() == -1, "until you have driven it")
	for junk: String in ["", "9", "3".repeat(200), "-----------------"]:
		s.data["levels"] = junk
		for i in GD.road_count() + 3:
			var open: bool = s.level_open(i)
			ok(not open or i < GD.road_count(), "odd saves are fine")
	m.level = 99
	m._repair()
	ok(m.level == GD.road_count() - 1, "no such road")
	done(m)
	# Endless and two players never meet elephants
	m = game(5)
	m.save.data["levels"] = "3".repeat(first)
	m._pick_level(first + 1)
	m._start_run(5, false, true)
	ok(m.herd.next == INF and m._road().has("place") and not m._road().has("herd"), "no elephants in endless")
	m._start_run(5, true)
	ok(m.herd.next == INF, "nor on the plain road")
	done(m)

	# Elephants: solid, harmless, and there is a way past
	for way: String in ["still", "straight", "nitro", "wild", "round"]:
		var harm := 0
		var bumps := 0
		var inside := 0
		var under := 0
		var stuck := 0
		for run in 12:
			var g := game(run)
			g.save.data["levels"] = "3".repeat(first)
			g._pick_level(first + 1)
			g._start_run(run)
			steps(g, 4.0)
			g.herd.next = g.distance + (40.0 if way != "still" else 0.0)
			var r := RandomNumberGenerator.new()
			r.seed = run
			var life: float = g.hearts
			var slow := 0
			var left := 0 # which way round, chosen once like a person does
			for i in 60 * 14:
				if not g.herd.busy():
					left = 0
				g.energy = 90.0
				g.robots.plan.clear()
				g.sprint.at_share = 2.0
				g.guests.next = ""
				g.hazard_timer = 99.0
				g.next_service_dist = 1e6
				if way != "wild" and i % 200 != 0:
					g.spawn_timer = 99.0
				g.rear_spawn_timer = 99.0
				if way == "nitro":
					g.boost = 100.0
					g._try_activate_boost()
				elif way == "wild" and i % 25 == 0:
					g.player_vx = r.randf_range(-450.0, 450.0)
				elif way == "round" and g.herd.busy():
					var gap_l: float = float(g.herd.herd[-1]["x"]) - 20.0 - g.ROAD_LEFT
					var gap_r: float = g.ROAD_RIGHT - float(g.herd.herd[0]["x"]) - 45.0
					if left == 0:
						left = 1 if gap_l + 90.0 > gap_r - 90.0 else -1
					var to: float = g.ROAD_LEFT + gap_l * 0.5 if left == 1 else g.ROAD_RIGHT - gap_r * 0.5
					g.player_vx = clampf((to - g.player_x) * 6.0, -300.0, 300.0)
				g._process(DT)
				slow += 1 if g.speed < 60.0 else 0
				for one: Dictionary in g.herd.herd:
					var size := float(one["size"])
					if absf(float(one["x"]) - g.player_x) < 31.0 * size + 2.0 and absf(float(one["y"]) - g.player_y) < 18.0 * size + 8.0:
						inside += 1
					for tc: Dictionary in g.traffic:
						if not bool(tc["wrecked"]) and absf(float(one["x"]) - float(tc["x"])) < 31.0 * size + float(tc["w"]) * 0.3 and absf(float(one["y"]) - float(tc["y"])) < 18.0 * size + float(tc["h"]) * 0.3:
							under += 1
				if i % 60 == 0:
					g.queue_redraw()
			bumps += g.herd.bumps
			stuck = maxi(stuck, slow)
			if way in ["round", "straight", "nitro", "still"] and g.hearts < life - 0.01:
				harm += 1
			ok(g.repairs == 0 and g.herd.crossings > 0, "%s %d: they came" % [way, run])
			done(g)
		print("BOT herd %s: bumps %d, frames inside %d, cars under %d, slow at most %.1f s, hurt %d" % [way, bumps, inside, under, stuck / 60.0, harm])
		ok(inside <= 12 and under == 0, "%s: nobody drives through an elephant (%d, %d)" % [way, inside, under])
		ok(stuck < 60 * 3, "%s: nobody is stuck" % way)
		ok(way != "round" or bumps == 0, "there is always a way past")
	for cut: String in ["die", "home", "pause", "numbers", "junk"]:
		var g := game(4)
		g.save.data["levels"] = "3".repeat(first)
		g._pick_level(first + 1)
		g._start_run(4)
		steps(g, 4.0)
		g.herd.arrive(200.0)
		match cut:
			"die": g._begin_dying(true, "OUT")
			"home": g._go_home()
			"pause":
				g._pause()
				steps(g, 1.0)
				g._resume()
			"numbers": g.herd.herd[0]["x"] = NAN
			"junk": g.herd.herd.append({"x": 1.0})
		steps(g, 8.0)
		g.queue_redraw()
		ok(g.repairs == 0 and is_finite(g.player_x), "elephants survive %s" % cut)
		ok(cut != "home" or not g.herd.busy(), "and are gone at home")
		done(g)

# The time gate: easy to miss, always brings you back, and only the looks change.
func test_gift() -> void:
	var m = await game()
	m.state = m.State.TITLE
	var draw := func():
		m.queue_redraw()
		await process_frame
		await process_frame
	for lines: Array in m.gift.PRINT:
		ok(lines.size() == 5 and lines.all(func(l): return str(l).length() == 5), "print is 5 by 5")
	for size: Vector2i in [Vector2i(540, 960), Vector2i(540, 1200), Vector2i(1280, 960)]:
		root.size = size
		await draw.call()
		ok(m.tap_buttons.has("gift_open") and m.tap_buttons["gift_open"].position.y > m._vp().y * 0.6, "the box sits at the bottom of the home screen")
		for more: bool in [false, true]:
			m.gift.show()
			m.gift.more = more
			await draw.call()
			var rects: Array = m.tap_buttons.values()
			ok(rects.size() == (6 if more else 5) and not m.tap_buttons.has("start"), "the gift panel stands alone")
			for i in rects.size():
				ok(Rect2(0, 0, 540, m._vp().y).encloses(rects[i]) and rects[i].size.x >= 44.0 and rects[i].size.y >= 44.0, "gift buttons fit")
				for j in i:
					ok(not rects[i].intersects(rects[j]), "gift buttons apart")
		m.gift.close()
	var seen := {}
	m.gift.show()
	for k in ["gift_3", "gift_1", "gift_2"]:
		await draw.call()
		touch(m, true, m.tap_buttons[k].get_center() + Vector2(m._ox(), 0))
		touch(m, false, Vector2.ZERO)
		var url: String = m.gift.link()
		seen[url] = true
		ok(url.begins_with("https://") and url.ends_with("/gift/" + m.gift.NAMES[k.right(1).to_int() - 1]) and not (url + m.gift.WORDS).to_lower().contains("rager"), "the link keeps the secret: " + url)
	ok(seen.size() == 3, "three wrappings, three links")
	ok(not m.save.data["bow"], "no bow yet")
	await draw.call()
	touch(m, true, m.tap_buttons["gift_send"].get_center() + Vector2(m._ox(), 0))
	ok(m.gift.open and m.gift.told == "LINK COPIED" and m.gift.more, "copied, with other ways to send it")
	ok(m.save.data["bow"] and m.save.get_script().new(m.save._save_path.get_base_dir() + "/").data["bow"], "who gives gets a bow, and keeps it")
	m._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(m.gift.open, "the panel is still there when you come back from the share sheet")
	m._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(not m.gift.open and m.state == m.State.TITLE, "back closes the gift, not the game")
	m.gift.show()
	m._start_run(3)
	ok(not m.gift.open, "a race closes it")
	steps(m, 2.0)
	await draw.call()
	ok(m.repairs == 0, "the bow rides along")
	root.size = Vector2i(540, 960)
	done(m)

func test_eras() -> void:
	var came := 0
	var kinds := {}
	for i in 200:
		var m := game(i)
		m.level = 10
		m.level_rules = GD.LEVELS[10]
		m.guests.start()
		m.eras.start()
		if m.eras.next != "":
			came += 1
			kinds[m.eras.next] = true
			ok(m.guests.next == "", "one wonder a road") if m.guests.next != "" else null
		m.level = 6
		m.eras.start()
		ok(m.eras.next == "", "not before stop 10") if m.eras.next != "" else null
		m._start_run(i, true)
		ok(m.eras.next == "", "not on the plain road") if m.eras.next != "" else null
		done(m)
	ok(came > 90 and came < 150 and kinds.size() == 5, "now and then, and all five times (%d of 200, %d)" % [came, kinds.size()])

	for id: String in load("res://scripts/eras.gd").TIMES:
		ok(GD.STYLES.has(id), "%s has a look" % id)
		for way: String in ["through", "past"]:
			for run in 3:
				var m := game(run)
				m.save.data["levels"] = "3".repeat(12)
				m._pick_level(9 + run)
				m._start_run(run)
				steps(m, 3.0)
				var look: String = m.style_mode
				m.eras.open_gate(id)
				var been := 0
				var back := false
				for i in 60 * 45:
					m.energy = 90.0
					m.hearts = 5.0
					m.sprint.at_share = 2.0
					if m.state != m.State.PLAYING:
						break
					if not m.eras.gate.is_empty():
						var x := float(m.eras.gate["x"])
						m.player_x = x if way == "through" else (x + 120.0 if x < 270.0 else x - 120.0)
						m.player_vx = 0.0
					m._process(DT)
					if m.eras.here != "":
						been += 1
						ok(m.style_mode == id, "you see it") if m.style_mode != id else null
						ok(m.folk.folk.is_empty() and m.emergency_scenes.is_empty(), "nobody from today") if not m.folk.folk.is_empty() else null
					elif been > 0:
						back = true
					if i % 40 == 0:
						m.queue_redraw()
				if way == "through":
					ok(been > 60 * 18 and been < 60 * 27 and back and m.style_mode == look, "%s %d: %.0f seconds there, and back to today" % [id, run, been / 60.0])
				else:
					ok(been == 0 and m.eras.gate.is_empty() and m.style_mode == look, "%s %d: missed, and nothing happens" % [id, run])
				ok(m.repairs == 0, "%s: without repairs" % id)
				done(m)
		for cut: String in ["die", "home", "pause", "numbers", "junk", "boss", "restart", "leg"]:
			var m := game(4)
			m.save.data["levels"] = "3".repeat(12)
			m._pick_level(10)
			m._start_run(4, false, cut == "leg")
			steps(m, 3.0)
			var today: String = m.style_mode
			m.eras.go(id)
			steps(m, 1.0)
			match cut:
				"die": m._begin_dying(true, "OUT")
				"home": m._go_home()
				"pause":
					m._pause()
					steps(m, 1.0)
					m._resume()
				"numbers": m.eras.t = NAN
				"junk": m.eras.gate = {"id": "NOWHERE", "x": NAN}
				"boss": m.distance = m.stage_len * 0.9
				"restart": m._start_run(5)
				"leg": m._next_leg()
			steps(m, 2.0)
			m.queue_redraw()
			ok(m.repairs == 0 and is_finite(m.player_x) and GD.STYLES.has(m.style_mode), "%s survives %s" % [id, cut])
			if cut in ["home", "boss", "restart", "leg", "numbers"]:
				ok(m.eras.here == "" and not m.style_mode in m.Eras.TIMES, "%s: today again after %s (%s, was %s)" % [id, cut, m.style_mode, today])
			done(m)

# ─── BILLBOARDS ───────────────────────────────────────────────────────────────

func test_signs() -> void:
	var m := game()
	var S = m.signs
	ok(S.ads.size() == 51, "all ads are in the pack, got %d" % S.ads.size())
	for ad: Dictionary in S.ads:
		ok(ad["pic"] != null, "%s has its picture" % ad["id"])
	for kind: String in S.SIZES:
		ok(S.ads.any(func(a): return a["kind"] == kind), "there is a " + kind)
	# Every ad gets its turn
	var kinds: Array[String] = ["board", "poster"]
	var had := {}
	for i in 10:
		had[S._draw_one(kinds)["id"]] = true
	ok(had.size() == 10, "ten signs, ten different ads")
	# Each country has its own, and never those of another
	for i in GD.road_count():
		m.level = i
		var land := str(GD.road(i)["country"])
		var home := 0
		for k in 20:
			var ad: Dictionary = S._draw_one(["board"] as Array[String])
			home += 1 if land in ad["in"] else 0
			ok(land in ad["in"] or (ad["in"].is_empty() and not land in ["SOUTH AFRICA", "MOZAMBIQUE", "KENYA", "DJIBOUTI", "EGYPT", "ZAMBIA", "BOTSWANA", "LIBYA", "TUNISIA", "ALGERIA", "MOROCCO", "SENEGAL", "SIERRA LEONE", "GHANA", "NIGERIA", "CAMEROON", "GABON", "ANGOLA", "NAMIBIA", "BENIN", "CONGO"]), "%s may hang in %s" % [ad["id"], land])
		ok(home == 20 or home == 0, "%s: all or none from here" % land)
	m.level = 0

	# Broken packs
	var dir := "user://ads"
	DirAccess.make_dir_recursive_absolute(dir)
	var pack := dir + "/pack.json"
	S.read(dir + "/nothing.json")
	ok(S.ads.is_empty(), "no pack, no ads")
	var junk: Array[String] = ["", "null", "[]", "{", "7", "{\"ads\":7}", "{\"ads\":[7,null,[],{}]}", "{\"ads\":[{\"id\":7,\"kind\":[]}]}", "{\"ads\":[{\"id\":\"a\",\"kind\":\"moon\"}]}", "{\"ads\":{\"id\":\"a\"}}"]
	for text in junk:
		var f := FileAccess.open(pack, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		S.read(pack)
		ok(S.ads.is_empty(), "nothing from " + text)
		m.signs.signs.clear()
		m.signs.put(300.0)
		m.queue_redraw()
		await process_frame
		await process_frame
		ok(S.signs.size() == 1 and S.signs[0]["ad"]["id"] == "house", "our own sign instead, " + text)
	var many: Array = [{"id": "gone", "until": "2020-01-01"}, {"id": "later", "from": "2090-01-01"}, {"id": "now", "from": "2026-01-01", "until": "2030-01-01", "picture": "../../secret.txt", "frames": 1e300},
		{"id": "now", "kind": "poster"}, {"id": "x".repeat(300), "frames": -4, "picture": "none.png"}, {"id": "fly", "kind": "banner"}, {"id": "van", "kind": "van"}]
	for i in 100:
		many.append({"id": "n%d" % i, "picture": 5, "frames": "two"})
	var f := FileAccess.open(pack, FileAccess.WRITE)
	f.store_string(JSON.stringify({"ads": many}))
	f.close()
	S.read(pack, "2027-01-01")
	ok(S.ads.size() == S.MOST, "a pack is never too big, got %d" % S.ads.size())
	ok(S.ads[0]["id"] == "now" and S.ads.filter(func(a): return a["id"] == "now").size() == 1, "dates are kept, and no ad twice")
	ok(S.ads.all(func(a): return a["pic"] == null and a["frames"] >= 1 and a["frames"] <= 12 and a["id"].length() <= 24), "nothing odd gets through")
	ok(not S.take_off() and S.plane.is_empty(), "no plane without a banner")
	# Pictures of the wrong shape or size are not used
	ok(S._picture("res://ads/zap.png", "board", 1) != null and S._picture("res://ads/zap.png", "poster", 1) == null and S._picture("res://ads/zap.png", "board", 4) == null, "a stretched picture is refused")
	ok(S._picture("res://icon.png", "board", 1) == null and S._picture("res://ads/pack.json", "board", 1) == null, "so is one that is not an ad")
	S.read(S.PACK)
	m.queue_redraw()
	await process_frame
	done(m)

	# On every road and every screen: one at a time, beside the road, whole on the screen, and it does come
	var flights := 0
	var sizes: Array[Vector2i] = [Vector2i(540, 1170), Vector2i(540, 960), Vector2i(1600, 900)]
	for size in sizes:
		root.size = size
		for lv in GD.road_count():
			m = game(lv)
			m.save.data["levels"] = "3".repeat(12)
			m.level = lv
			m._start_run(lv)
			var came := 0
			var over := 0
			var cut := 0
			var crowd := 0
			var last := {}
			var whole: bool = size == sizes[0] # one time the whole road, to count them
			if not whole:
				m.signs.next = 300.0
			for i in 60 * (240 if whole else 45):
				if m.state == m.State.WIN or m.distance >= m.stage_len:
					break
				m.hearts = 5.0
				m.energy = 90.0
				m.invuln_timer = 1.0
				m._process(DT)
				crowd = maxi(crowd, m.signs.signs.size() + int(not m.signs.plane.is_empty()))
				if not m.signs.plane.is_empty():
					flights += 1
					if not is_same(m.signs.plane, last):
						came += 1
						last = m.signs.plane
					for k in 5:
						var y: float = float(m.signs.plane["y"]) + m.signs.PLANE_LONG * 0.25 * float(k)
						var x: float = m.ROAD_RIGHT + m.signs.PLANE_X + m.bend_at(y)
						over += int(x - 18.0 < m.ROAD_RIGHT + m.bend_at(y))
						cut += int(x + 7.0 > m.W + m._ox() + 0.5)
				if not m.signs.signs.is_empty():
					var one: Dictionary = m.signs.signs[0]
					if not is_same(one, last):
						came += 1
						last = one
					var r: Rect2 = m.signs.rect_of(one)
					r.position.x += m.bend_at(float(one["y"]))
					for y: float in [r.position.y, r.get_center().y, r.end.y]:
						over += int(r.position.x < m.ROAD_RIGHT + m.bend_at(y) + 2.0)
					cut += int(r.end.x > m.W + m._ox() + 0.5)
			var name := "%s on %s" % [GD.road(lv)["name"], size]
			ok(crowd <= 1, name + ": one at a time")
			ok(over == 0, name + ": never over the road (%d)" % over)
			ok(cut == 0, name + ": never cut off (%d)" % cut)
			var looks: Array = GD.road(lv).get("lands", [GD.road(lv)["look"]])
			if not looks.any(func(l): return GD.STYLES[l].get("land", "beach") in ["tunnel", "avenue", "square"]):
				ok(came >= 1, name + ": a sign came by")
			if whole:
				ok(m.distance > m.stage_len * 0.9, name + ": driven to the end")
				ok(came <= 2, name + ": a calm road, %d signs" % came)
			ok(m.repairs == 0, name + ": without repairs")
			done(m)
	root.size = Vector2i(540, 960)

	ok(flights > 0, "planes fly")

	# With or without signs, the race is the same
	var ends: Array = []
	for i in 2:
		m = game(91)
		for k in 60 * 40:
			m.hearts = 5.0
			m.energy = 90.0
			m.player_vx += sin(k * 0.05) * 30.0
			if i == 1:
				m.signs.next = INF
			m._process(DT)
		ends.append([m.distance, m.score, m.player_x, m.near_misses, m.takedowns, m.rng.state])
		done(m)
	ok(ends[0] == ends[1], "signs change nothing: %s" % [ends])

	# Each one is counted once, when it was really in view, and kept
	m = game(5)
	m.signs.next = INF
	m.signs.put(m._hud_h() + 100.0, m.signs.ads[0])
	var id: String = m.signs.ads[0]["id"]
	for i in 90:
		if i % 3 == 0:
			m.queue_redraw()
			await process_frame
		m.signs._count(DT)
	ok(int(m.save.data["signs_seen"].get(id, 0)) == 1, "seen once: %s" % m.save.data["signs_seen"])
	m.signs.signs[0]["y"] = -200.0
	for i in 60:
		m.queue_redraw()
		await process_frame
		m.signs._count(DT)
		if i == 5:
			m.signs.signs[0]["y"] = m._hud_h() + 20.0 # half behind the top bar
	ok(int(m.save.data["signs_seen"].get(id, 0)) == 1, "a sign you can not see whole does not count")
	m.save.save_data()
	m.save.load_all()
	ok(int(m.save.data["signs_seen"].get(id, 0)) == 1, "the count is kept")
	ok(not JSON.stringify(m.save.sync_queue).contains("signs"), "and is not sent along")
	m.signs.signs[0]["y"] = NAN
	steps(m, 0.2)
	ok(m.signs.signs.is_empty(), "a sign without a place goes away")
	# A plane passes, is seen once, and leaves. One without a place goes away too
	m.save.data["signs_seen"] = {}
	m.traffic.clear()
	ok(m.signs.take_off(), "a plane takes off")
	var banner: String = m.signs.plane["ad"]["id"]
	for i in 60 * 30:
		if i % 6 == 0:
			m.queue_redraw()
			await process_frame
		m.signs.coast(DT, 0.0)
		m.signs._count(DT)
		if m.signs.plane.is_empty():
			break
	ok(m.signs.plane.is_empty(), "and is gone after a while")
	ok(m.save.data["signs_seen"] == {banner: 1}, "its banner was seen once: %s" % m.save.data["signs_seen"])
	m.signs.take_off()
	m.signs.plane["y"] = NAN
	steps(m, 0.1)
	ok(m.signs.plane.is_empty(), "a plane without a place goes away")
	m.signs.put(300.0)
	m.signs.take_off()
	m._go_home()
	ok(m.signs.plane.is_empty(), "no plane behind the menu")
	ok(m.signs.signs.is_empty(), "no signs behind the menu")
	done(m)
