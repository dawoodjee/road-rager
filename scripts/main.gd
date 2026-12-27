extends Node2D

# Road Rager — 0.2 "Head to head"
# See ROADMAP.md for the plan and DESIGN.md for the rules. tests/run_all.sh must pass.
#
# Coordinates: gameplay and UI both live in a 540-wide column that is centred on any screen.
# `_ox()` is the gap to the left of that column. Only the draw transforms and touch input use it.

const GameData := preload("res://scripts/game_data.gd")
const RealBends := preload("res://scripts/real_bends.gd")
const Passage := preload("res://scripts/passage.gd")
const SaveManager := preload("res://scripts/save_manager.gd")
const SoundFX := preload("res://scripts/sound_fx.gd")
const Soak = preload("res://scripts/soak.gd")
const Guard := preload("res://scripts/guard.gd")
const PixelFont := preload("res://scripts/pixel_font.gd")
const Duel := preload("res://scripts/duel.gd")
const Audience := preload("res://scripts/audience.gd")
const Updates := preload("res://scripts/updates.gd")
const Account := preload("res://scripts/account.gd")
const Robots := preload("res://scripts/robots.gd")
const Guests := preload("res://scripts/guests.gd")
const Scenes := preload("res://scripts/scenes.gd")
const Sprint := preload("res://scripts/sprint.gd")
const Folk := preload("res://scripts/folk.gd")
const Signs := preload("res://scripts/signs.gd")
const Herd := preload("res://scripts/herd.gd")
const Surprise := preload("res://scripts/surprise.gd")
const Villains := preload("res://scripts/villains.gd")
const Gift := preload("res://scripts/gift.gd")
const Eras := preload("res://scripts/eras.gd")
const Scenery := preload("res://scripts/scenery.gd")

const W := 540.0
const H := 960.0
const ROAD_LEFT := 86.0
const ROAD_RIGHT := 454.0
const ROAD_W := ROAD_RIGHT - ROAD_LEFT
const PLAYER_W := 36.0
const PLAYER_H := 68.0
const HUD_H := 76.0
const SPAWN_TOP_Y := -680.0
const LONG_VIEW_DURATION := 11.0
const MAX_HEARTS := 5.0
const FLAT_TIRE_DURATION := 4.4
const BOSS_INTRO_DURATION := 3.6
const BEAM_HALF := 24.0
const PACE := 0.8 # how fast the road goes by. Steering is not touched, so lower is easier.
const PX_SPEED := 2.45 * PACE # screen pixels a second for each point of speed
const M_SPEED := 0.24 * PACE # metres a second for each point of speed
const DIAL := 0.6 # what the speedometer makes of it: about 200 km/h flat out, 260 with nitro
const STORY_TIME := 8.0
const PLACE_TIME := 2.8 # the name of the place comes first
const MENU_PACE := 230.0 # pixels a second
const COUNTDOWN_DURATION := 1.5 # after coming back from pause
const RESULT_LOCK := 0.6 # ignore frantic taps when the result card appears
const MAX_STEP := 1.0 / 30.0 # physics never takes a bigger step than this
const MAX_FRAME := 0.1 # a lag spike never skips more than this
const STAR_HEARTS := 3.0
const KEY_STEER := 2600.0 # arrow keys: across one lane in about a third of a second
const PX_PER_M := 2.45 / 0.24 # screen pixels per metre of road
const FINISH_ROLL := 1.5 # roll over the line before the result card
const SLOWMO_TIME := 0.9
const SLOWMO_RATE := 0.35

enum State { TITLE, PLAYING, BOSS_INTRO, PAUSED, DYING, WIN, EMPTY, COUNTDOWN, LOBBY, MAP, SCENE }

var state := State.TITLE
var prev_play_state := State.PLAYING
var save
var sfx
var duel # the other player, see duel.gd
var scenery # what stands beside the road, see scenery.gd
var verge_cd := 0.0 # since the last thing you drove into beside the road
var _was_off := false
var guests # rare visitors, see guests.gd
var signs # billboards, see signs.gd
var folk # people beside and on the road, see folk.gd
var herd # elephants, see herd.gd
var villains # the rival gang, see villains.gd
var surprise # one big moment a road, see surprise.gd
var passage # one land into the next, and the turn-off, see passage.gd
var place_from := 0.0 # when the name of this place was last shown
var map_season := 1
var gift: Gift
var eras # time travel, see eras.gd
var sprint # a rival who wants to race, see sprint.gd
var scenes # Jr's story, see scenes.gd
var robots # robots, weapons and traps, see robots.gd

var car_id := "volt_hatch"
var level := 0
var level_heat := Vector2(0.0, 1.0) # how busy the road is at the start and at the end
var level_rules := {}
var stage_len: float = GameData.STAGE_COAST_DISTANCE
var boss_at := 0.8 # share of the road where the boss turns up
var letters: PixelFont
var guard: Guard
var style_mode := "VECTOR" # "VECTOR" (DAY), "SYNTH" (NIGHT), "PIXEL" (RETRO)

# Camera / Drone Long-View
var world_zoom := 1.0
var long_view_timer := 0.0

# Run & Combat state
var player_x := 270.0
var player_y := 720.0
var player_vx := 0.0
var player_tilt := 0.0
var braking_visual := false
var speed := 0.0
var energy := 100.0
var boost := 50.0
var boosting := false
var rage := 0.0 # 0 to 100, filled by close calls, drafting and takedowns
var rage_time := 0.0 # seconds of rage left
var hearts := MAX_HEARTS
var repair_spawned := false
var fail_reason := ""
var pothole_hits := 0
var flat_tire_timer := 0.0
var oil_slip_timer := 0.0
var damage_flash := 0.0

# 2.1s Dramatic Wreck / Coast-out
var dying_timer := 0.0
var dying_is_wreck := true
var dying_spin := 0.0
var dying_spin_vel := 0.0
var dying_blast_stage := 0

var distance := 0.0
var score := 0
var run_time := 0.0
var near_misses := 0
var takedowns := 0
var takedown_streak := 0
var takedown_streak_timer := 0.0
var hitstop_timer := 0.0
var crashes := 0
var combo := 0
var combo_timer := 0.0
var shake := 0.0
var shake_offset := Vector2.ZERO
var invuln_timer := 0.0 # after a crash: nothing can hurt you
var scrape_timer := 0.0 # after a scrape: only another scrape is ignored
var countdown_timer := 0.0
var result_time := 0.0
var finish_roll := 0.0
var roll_dist := 0.0
var endless := false # one road after the other, until you are out
var leg := 0 # how many roads are behind you
var trip := 0.0 # and how many metres that was
var gate_y := INF # the gate you just drove through
var flash := 0.0 # light that hides the change of land
var slowmo_timer := 0.0 # real seconds left of slow motion
var _golden_pal := {}
var _golden_at := -1.0
var stars: Array[bool] = [false, false, false] # finish, boss, hearts
var medal := false # met the goal of this road
var on_web := OS.has_feature("web")
var car_scale := 1.0 # only for cars drawn on menus
var intro := 0.0 # seconds left of the start-up drive
var safe_top := 0.0 # height of a phone's camera cut-out
var slipstream_active := false
var regen_active := false
var scroll_offset := 0.0
var coast_phase := 0.0
var wave_time := 0.0
var last_pickup_dist := 0.0
var next_emergency_dist := 1400.0
var last_run_summary := {}
var audience: Audience = null # counts races without knowing who plays; null in tests and debug builds
var takedown_banner_text := ""
var takedown_banner_sub := ""
var takedown_banner_timer := 0.0

# Final 20% Center-Screen Boss Pause Intro & Boss state
var boss_intro_done := false
var sound_panel := false
var slider_held := "" # the volume being dragged
var slider_finger := -1
var updates: Node # only in a released game
var account: Node # only in a released game, and in tests
var mph := false # the speedometer follows the country
var boss_intro_timer := 0.0
var boss_spawned := false
var boss_defeated := false
var boss := {}

# Touch / Drag + Double-Tap Boost
var pointer_down := false
var pointer_id := -1
var pointer_start := Vector2.ZERO
var pointer_last := Vector2.ZERO
var drag_throttle := 0.0
var last_tap_ms := -9999
var tap_buttons := {}

# Entities (Ghost car removed!)
var traffic: Array = []
var pickups: Array = []
var hazards: Array = []
var emergency_scenes: Array = []
var sparks: Array = []
var smoke_puffs: Array = []
var skid_marks: Array = []
var parts: Array = [] # wheels, doors and bumpers that came off
var popups: Array = []
var roadside_items: Array = []
var spawn_timer := 0.9
var rear_spawn_timer := 1.8
var hazard_timer := 3.2
var pickup_timer := 3.4
var quarter := 0 # quarters of the road already passed
var next_service_dist := 900.0 # the next police car or ambulance
var service_count := 0

var rng := RandomNumberGenerator.new() # race events only: same seed, same race
var fx_rng := RandomNumberGenerator.new() # scenery, sparks and other decoration

func _ready() -> void:
	rng.randomize()
	fx_rng.randomize()
	get_tree().quit_on_go_back = false
	var soaking := Soak.wanted()
	save = SaveManager.new(Soak.SAVES) if soaking else SaveManager.new()
	guard = Guard.new(Soak.SAVES if soaking else "user://")
	car_id = str(save.data.get("selected_car", "volt_hatch"))
	if not GameData.CARS.has(car_id) or not GameData.CARS[car_id]["starter"]:
		car_id = "volt_hatch"
	letters = PixelFont.new()
	mph = GameData.uses_mph(_time_zone(), OS.get_locale(), int(Time.get_time_zone_from_system()["bias"]))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	level = clampi(int(save.data["level"]), 0, GameData.road_count() - 1)
	if not save.level_open(level):
		level = 0
	_show_title_look()

	sfx = SoundFX.new()
	# Two crashes in a row: start quietly, in case sound is the cause on this device.
	sfx.enabled = bool(save.data.get("sound_enabled", true)) and guard.bad_exits < 2
	add_child(sfx)
	_use_volumes()
	duel = Duel.new(self)
	robots = Robots.new(self)
	guests = Guests.new(self)
	scenes = Scenes.new(self)
	sprint = Sprint.new(self)
	folk = Folk.new(self)
	signs = Signs.new(self)
	herd = Herd.new(self)
	surprise = Surprise.new(self)
	passage = Passage.new(self)
	villains = Villains.new(self)
	eras = Eras.new(self)
	scenery = Scenery.new(self)
	gift = Gift.new(self)
	Gift.Share.quiet = soaking
	var from_link := Duel.code_in_address()
	if from_link == "GIFT": # came out of a gift box
		save.data["bow"] = true
		save.save_data()
	else:
		duel.join_link(from_link)
	if soaking:
		add_child(Soak.new(self))
	elif Audience.wanted():
		audience = Audience.new(self)
		add_child(audience)
	if not soaking and Updates.wanted():
		updates = Updates.new()
		add_child(updates)
	if not soaking and Account.wanted():
		account = Account.new(self)
		add_child(account)

	_read_safe_area()
	_update_layout_metrics()
	_seed_roadside()
	if get_tree().current_scene == self and not on_web: # the web page has its own, while it downloads
		intro = INTRO_TIME
	queue_redraw()

func _time_zone() -> String:
	if on_web:
		return str(JavaScriptBridge.eval("(function(){try{return Intl.DateTimeFormat().resolvedOptions().timeZone||''}catch(e){return ''}})()", true))
	return Audience.zone_here()

func _shown_speed() -> int:
	return roundi(speed * DIAL * (0.621371 if mph else 1.0))

func _vp() -> Vector2:
	var sz := get_viewport_rect().size
	return Vector2(maxf(W, sz.x), maxf(H, sz.y))

func _update_layout_metrics() -> void:
	var vp := _vp()
	player_y = clampf(vp.y * 0.71, 660.0, vp.y - 260.0)

func _ox() -> float:
	return (_vp().x - W) * 0.5

func _full_rect() -> Rect2:
	var vp := _vp()
	return Rect2(-_ox(), 0.0, vp.x, vp.y)

func _hud_h() -> float:
	return HUD_H + safe_top

func _read_safe_area() -> void:
	if not OS.has_feature("mobile"):
		return
	var win := DisplayServer.window_get_size()
	if win.y > 0:
		safe_top = clampf(float(DisplayServer.get_display_safe_area().position.y) * _vp().y / float(win.y), 0.0, 64.0)

func _set_ui_transform() -> void:
	draw_set_transform(Vector2(_ox(), 0.0), 0.0, Vector2.ONE)

func _is_dark() -> bool:
	return bool(_style().get("lamp_glow", false))

func _style() -> Dictionary:
	return GameData.STYLES.get(style_mode, GameData.STYLES["VECTOR"])

# Behind the menu you see the road you are about to drive.
func _show_title_look() -> void:
	style_mode = str(GameData.road(level)["look"])

func _roll_prop_kind(idx := -1) -> String:
	# Subtle, sparse, scenic streetlights ONLY in dark mode (~1 every 9-10 props!)
	if _is_dark():
		var gap := int(9.0 * (1.0 + _ox() / 170.0)) # same spacing on wide screens
		if idx >= 0 and idx % gap == 3:
			return "streetlight"
		if idx < 0 and fx_rng.randf() < 0.8 / float(gap):
			return "streetlight"
	return scenery.roll(passage.plants())

# With land on both sides, every second thing stands on the right.
func _right_too() -> bool:
	return passage.inland() > 0.9 and not _is_dark() and fx_rng.randf() < 0.5

# Wider screens show more beach, so spread the scenery out and plant more of it.
func _prop_offset() -> float:
	return fx_rng.randf_range(20.0, 100.0 + _ox())

func _seed_roadside() -> void:
	roadside_items.clear()
	var cursor_y := -920.0
	var idx := 0
	while cursor_y < 1850.0:
		var kind := _roll_prop_kind(idx)
		roadside_items.append({
			"y": cursor_y,
			"kind": kind,
			"right": _right_too(),
			"offset": 10.0 if kind == "streetlight" else _prop_offset(),
			"scale": fx_rng.randf_range(0.88, 1.28),
			"fronds": fx_rng.randi_range(6, 7),
			"lean": fx_rng.randf_range(-13.0, 13.0),
			"rot": fx_rng.randf_range(0.0, TAU),
			"color": [Color("#ef4444"), Color("#38bdf8"), Color("#facc15")][fx_rng.randi_range(0, 2)],
		})
		cursor_y += fx_rng.randf_range(84.0, 158.0) / (1.0 + _ox() / 170.0)
		idx += 1

func _current_car() -> Dictionary:
	return GameData.CARS[car_id]

func _is_ev() -> bool:
	return _current_car()["team"] == "EV"

func _pal() -> Dictionary:
	var base: Dictionary = passage.colours()
	var g := _golden()
	if g <= 0.0:
		return base
	if absf(g - _golden_at) > 0.004:
		_golden_at = g
		_golden_pal = base.duplicate()
		for k in GameData.GOLDEN:
			_golden_pal[k] = (base[k] as Color).lerp(GameData.GOLDEN[k], g)
	return _golden_pal

# 0 = midday, 1 = golden hour. Day races start bright and finish at sunset.
func _golden() -> float:
	if not _style().has("golden") or state == State.TITLE or state == State.MAP or state == State.LOBBY:
		return 0.0
	return smoothstep(0.25, 0.85, distance / stage_len)

func _zoom_pivot() -> Vector2:
	return Vector2(W * 0.5, player_y + 42.0)

# ─── SLOW BENDS ───────────────────────────────────────────────────────────────
# Only the drawing bends. The race itself runs on a straight road, so rules, bots and two-player races never notice.
var bend_x := 0.0 # what is being drawn now sits this far to the side
var bend_turn := 0.0

# How far the road is to the side at this height. It travels with the road, and is straight in the menu, at the start and at the finish.
func bend_at(y: float) -> float:
	if state == State.TITLE or state == State.LOBBY: # a calm drive behind the menu
		return 15.0 * sin((y - coast_phase) * TAU / 1900.0)
	if state == State.MAP:
		return 0.0
	var from := stage_len - GameData.LEG if duel.knockout else 0.0
	var ease_in := smoothstep(0.0, 260.0, distance - from) * smoothstep(0.0, 260.0, stage_len - distance)
	var road := _road()
	var row := str(road.get("row", road["look"]))
	if road.has("at") and RealBends.ROADS.has(row): # a real place bends like the real road
		return ease_in * RealBends.sway(row, distance + roll_dist - from + (player_y - y) / PX_PER_M)
	var b: Array = road["bends"]
	var wy := y - coast_phase
	return ease_in * (float(b[0]) * sin(wy * TAU / float(b[1])) + float(b[2]) * sin(wy * TAU / float(b[3]) + 1.0))

# Everything drawn after this follows the road at this height.
func _on_bend(y: float) -> void:
	bend_x = bend_at(y)
	bend_turn = -atan((bend_at(y + 30.0) - bend_at(y - 30.0)) / 60.0)
	_set_world_transform()

func _off_bend() -> void:
	bend_x = 0.0
	bend_turn = 0.0
	_set_world_transform()

func bent(pts: PackedVector2Array) -> PackedVector2Array:
	for i in pts.size():
		pts[i].x += bend_at(pts[i].y)
	return pts

# A stripe along the whole road.
func strip(x: float, wide: float, col: Color, wb: Rect2) -> void:
	var line := PackedVector2Array()
	var y := wb.position.y
	while y < wb.end.y + 40.0:
		line.append(Vector2(x + wide * 0.5 + bend_at(y), y))
		y += 40.0
	draw_polyline(line, col, wide)

func _set_world_transform(local_pos := Vector2.ZERO, rot := 0.0) -> void:
	local_pos.x += bend_x
	if local_pos.y != 0.0:
		rot += bend_turn
	var pivot := _zoom_pivot()
	var base := pivot - pivot * world_zoom + shake_offset + Vector2(_ox(), 0.0)
	draw_set_transform(base + local_pos * world_zoom, rot, Vector2(world_zoom, world_zoom))

func _world_to_screen(wp: Vector2) -> Vector2:
	var pivot := _zoom_pivot()
	wp.x += bend_at(wp.y)
	return pivot + (wp - pivot) * world_zoom + shake_offset

func _screen_to_world(sp: Vector2) -> Vector2:
	var pivot := _zoom_pivot()
	return pivot + (sp - shake_offset - pivot) / maxf(0.25, world_zoom)

func _world_bounds() -> Rect2:
	var vp := _vp()
	var tl := _screen_to_world(Vector2(-_ox() - 50.0, -50.0))
	var br := _screen_to_world(Vector2(vp.x - _ox() + 50.0, vp.y + 70.0))
	var left := minf(-300.0, tl.x - 40.0)
	var top := minf(-860.0, tl.y - 60.0)
	var right := maxf(W + 300.0, br.x + 40.0)
	var bot := maxf(vp.y + 460.0, br.y + 80.0)
	return Rect2(left, top, right - left, bot - top)

func _lane_center(lane_idx: int) -> float:
	var lane_w := ROAD_W / 4.0
	return ROAD_LEFT + (float(clampi(lane_idx, 0, 3)) + 0.5) * lane_w

func _nearest_lane(x_pos: float) -> int:
	var lane_w := ROAD_W / 4.0
	return clampi(int(floor((x_pos - ROAD_LEFT) / lane_w)), 0, 3)

func _pick_level(i: int) -> void:
	if i < 0 or i >= GameData.road_count() or not save.level_open(i):
		return
	level = i
	_show_title_look()
	_seed_roadside()
	save.data["level"] = i

# The road under the wheels: the chosen level, or in endless mode the next coast road up Africa.
func _road() -> Dictionary:
	if endless:
		return GameData.LEVELS[GameData.QUALIFIERS + leg % (GameData.LEVELS.size() - GameData.QUALIFIERS)]
	return GameData.road(level)

func _endless_rules() -> Dictionary:
	var rules := _road().duplicate()
	var start := minf(0.15 + 0.17 * float(leg), 1.2)
	rules.merge({"length": GameData.LEG, "heat": [start, minf(start + 0.25, 1.4)], "boss": minf(2.0 + 0.5 * float(leg), 6.0), "cars": mini(int(leg / 3.0), 3)}, true)
	return rules

# How much of this road is done. In a knockout the metres run on through the gates.
func leg_share(at: float) -> float:
	var from := stage_len - GameData.LEG if duel.knockout else 0.0
	return (at - from) / (stage_len - from)

func start_knockout() -> void:
	endless = true
	stage_len = GameData.LEG
	style_mode = _road()["look"]
	_seed_roadside()

func total_distance() -> float:
	return trip + distance

# Through the gate: a new road, a little harder, with everything on it still where it was.
func _next_leg() -> void:
	gate_y = _finish_y()
	leg += 1
	if duel.versus:
		stage_len += GameData.LEG
		_enter_road()
		return
	trip += stage_len
	level_rules = _endless_rules()
	level_heat = Vector2(level_rules["heat"][0], level_rules["heat"][1])
	distance = maxf(0.0, distance - stage_len)
	last_pickup_dist = 0.0
	next_emergency_dist = 1350.0
	next_service_dist = rng.randf_range(700.0, 1100.0)
	quarter = 0
	repair_spawned = leg % 2 == 1 # a repair crate on every second road only
	boss_intro_done = bool(boss.get("active", false)) # one boss at a time: an unbeaten one comes along
	energy = minf(100.0, energy + maxf(0.0, 24.0 - 4.0 * float(leg)))
	score += 500 * leg
	robots.plan_ahead()
	guests.plan_ahead()
	sprint.plan_ahead()
	folk.plan_ahead()
	signs.plan_ahead()
	surprise.plan_ahead()
	if not bool(boss.get("active", false)):
		villains.who = ""
	eras.plan_ahead()
	_enter_road()

# The music of the land we are in.
func tune() -> String:
	return str(_style().get("tune", "COAST")) if not duel.versus else "COAST"

# A road with "lands" passes through several of them.
func _change_land(progress: float) -> void:
	var lands: Array = level_rules.get("lands", [])
	if endless or lands.is_empty() or eras.here != "":
		return
	var look := str(lands[mini(int(progress * lands.size()), lands.size() - 1)])
	if look != style_mode and level_rules.has("drift"):
		passage.begin(look)
	elif look != style_mode:
		style_mode = look
		flash = 0.4 # soft: there are cars on the road
		_seed_roadside()

func _enter_road() -> void:
	style_mode = _road()["look"]
	flash = 1.0
	_seed_roadside()
	takedown_banner_text = str(_road()["place"])
	takedown_banner_sub = str(_road()["country"])
	takedown_banner_timer = 2.4
	sfx.play_win()

# `classic` is the plain 7.5 km road that two players race on.
func _start_run(run_seed := -1, classic := false, forever := false) -> void:
	_close_sound()
	gift.close()
	if audience != null:
		audience.race_ended("quit") # started over from the pause menu
	endless = forever and not classic
	leg = 0
	trip = 0.0
	gate_y = INF
	flash = 0.0
	var lv: Dictionary = _endless_rules() if endless else GameData.road(level)
	level_rules = {} if classic else lv
	level_heat = Vector2(0.0, 1.0) if classic else Vector2(lv["heat"][0], lv["heat"][1])
	stage_len = GameData.STAGE_COAST_DISTANCE if classic else float(lv["length"])
	boss_at = 1.0 - clampf(1500.0 / stage_len, 0.2, 0.42)
	if not classic:
		style_mode = lv["look"]
	if run_seed >= 0:
		rng.seed = run_seed
	duel.versus = false
	duel.knockout = false
	wave_time = 0.0
	_update_layout_metrics()
	_seed_roadside()
	state = State.PLAYING
	player_x = (ROAD_LEFT + ROAD_RIGHT) * 0.5
	player_vx = 0.0
	player_tilt = 0.0
	braking_visual = false
	speed = 125.0
	energy = 100.0
	boost = 50.0
	boosting = false
	rage = 0.0
	rage_time = 0.0
	hearts = MAX_HEARTS
	repair_spawned = false
	fail_reason = ""
	pothole_hits = 0
	flat_tire_timer = 0.0
	oil_slip_timer = 0.0
	damage_flash = 0.0
	dying_timer = 0.0
	dying_spin = 0.0
	dying_blast_stage = 0
	world_zoom = 1.0
	long_view_timer = 0.0
	distance = 0.0
	score = 0
	run_time = 0.0
	near_misses = 0
	takedowns = 0
	takedown_streak = 0
	takedown_streak_timer = 0.0
	hitstop_timer = 0.0
	takedown_banner_timer = 0.0
	crashes = 0
	combo = 0
	combo_timer = 0.0
	shake = 0.0
	invuln_timer = 0.0
	scrape_timer = 0.0
	result_time = 0.0
	finish_roll = 0.0
	roll_dist = 0.0
	slowmo_timer = 0.0
	stars = [false, false, false]
	medal = false
	last_pickup_dist = 0.0
	next_emergency_dist = 1350.0
	boss_intro_done = false
	boss_intro_timer = 0.0
	boss_spawned = false
	boss_defeated = false
	boss = {"active": false}
	traffic.clear()
	pickups.clear()
	hazards.clear()
	emergency_scenes.clear()
	sparks.clear()
	smoke_puffs.clear()
	skid_marks.clear()
	parts.clear()
	popups.clear()
	spawn_timer = 0.9
	rear_spawn_timer = 2.0
	hazard_timer = 2.8
	pickup_timer = 3.5
	quarter = 0
	service_count = 0
	next_service_dist = rng.randf_range(700.0, 1100.0)
	robots.start()
	guests.start()
	sprint.start()
	folk.start()
	herd.start()
	surprise.start()
	passage.start()
	place_from = 0.0
	villains.start()
	eras.start()
	signs.start()
	drag_throttle = 0.55
	_release_pointer()
	sfx.set_suspended(false)
	sfx.set_tune(tune())
	sfx.set_music(SoundFX.MusicMode.SCENIC)
	save.data["selected_car"] = car_id
	save.save_data()
	if audience != null:
		audience.race_started(classic)

func _toggle_sound() -> void:
	sfx.enabled = not sfx.enabled
	save.data["sound_enabled"] = sfx.enabled
	save.save_data()

func _try_activate_boost() -> void:
	if state == State.PLAYING and not boosting and boost >= 25.0 and not sprint.holding():
		boosting = true
		if audience != null:
			audience.nitros += 1
		shake = maxf(shake, 4.0)
		sfx.play_boost(_is_ev())
		Input.vibrate_handheld(30)

func _take_damage(amount: float, tag := "") -> void:
	if state != State.PLAYING:
		return
	if rage_time > 0.0 or invuln_timer > 0.0 or (amount < 0.45 and scrape_timer > 0.0):
		return
	if amount >= 0.45:
		rage = 0.0
	hearts = maxf(0.0, hearts - amount)
	if amount >= 0.45:
		crashes += 1
		combo = 0
		invuln_timer = 0.95
		damage_flash = 0.34
		shake = maxf(shake, 11.0)
		_emit_sparks(player_x, player_y, 14, Color("#ef4444"))
		sfx.play_damage()
		Input.vibrate_handheld(90)
	else:
		scrape_timer = 0.32
		damage_flash = maxf(damage_flash, 0.16)
		shake = maxf(shake, 5.0)
		sfx.play_scrape()
		Input.vibrate_handheld(32)
	if tag != "":
		_add_popup(player_x, player_y - 52.0, tag, Color("#f87171"), false)
	if hearts <= 0.01:
		hearts = 0.0
		_begin_dying(true, "WRECKED")

# Close calls, drafting and takedowns fill it, a real hit empties it. Full means a few seconds in which nothing stops you.
# Solo only: two players keep the same rules as before.
const RAGE_TIME := 6.0

func fill_rage(amount: float) -> void:
	if duel.versus or rage_time > 0.0 or state != State.PLAYING:
		return
	rage = minf(100.0, rage + amount)
	if rage < 100.0:
		return
	rage_time = RAGE_TIME
	takedown_banner_text = "RAGE!"
	takedown_banner_sub = str(GameData.RAGE_LINES[fx_rng.randi_range(0, GameData.RAGE_LINES.size() - 1)])
	takedown_banner_timer = 1.6
	shake = maxf(shake, 9.0)
	sfx.play_boost(_is_ev())
	sfx.play_takedown()
	Input.vibrate_handheld(120)

func ramming() -> bool:
	return boosting or rage_time > 0.0

func _step_rage(delta: float) -> void:
	if rage_time > 0.0:
		rage_time = maxf(0.0, rage_time - delta)
		rage = 100.0 * rage_time / RAGE_TIME
		flat_tire_timer = 0.0
	elif slipstream_active:
		fill_rage(9.0 * delta)

func _begin_dying(is_wreck: bool, reason: String) -> void:
	if state == State.DYING:
		return
	state = State.DYING
	if bool(boss.get("active", false)):
		villains.won(str(boss.get("who", "car")))
	sfx.set_music(SoundFX.MusicMode.NONE)
	fail_reason = reason
	dying_is_wreck = is_wreck
	dying_timer = 2.15 if is_wreck else 1.55
	dying_blast_stage = 0
	boosting = false
	_release_pointer()
	if is_wreck:
		hitstop_timer = 0.13
		shake = 16.0
		dying_spin = player_tilt
		dying_spin_vel = 9.5 if fx_rng.randf() < 0.5 else -9.5
		player_vx = (-165.0 if player_x > ROAD_LEFT + ROAD_W * 0.5 else 165.0)
		_emit_sparks(player_x, player_y, 30, Color("#fde047"))
		_emit_sparks(player_x, player_y, 18, Color("#ef4444"))
		_emit_smoke(player_x, player_y, 6, 14.0)
		sfx.play_wreck_blast()
		Input.vibrate_handheld(160)
	else:
		dying_spin = 0.0
		dying_spin_vel = 0.0
		player_vx = -95.0

# The nitro button sits in the bottom corner away from the steering thumb.
func _place_nitro(thumb_x: float) -> void:
	if thumb_x > W * 0.6:
		save.data["nitro_left"] = true
	elif thumb_x < W * 0.4:
		save.data["nitro_left"] = false

func _nitro_center() -> Vector2:
	return Vector2(88.0 if bool(save.data["nitro_left"]) else W - 72.0, _vp().y - 128.0)

func _nitro_rect() -> Rect2:
	return Rect2(_nitro_center() - Vector2(64.0, 64.0), Vector2(128.0, 128.0))

func _release_pointer() -> void:
	pointer_down = false
	pointer_id = -1

func _grab_pointer(index: int, pos: Vector2) -> void:
	pointer_down = true
	pointer_id = index
	pointer_start = pos
	pointer_last = pos
	drag_throttle = 0.45

# The thumb may rest on the screen while the race is briefly frozen.
func _accepts_thumb() -> bool:
	return state == State.PLAYING or state == State.BOSS_INTRO or state == State.COUNTDOWN

func _pause() -> void:
	if state == State.COUNTDOWN:
		state = State.PAUSED # keep prev_play_state from the first pause
	elif state == State.PLAYING or state == State.BOSS_INTRO:
		prev_play_state = state
		state = State.PAUSED
	else:
		return
	guard.mark(false)
	_release_pointer()
	duel.shed_traffic()
	sfx.set_suspended(true)
	queue_redraw()

func _resume() -> void:
	_close_sound()
	if state == State.PAUSED:
		state = State.COUNTDOWN
		countdown_timer = COUNTDOWN_DURATION
		_release_pointer()
		sfx.set_suspended(false)
		sfx.play_tick()

# AGAIN on the result card. Two players both have to press it.
func _again() -> void:
	if duel.versus:
		duel.again()
	else:
		_start_run(-1, false, endless)

func _go_home() -> void:
	if audience != null:
		audience.race_ended("quit")
	duel.leave()
	_close_sound()
	gift.close()
	state = State.TITLE
	sprint.phase = ""
	folk.folk.clear()
	signs.signs.clear()
	signs.plane = {}
	herd.herd.clear()
	surprise.clear()
	eras.clear()
	endless = false
	_show_title_look()
	_seed_roadside()
	if updates != null:
		updates.look()
	world_zoom = 1.0
	long_view_timer = 0.0
	_release_pointer()
	sfx.set_suspended(false)
	sfx.set_music(SoundFX.MusicMode.NONE)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_EXIT_TREE, NOTIFICATION_WM_CLOSE_REQUEST:
			if guard != null:
				guard.mark(false)
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			if sfx != null:
				_close_sound()
				_pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if sound_panel:
				_close_sound()
			elif gift != null and gift.open:
				gift.close()
			elif account != null and account.open:
				account.close()
			elif _accepts_thumb():
				_pause()
			elif state == State.TITLE:
				get_tree().quit()
			elif state == State.MAP:
				state = State.TITLE
			elif state == State.SCENE:
				_after_scene()
			elif state != State.DYING:
				_go_home()

func _input(event: InputEvent) -> void:
	if intro > 0.0 and event is InputEventScreenTouch and event.pressed:
		intro = minf(intro, INTRO_LIFT) # tap to skip
		return
	if sound_panel:
		_sound_input(event)
		return
	if gift.open:
		gift.input(event)
		return
	if account != null and account.open:
		account.input(event)
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if state == State.PLAYING and robots.armed() and robots.button().has_point(touch.position - Vector2(_ox(), 0.0)):
				robots.fire()
				last_tap_ms = -9999
				if pointer_id == -1:
					_grab_pointer(touch.index, touch.position)
				return
			if state == State.PLAYING and _nitro_rect().has_point(touch.position - Vector2(_ox(), 0.0)):
				_try_activate_boost()
				last_tap_ms = -9999
				if pointer_id == -1:
					_grab_pointer(touch.index, touch.position) # the same thumb can go on steering
				return
			if _handle_ui_tap(touch.position):
				return
			if state == State.PLAYING:
				var now_ms := Time.get_ticks_msec()
				if (now_ms - last_tap_ms) <= 285 or (pointer_down and touch.index != pointer_id):
					_try_activate_boost()
				last_tap_ms = now_ms
			if _accepts_thumb() and pointer_id == -1:
				_grab_pointer(touch.index, touch.position)
				_place_nitro(touch.position.x - _ox())
		elif touch.index == pointer_id:
			_release_pointer()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _accepts_thumb() and pointer_id == -1:
			_grab_pointer(drag.index, drag.position) # swapped thumbs mid-race
		elif drag.index == pointer_id and state != State.PLAYING:
			pointer_last = drag.position
		elif drag.index == pointer_id:
			var dx := drag.position.x - pointer_last.x
			pointer_last = drag.position
			var steer_mult := float(_current_car()["handling"]) * (0.74 if flat_tire_timer > 0.0 else 1.0)
			player_vx += dx * 25.0 * steer_mult
			var dy_from_start := pointer_start.y - drag.position.y
			drag_throttle = clampf(dy_from_start / 90.0, -1.0, 1.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
			if state == State.PAUSED:
				_resume()
			else:
				_pause()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			if state == State.TITLE:
				_start_run()
			elif (state == State.WIN or state == State.EMPTY) and result_time >= RESULT_LOCK:
				_again()
			elif state == State.SCENE:
				if scenes.tap():
					_after_scene()
			elif state == State.PLAYING:
				_try_activate_boost()
		elif event.keycode == KEY_X or event.keycode == KEY_F:
			robots.fire()
		elif event.keycode == KEY_SHIFT:
			if state == State.PLAYING:
				_try_activate_boost()

# On to the next road, with a piece of the story first if there is one.
func _go_on() -> void:
	if scenes.due(level):
		state = State.SCENE
		scenes.start(level)
	else:
		_after_scene()

# The coast road goes on to the next stop. A side trip ends at the map.
func _next_stop() -> int:
	return -1 if GameData.is_trip(level) else GameData.beside(level, 1)

# The road the arrows in the menu lead to, or -1. From a side trip you come back to the coast.
func _beside(way: int) -> int:
	var to := GameData.beside(level, way)
	if GameData.is_trip(level):
		var stop := int(GameData.road(level)["from"])
		to = GameData.beside(stop, 1) if way > 0 else stop
	elif to < 0: # the last stop of a season leads to the first of the next one, and back
		var row := GameData.roads_of(GameData.season(level) + way, false)
		if not row.is_empty():
			to = row[0 if way > 0 else -1]
	return to if to >= 0 and save.level_open(to) else -1

# The side trip that this stop opens and that nobody has driven yet, or -1.
func _new_trip() -> int:
	for i in GameData.road_count():
		if GameData.is_trip(i) and int(GameData.road(i)["from"]) == level and save.level_stars(i) == 0:
			return i
	return -1

func _after_scene() -> void:
	if _next_stop() > level:
		_pick_level(_next_stop())
		_start_run()
	else:
		_go_home()
		_open_map(GameData.season(level) + (1 if level == GameData.roads_of(GameData.season(level), false)[-1] else 0))

func _handle_ui_tap(screen_pos: Vector2) -> bool:
	if (state == State.WIN or state == State.EMPTY) and result_time < RESULT_LOCK:
		return false
	var pos := screen_pos - Vector2(_ox(), 0.0)
	for id in tap_buttons.keys():
		var rect: Rect2 = tap_buttons[id]
		if rect.has_point(pos):
			tap_buttons.clear() # one tap, one action: the next frame lays out fresh buttons
			if audience != null:
				audience.tapped(str(id))
			match id:
				"pick_ev":
					car_id = "volt_hatch"
				"pick_gas":
					car_id = "pony_gt"
				"start":
					_start_run()
				"map":
					_open_map()
				"season_prev":
					map_season = maxi(1, map_season - 1)
				"season_next":
					map_season = mini(GameData.SEASONS.size(), map_season + 1)
				"endless":
					_start_run(-1, false, true)
				"title":
					state = State.TITLE
				"lvl_prev":
					_pick_level(_beside(-1))
				"lvl_next":
					_pick_level(_beside(1))
				"next":
					_go_on()
				"scene_next":
					if scenes.tap():
						_after_scene()
				"scene_skip":
					_after_scene()
				"pause":
					_pause()
				"resume":
					_resume()
				"retry":
					_again()
				"vs_open":
					duel.open_lobby()
				"menu":
					_go_home()
				"sound_open":
					_open_sound()
				"sound_done":
					_close_sound()
				"sound_toggle":
					_toggle_sound()
				"update":
					updates.fetch()
				"leave": # up to the page about the game
					JavaScriptBridge.eval("window.location.assign(new URL('..', document.baseURI).href)")
				_:
					if gift.tap(str(id)) or (account != null and account.tap(str(id))):
						pass
					elif str(id).begins_with("lvl_"):
						_pick_level(str(id).substr(4).to_int())
						_start_run()
					else:
						duel.tap(str(id))
			return true
	return false

func _process(delta: float) -> void:
	_tick_done = false
	intro = maxf(0.0, intro - minf(delta, MAX_STEP))
	_tick(delta)
	if account != null:
		account.step(delta)
	_check_health(delta)
	queue_redraw()

func _tick(delta: float) -> void:
	duel.poll(delta)
	var left := clampf(delta, 0.0, MAX_FRAME)
	if slowmo_timer > 0.0 and state != State.PAUSED:
		slowmo_timer = maxf(0.0, slowmo_timer - left)
		left *= SLOWMO_RATE
	while left > 0.00001:
		var dt := minf(left, MAX_STEP)
		_step(dt)
		left -= dt
	_tick_done = true

# ─── STAYING ALIVE ────────────────────────────────────────────────────────────

const NUMBERS := {"player_x": 270.0, "player_y": 720.0, "player_vx": 0.0, "player_tilt": 0.0, "speed": 125.0, "energy": 60.0, "boost": 50.0, "rage": 0.0, "rage_time": 0.0,
	"hearts": 3.0, "distance": 0.0, "world_zoom": 1.0, "shake": 0.0, "hitstop_timer": 0.0, "slowmo_timer": 0.0, "finish_roll": 0.0, "roll_dist": 0.0,
	"dying_timer": 0.0, "dying_spin": 0.0, "dying_spin_vel": 0.0, "boss_intro_timer": 0.0, "countdown_timer": 0.0, "invuln_timer": 0.0, "scrape_timer": 0.0,
	"flat_tire_timer": 0.0, "oil_slip_timer": 0.0, "scroll_offset": 0.0, "coast_phase": 0.0, "wave_time": 0.0, "run_time": 0.0, "result_time": 0.0,
	"spawn_timer": 1.0, "rear_spawn_timer": 1.0, "hazard_timer": 3.0, "pickup_timer": 3.0, "next_service_dist": 900.0, "drag_throttle": 0.3,
	"trip": 0.0, "flash": 0.0, "stage_len": 7500.0, "boss_at": 0.8, "long_view_timer": 0.0, "damage_flash": 0.0, "next_emergency_dist": 1400.0, "last_pickup_dist": 0.0}

var _tick_done := true
var _errors_seen := 0
var _strikes := 0
var _calm := 0.0 # seconds since the last problem
var _state_seen := -1
var _state_age := 0.0
var repairs := 0

# Runs after every frame. Costs almost nothing while all is well.
func _check_health(delta: float) -> void:
	_calm += minf(delta, MAX_FRAME)
	if _calm > 5.0:
		_strikes = 0
	if state != _state_seen:
		_state_seen = state
		_state_age = 0.0
	_state_age += minf(delta, MAX_FRAME)
	guard.mark(state == State.PLAYING or state == State.DYING or state == State.BOSS_INTRO or state == State.COUNTDOWN)

	var why := ""
	var errors := guard.errors()
	if errors > _errors_seen or not _tick_done:
		_errors_seen = errors
		why = "an error"
	elif not is_finite(player_x + player_y + player_vx + player_tilt + speed + energy + boost + rage + rage_time + hearts + distance + world_zoom + hitstop_timer + slowmo_timer + run_time + stage_len):
		why = "a broken number"
	elif _state_age > 15.0 and (state == State.DYING or state == State.BOSS_INTRO or state == State.COUNTDOWN or (state == State.WIN and finish_roll > 0.0)):
		why = "a stuck screen"
	if why == "":
		return
	_calm = 0.0
	_strikes += 1
	repairs += 1
	if _strikes == 1:
		guard.write("repaired after %s, state %d, %d m" % [why, state, int(distance) if is_finite(distance) else -1])
	guard.flush()
	_repair()
	_errors_seen = guard.errors()

# First mend, then sweep the road clean, then go back to the title. Saves are never touched by this.
func _repair() -> void:
	for id: String in NUMBERS:
		var v: float = get(id)
		if not is_finite(v) or absf(v) > 1e7:
			set(id, NUMBERS[id])
	if not GameData.CARS.has(car_id):
		car_id = "volt_hatch"
	level = clampi(level, 0, GameData.road_count() - 1)
	if not GameData.STYLES.has(style_mode):
		style_mode = _road()["look"]
	if stage_len < 500.0:
		stage_len = GameData.STAGE_COAST_DISTANCE
	save.mend()
	villains.mend()
	tap_buttons.clear()
	_release_pointer()
	if _state_age > 15.0:
		hitstop_timer = 0.0
		countdown_timer = minf(countdown_timer, 0.5)
		boss_intro_timer = minf(boss_intro_timer, 0.1)
		dying_timer = minf(dying_timer, 0.1)
		finish_roll = minf(finish_roll, 0.1)

	var road: Array = [traffic, hazards, pickups, emergency_scenes, sparks, smoke_puffs, skid_marks, popups, parts]
	for group: Array in road:
		for i in range(group.size() - 1, -1, -1):
			if _strikes >= 3 or not _whole(group[i]):
				group.remove_at(i)
	robots.mend(_strikes >= 3)
	passage.mend()
	for tc in traffic:
		if not tc.has_all(CAR_KEYS):
			traffic.clear()
			break
	if bool(boss.get("active", false)) and (_strikes >= 3 or not _whole(boss) or not boss.has_all(BOSS_KEYS)):
		boss = {"active": false}
	if _strikes >= 3:
		_seed_roadside()
		if duel.versus or duel.link != null:
			duel.leave()
	if _strikes >= 8 and state != State.TITLE:
		guard.write("gave up on this race and went home")
		_strikes = 3
		_go_home()

const CAR_KEYS: Array[String] = ["x", "y", "target_x", "vx", "spin", "spin_vel", "w", "h", "hp", "max_hp", "spd", "shape", "color", "roof", "team", "wrecked", "shunted_timer", "hit_cd", "fsd", "telegraph", "can_shift", "shifted", "shift_dir", "near_missed", "roasted", "brake_flash"]
const BOSS_KEYS: Array[String] = ["x", "y", "vx", "w", "h", "hp", "max_hp", "is_ev", "fsd", "attack_cd", "telegraph", "lunge_dir", "lunge_timer", "stun_timer", "hit_cd", "spin"]

# A thing on the road needs a place, and no broken numbers.
func _whole(thing: Variant) -> bool:
	if typeof(thing) != TYPE_DICTIONARY or not thing.has("y"):
		return false
	for k in thing:
		if typeof(thing[k]) == TYPE_FLOAT and not is_finite(thing[k]):
			return false
	return true

func _step(delta: float) -> void:
	_update_layout_metrics()
	wave_time += delta
	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 25.0)
	if damage_flash > 0.0:
		damage_flash = maxf(0.0, damage_flash - delta)

	if state == State.SCENE:
		scenes.step(delta)
		sfx.set_engine(false, 0.0, _is_ev(), false, false)
		return
	if state == State.TITLE or state == State.LOBBY or state == State.MAP:
		world_zoom = lerpf(world_zoom, 1.0, minf(1.0, 4.0 * delta))
		sfx.set_engine(false, 0.0, _is_ev(), false, false)
		sfx.set_music(SoundFX.MusicMode.SCENIC if sound_panel else SoundFX.MusicMode.NONE)
		scroll_offset = fmod(scroll_offset + MENU_PACE * delta, 96.0)
		coast_phase += MENU_PACE * delta
		_scroll_roadside(MENU_PACE * delta)
		return

	# Prominent Center-Screen Boss Announcement PAUSES gameplay & plays Boss Fanfare!
	if state == State.BOSS_INTRO:
		sfx.set_engine(false, 0.0, _is_ev(), false, false)
		boss_intro_timer -= delta
		if boss_intro_timer <= 0.0:
			state = State.PLAYING
			_spawn_stage_boss()
			sfx.set_music(SoundFX.MusicMode.BOSS_FIGHT)
		return

	if state == State.COUNTDOWN:
		var before := ceili(countdown_timer / 0.5)
		countdown_timer -= delta
		if countdown_timer <= 0.0:
			state = prev_play_state
		elif ceili(countdown_timer / 0.5) < before:
			sfx.play_tick()
		return

	if state == State.WIN and finish_roll > 0.0:
		_roll_over_line(delta)
		return

	if state == State.WIN or state == State.EMPTY:
		var t0 := result_time
		result_time += delta
		for i in 3:
			var at := _star_time(i)
			if stars[i] and t0 < at and result_time >= at:
				sfx.play_star()

	if hitstop_timer > 0.0:
		hitstop_timer -= delta
		return

	if state == State.DYING:
		_process_dying(delta)
		return

	if state != State.PLAYING:
		sfx.set_engine(false, 0.0, _is_ev(), false, false)
		return

	run_time += delta
	invuln_timer = maxf(0.0, invuln_timer - delta)
	scrape_timer = maxf(0.0, scrape_timer - delta)
	oil_slip_timer = maxf(0.0, oil_slip_timer - delta)
	takedown_banner_timer = maxf(0.0, takedown_banner_timer - delta)

	if flat_tire_timer > 0.0:
		flat_tire_timer = maxf(0.0, flat_tire_timer - delta)
		if randf() < 0.45:
			_emit_smoke(player_x + 14.0, player_y + 22.0, 1, 5.5)
		if randf() < 0.32:
			_emit_sparks(player_x + 15.0, player_y + 24.0, 1, Color("#fbbf24"))
		if flat_tire_timer <= 0.0:
			sfx.play_tire_inflated()

	if long_view_timer > 0.0:
		long_view_timer = maxf(0.0, long_view_timer - delta)
	var target_zoom := 0.64 if long_view_timer > 0.0 else 1.0
	world_zoom = lerpf(world_zoom, target_zoom, minf(1.0, 3.2 * delta))

	if takedown_streak_timer > 0.0:
		takedown_streak_timer -= delta
		if takedown_streak_timer <= 0.0:
			takedown_streak = 0
	_step_rage(delta)
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 0

	var car := _current_car()
	var is_ev := _is_ev()
	var max_spd: float = duel.top_speed() if duel.versus else float(car["max_speed"])
	var accel := float(car["accel"])
	var brake := float(car["brake"])
	var handling := float(car["handling"])

	var key_steer := Input.get_axis("ui_left", "ui_right")
	if key_steer == 0.0:
		if Input.is_key_pressed(KEY_A):
			key_steer -= 1.0
		if Input.is_key_pressed(KEY_D):
			key_steer += 1.0
	if key_steer != 0.0:
		player_vx += key_steer * KEY_STEER * handling * delta

	var throttle := 0.3
	if Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W):
		throttle = 1.0
	elif Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S):
		throttle = -1.0
	elif pointer_down:
		throttle = drag_throttle
	braking_visual = throttle < -0.12

	var speed_cap := max_spd
	if energy < 10.0:
		speed_cap = minf(speed_cap, max_spd * 0.56)
	if flat_tire_timer > 0.0:
		speed_cap = minf(speed_cap, 124.0)
	if off_road():
		speed_cap = minf(speed_cap, max_spd * VERGE_PACE)

	if boosting:
		boost -= 32.0 * delta
		speed_cap = (max_spd + 90.0) if flat_tire_timer <= 0.0 else 175.0
		throttle = 1.0
		braking_visual = false
		if off_road():
			speed_cap *= 0.75
		if boost <= 0.0:
			boost = 0.0
			boosting = false

	if rage_time > 0.0 and not boosting:
		speed_cap += 45.0

	if throttle > 0.0:
		speed += accel * throttle * (1.8 if boosting else 1.0) * delta
	elif throttle < 0.0:
		speed -= brake * absf(throttle) * delta
	else:
		speed -= 36.0 * delta
	if speed > speed_cap:
		speed = lerpf(speed, speed_cap, minf(1.0, 6.0 * delta))
	speed = maxf(74.0, speed)
	sfx.set_engine(true, speed / max_spd, is_ev, boosting, flat_tire_timer > 0.0)

	if (throttle < -0.35 or oil_slip_timer > 0.0 or boosting) and randf() < 0.7:
		var sk_col := Color(0.08, 0.1, 0.14, 0.34)
		if boosting:
			sk_col = Color(0.18, 0.88, 1.0, 0.32) if is_ev else Color(1.0, 0.45, 0.08, 0.32)
		skid_marks.append({"x": player_x - 11.0, "y": player_y + 26.0, "life": 0.42, "col": sk_col})
		skid_marks.append({"x": player_x + 11.0, "y": player_y + 26.0, "life": 0.42, "col": sk_col})

	if oil_slip_timer > 0.0:
		player_vx += sin(run_time * 20.0) * 880.0 * delta
	if flat_tire_timer > 0.0:
		player_vx += (sin(run_time * 22.0) * 460.0 + 165.0) * delta
	var damp := 7.2 if (flat_tire_timer <= 0.0 and oil_slip_timer <= 0.0) else 2.8
	player_vx = lerpf(player_vx, 0.0, minf(1.0, damp * delta))
	player_vx = clampf(player_vx, -460.0, 460.0)
	player_x += player_vx * delta
	player_tilt = lerpf(player_tilt, clampf(player_vx / 480.0, -0.25, 0.25), minf(1.0, 12.0 * delta))

	var min_x := left_limit()
	var max_x := ROAD_RIGHT - PLAYER_W * 0.5 - 4.0
	_drive_verge(delta)
	if player_x < min_x:
		player_x = min_x
		if player_vx < -95.0 and not off_road():
			_emit_sparks(player_x - PLAYER_W * 0.5, player_y, 5, Color("#fbbf24"))
			speed = maxf(80.0, speed - 18.0)
			_take_damage(0.2)
		player_vx = absf(player_vx) * 0.28
	elif player_x > max_x:
		player_x = max_x
		if player_vx > 95.0:
			_emit_sparks(player_x + PLAYER_W * 0.5, player_y, 5, Color("#fbbf24"))
			speed = maxf(80.0, speed - 18.0)
			_take_damage(0.2)
		player_vx = -absf(player_vx) * 0.28

	var px_per_sec := speed * PX_SPEED
	var step_dist := speed * M_SPEED * delta
	distance += step_dist
	score += int(round(step_dist * 3.8 * (2.0 if rage_time > 0.0 else 1.0)))
	scroll_offset = fmod(scroll_offset + px_per_sec * delta, 96.0)
	coast_phase += px_per_sec * delta
	_scroll_roadside(px_per_sec * delta)

	slipstream_active = false
	for tc in traffic:
		var dx := absf(float(tc["x"]) - player_x)
		var dy := player_y - float(tc["y"])
		if dx < 30.0 and dy > 54.0 and dy < 170.0:
			slipstream_active = true
			break
	if duel.versus and duel.drafting():
		slipstream_active = true

	regen_active = is_ev and braking_visual and speed > 95.0
	var drain := float(car["energy_drain"]) * (0.45 + 0.72 * (speed / max_spd))
	if slipstream_active:
		boost = minf(100.0, boost + 9.0 * delta)
		if not is_ev:
			drain *= float(car["draft_efficiency"])
			speed = minf(max_spd + 18.0, speed + 30.0 * delta)
	energy -= drain * PACE * delta
	if regen_active:
		energy += float(car["regen_rate"]) * 1.25 * delta
		boost = minf(100.0, boost + 6.0 * delta)
	energy = clampf(energy, 0.0, 100.0)

	_update_spawners(delta)
	_update_entities(delta, px_per_sec)
	robots.step(delta, px_per_sec * delta)
	guests.step(delta, px_per_sec * delta)
	sprint.step(delta, px_per_sec * delta)
	folk.step(delta, px_per_sec * delta)
	signs.step(delta, px_per_sec * delta)
	herd.step(delta, px_per_sec * delta)
	surprise.step(delta, px_per_sec * delta)
	passage.step(px_per_sec * delta)
	villains.step(delta, px_per_sec * delta)
	eras.step(delta, px_per_sec * delta)
	if duel.versus:
		duel.step(delta)
	_update_boss(delta)
	_separate(delta)
	herd.keep_out()
	_update_fx(delta, px_per_sec)

	if state == State.PLAYING:
		if distance >= stage_len:
			if endless:
				_next_leg()
			else:
				_finish_run(true, "FINISH!")
		elif energy <= 0.0:
			_begin_dying(false, "0% BATT" if is_ev else "NO FUEL")


# ─── OFF THE ROAD ─────────────────────────────────────────────────────────────
# Where the land beside the road is flat you can escape onto it. Slow, bumpy, and trees are hard.

const VERGE := 30.0 # how far past the edge your car's middle can go
const VERGE_PACE := 0.62
const FLAT_LANDS: Array[String] = ["beach", "coconut", "white", "meadow", "hills", "forest", "lava", "desert", "savanna", "lake"]
const SOFT_PROPS: Array[String] = ["bush", "umbrella"]
const ANIMALS: Array[String] = ["cow", "camel", "zebra", "giraffe", "oryx", "sheep", "meerkat"] # they step aside

func _verge_open() -> bool:
	return not duel.versus and scenery.land(_style()) in FLAT_LANDS

func left_limit() -> float:
	return ROAD_LEFT - VERGE if _verge_open() else ROAD_LEFT + PLAYER_W * 0.5 + 4.0

func off_road() -> bool:
	return player_x < ROAD_LEFT + 6.0

func _drive_verge(delta: float) -> void:
	verge_cd = maxf(0.0, verge_cd - delta)
	if not off_road():
		_was_off = false
		return
	var blocked := not _verge_open() # the land changed under you
	for es: Dictionary in emergency_scenes: # an ambulance at work
		blocked = blocked or (float(es["y"]) > player_y - 330.0 and float(es["y"]) < player_y + 110.0)
	if blocked:
		player_vx = maxf(player_vx, 60.0)
		player_x = minf(player_x + 620.0 * delta, ROAD_LEFT + PLAYER_W * 0.5 + 4.0)
		return
	if not _was_off:
		_was_off = true
		sfx.play_shunt()
		Input.vibrate_handheld(35)
		_add_popup(player_x + 60.0, player_y - 60.0, "OFF ROAD", CREAM, false)
	shake = maxf(shake, 2.0)
	for side: float in [-11.0, 11.0]:
		skid_marks.append({"x": player_x + side, "y": player_y + 26.0, "life": 0.5, "col": Color(_style()["sand_wet"], 0.7)})
	for item: Dictionary in roadside_items:
		if bool(item.get("right", false)):
			continue
		var ix := ROAD_LEFT - 7.0 if str(item["kind"]) == "streetlight" else ROAD_LEFT - 14.0 - float(item["offset"])
		if str(item["kind"]) in ANIMALS:
			if absf(float(item["y"]) - player_y) < 260.0:
				item["offset"] = move_toward(float(item["offset"]), maxf(float(item["offset"]), 78.0), 190.0 * delta)
			continue
		if absf(float(item["y"]) - player_y) > 36.0 or absf(ix - player_x) > PLAYER_W * 0.4 + 7.0 * float(item["scale"]):
			continue
		if verge_cd > 0.0 or invuln_timer > 0.0:
			continue
		verge_cd = 0.6
		if str(item["kind"]) in SOFT_PROPS:
			speed = maxf(80.0, speed - 12.0)
			_shed_parts(ix, float(item["y"]), _style()["palm_leaf"], 2)
			return
		_emit_sparks(ix, float(item["y"]), 10, SUN)
		sfx.play_crash()
		shake = maxf(shake, 8.0)
		speed = maxf(80.0, speed * 0.6)
		player_vx = 300.0
		_take_damage(0.4)
		return

func _process_dying(delta: float) -> void:
	dying_timer -= delta
	var slow := 0.62 if dying_is_wreck else 0.85
	var dt := delta * slow
	speed = maxf(0.0, speed - (115.0 if dying_is_wreck else 90.0) * delta)
	sfx.set_engine(speed > 15.0, (speed / 320.0) * 0.5, _is_ev(), false, true)

	var px_per_sec := speed * PX_SPEED
	scroll_offset = fmod(scroll_offset + px_per_sec * dt, 96.0)
	coast_phase += px_per_sec * dt
	_scroll_roadside(px_per_sec * dt)

	if dying_is_wreck:
		dying_spin += dying_spin_vel * dt
		dying_spin_vel = lerpf(dying_spin_vel, 0.0, minf(1.0, 2.2 * delta))
		player_x = clampf(player_x + player_vx * dt, ROAD_LEFT - 10.0, ROAD_RIGHT + 10.0)
		player_vx = lerpf(player_vx, 0.0, minf(1.0, 2.0 * delta))
		if speed > 25.0 and randf() < 0.8:
			skid_marks.append({"x": player_x - 10.0, "y": player_y + 10.0, "life": 0.9, "col": Color(0.05, 0.06, 0.08, 0.5)})
			skid_marks.append({"x": player_x + 10.0, "y": player_y - 10.0, "life": 0.9, "col": Color(0.05, 0.06, 0.08, 0.5)})
		if randf() < 0.55:
			_emit_smoke(player_x + fx_rng.randf_range(-10.0, 10.0), player_y + fx_rng.randf_range(-12.0, 12.0), 1, fx_rng.randf_range(9.0, 16.0))
		if dying_blast_stage == 0 and dying_timer < 1.4:
			dying_blast_stage = 1
			shake = 10.0
			_emit_sparks(player_x, player_y, 20, Color("#f97316"))
			_emit_smoke(player_x, player_y, 5, 16.0)
			sfx.play_crash()
			Input.vibrate_handheld(80)
		elif dying_blast_stage == 1 and dying_timer < 0.72:
			dying_blast_stage = 2
			_emit_sparks(player_x, player_y, 12, Color("#fde047"))
			_emit_smoke(player_x, player_y, 4, 18.0)
	else:
		player_x = lerpf(player_x, ROAD_LEFT + 22.0, minf(1.0, 1.8 * delta))
		player_tilt = lerpf(player_tilt, -0.06, minf(1.0, 3.0 * delta))

	for tc in traffic:
		_pass_by(tc, delta)
	_separate(delta)
	herd.keep_out()
	for group in [pickups, hazards, emergency_scenes]:
		for item in group:
			item["y"] = float(item["y"]) + px_per_sec * dt
	robots.coast(dt, px_per_sec * dt)
	guests.coast(dt, px_per_sec * dt)
	sprint.coast(dt, px_per_sec * dt)
	folk.coast(dt, px_per_sec * dt)
	signs.coast(dt, px_per_sec * dt)
	herd.coast(dt, px_per_sec * dt)
	surprise.coast(dt, px_per_sec * dt)
	passage.step(px_per_sec * dt)
	_update_fx(delta, px_per_sec)

	if duel.versus:
		duel.step(delta)
	if dying_timer <= 0.0:
		if duel.knockout:
			duel.out()
		elif duel.versus:
			duel.respawn()
		else:
			_finish_run(false, fail_reason)

func _finish_run(cleared: bool, reason := "") -> void:
	state = State.WIN if cleared else State.EMPTY
	fail_reason = reason
	result_time = 0.0
	tap_buttons.clear()
	finish_roll = FINISH_ROLL if cleared else 0.0
	roll_dist = 0.0
	slowmo_timer = 0.0
	stars = [cleared, cleared and boss_defeated, cleared and hearts >= STAR_HEARTS]
	if audience != null:
		audience.race_ended("won" if cleared else "lost", reason)
	sfx.set_engine(false, 0.0, _is_ev(), false, false)
	sfx.set_music(SoundFX.MusicMode.NONE)
	if duel.versus: # kept apart from solo scores
		last_run_summary = {}
		duel.finished()
		return
	var team := str(_current_car()["team"])
	if cleared:
		score += int(energy * 25.0) + near_misses * 75 + int(hearts * 150.0)
		sfx.play_win()
		medal = not endless and GameData.goal_met(level_rules.get("goal", {}), score, run_time, hearts)
	last_run_summary = save.record_run({
		"cleared": cleared,
		"car_id": car_id,
		"team": team,
		"score": score,
		"time_ms": int(run_time * 1000.0),
		"distance_m": int(total_distance()),
		"near_misses": near_misses,
		"takedowns": takedowns,
		"energy_pct": energy,
		"stars": stars.count(true),
		"medal": medal,
		"endless": endless,
		"level": level if not level_rules.is_empty() and not endless else -1,
	})

# The race is already won and saved. The car just rolls on under the banner for a moment.
func _roll_over_line(delta: float) -> void:
	finish_roll -= delta
	speed = lerpf(speed, 90.0, minf(1.0, 1.6 * delta))
	player_vx = 0.0
	player_tilt = lerpf(player_tilt, 0.0, minf(1.0, 8.0 * delta))
	var px := speed * PX_SPEED
	roll_dist += speed * M_SPEED * delta
	scroll_offset = fmod(scroll_offset + px * delta, 96.0)
	coast_phase += px * delta
	_scroll_roadside(px * delta)
	for tc in traffic:
		_pass_by(tc, delta)
	_separate(delta)
	herd.keep_out()
	for group in [pickups, hazards, emergency_scenes]:
		for item in group:
			item["y"] = float(item["y"]) + px * delta
	robots.coast(delta, px * delta)
	guests.coast(delta, px * delta)
	sprint.coast(delta, px * delta)
	folk.coast(delta, px * delta)
	signs.coast(delta, px * delta)
	herd.coast(delta, px * delta)
	surprise.coast(delta, px * delta)
	passage.step(px * delta)
	if fx_rng.randf() < 0.5:
		var cols: Array[Color] = [Color("#22d3ee"), Color("#fb923c"), Color("#fde047"), Color("#f8fafc")]
		_emit_sparks(fx_rng.randf_range(ROAD_LEFT, ROAD_RIGHT), player_y - fx_rng.randf_range(60.0, 330.0), 4, cols[fx_rng.randi_range(0, 3)])
	if duel.versus:
		duel.step(delta)
	_update_fx(delta, px)

func _star_time(i: int) -> float:
	return 0.35 + float(i) * 0.32

func _scroll_roadside(dy: float) -> void:
	var wb := _world_bounds()
	gate_y += dy
	if gate_y > wb.end.y + 160.0:
		gate_y = INF
	var bot_limit := wb.end.y + 120.0
	var top_seed := wb.position.y - 90.0
	for item in roadside_items:
		item["y"] = float(item["y"]) + dy
		if float(item["y"]) > bot_limit:
			var kind := _roll_prop_kind()
			item["y"] = top_seed - fx_rng.randf_range(0.0, 130.0)
			item["kind"] = kind
			item["right"] = _right_too()
			item["offset"] = 10.0 if kind == "streetlight" else _prop_offset()
			item["scale"] = fx_rng.randf_range(0.88, 1.28)
			item["fronds"] = fx_rng.randi_range(6, 7)
			item["lean"] = fx_rng.randf_range(-13.0, 13.0)
			item["rot"] = fx_rng.randf_range(0.0, TAU)

func _update_spawners(delta: float) -> void:
	if duel.versus:
		duel.update_spawners(delta)
		return
	var progress := clampf(distance / stage_len, 0.0, 1.0)
	delta *= PACE # as many cars to the kilometre at any pace
	_change_land(progress)

	var heat := lerpf(level_heat.x, level_heat.y, progress)
	if progress >= boss_at and not boss_intro_done:
		boss_intro_done = true
		boss_intro_timer = BOSS_INTRO_DURATION
		villains.announce()
		state = State.BOSS_INTRO
		sfx.set_music(SoundFX.MusicMode.BOSS_INTRO)
		Input.vibrate_handheld(110)
		return

	var boss_alive := bool(boss.get("active", false))
	var max_cars := 1 if boss_alive else (3 if heat < 0.45 else 4) + int(level_rules.get("cars", 0))
	spawn_timer -= delta
	if spawn_timer <= 0.0 and traffic.size() < max_cars:
		_spawn_traffic_car(heat, false)
		spawn_timer = lerpf(1.95, 1.18, heat) + (0.85 if boss_alive else 0.0) + rng.randf_range(0.0, 0.35)

	if speed < 158.0 and not boss_alive:
		rear_spawn_timer -= delta
		if rear_spawn_timer <= 0.0 and traffic.size() < max_cars + 1:
			_spawn_traffic_car(heat, true)
			rear_spawn_timer = rng.randf_range(2.3, 3.2)
	else:
		rear_spawn_timer = minf(rear_spawn_timer, 1.3)

	hazard_timer -= delta
	if hazard_timer <= 0.0 and hazards.size() < 2:
		_spawn_hazard()
		hazard_timer = lerpf(4.8, 3.4, heat) + rng.randf_range(0.0, 1.0)

	if distance >= next_emergency_dist:
		next_emergency_dist = distance + fx_rng.randf_range(1550.0, 2050.0)
		_spawn_emergency_scene()

	pickup_timer -= delta
	var pity_needed := energy < 28.0 and (distance - last_pickup_dist) > 360.0
	if (pickup_timer <= 0.0 or pity_needed) and pickups.size() < 3:
		_spawn_pickup("energy")
		pickup_timer = rng.randf_range(5.0, 6.8)
		last_pickup_dist = distance

	# Power-ups wait at the quarters of the road: drone, repair, drone
	if quarter < 3 and progress >= 0.25 * float(quarter + 1):
		quarter += 1
		if quarter != 2:
			_spawn_pickup("view")
	if quarter >= 2 and not repair_spawned and progress <= boss_at - 0.02 and hearts < MAX_HEARTS - 0.15:
		repair_spawned = true
		_spawn_pickup("repair")

	if distance >= next_service_dist and not boss_alive:
		next_service_dist = distance + rng.randf_range(1300.0, 1900.0)
		if progress < boss_at - 0.08:
			_spawn_service(["ambulance", "police", "fire"][service_count % 3])
			service_count += 1

func _spawn_emergency_scene() -> void:
	if scenery.land(_style()) == "tunnel" or eras.here != "": # nowhere to stand, or no ambulances yet
		return
	var wb := _world_bounds()
	emergency_scenes.append({
		"y": wb.position.y - 120.0,
		"is_ambulance": fx_rng.randf() < 0.55,
		"crash_col": [Color("#eab308"), Color("#38bdf8"), Color("#f97316")][fx_rng.randi_range(0, 2)],
		"smoke_t": 0.0,
	})

func _pick_archetype(progress: float, from_rear: bool) -> Dictionary:
	if from_rear:
		var fast_ids := [1, 2, 4, 6, 8]
		if level_rules.get("cast", "") == "classic":
			fast_ids = [12, 13, 14]
		return GameData.TRAFFIC_ARCHETYPES[fast_ids[rng.randi_range(0, fast_ids.size() - 1)]]
	if level_rules.get("cast", "") == "classic":
		return GameData.TRAFFIC_ARCHETYPES[GameData.CLASSIC_CAST[rng.randi_range(0, GameData.CLASSIC_CAST.size() - 1)] if rng.randf() > 0.13 else GameData.GIFT_CAR]
	var idx := rng.randi_range(0, GameData.EVERYDAY - 1)
	if progress < 0.18: # a calm road: small cars, a van, a kombi
		idx = [0, 1, 2, 3, 9][idx % 5]
	if (progress > 0.35 or level_rules.has("heavy")) and rng.randf() < maxf(lerpf(0.14, 0.3, progress), float(level_rules.get("heavy", 0.0))):
		idx = [6, 6, 7, 10, 11][rng.randi_range(0, 4)]
	return GameData.TRAFFIC_ARCHETYPES[idx]

func _spawn_traffic_car(progress: float, from_rear: bool) -> void:
	var wb := _world_bounds()
	var lane := rng.randi_range(0, 3)
	var lx := _lane_center(lane)
	var sy := (wb.end.y + 75.0) if from_rear else minf(SPAWN_TOP_Y, wb.position.y - 70.0)
	for tc in traffic:
		if absf(float(tc["x"]) - lx) < 48.0 and absf(float(tc["y"]) - sy) < 180.0:
			return
	var arch := _pick_archetype(progress, from_rear)
	var is_heavy := bool(arch.get("heavy", false))
	var has_fsd := bool(arch.get("fsd", false))
	var has_active_hothead := false
	for tc in traffic:
		if bool(tc.get("hothead", false)):
			has_active_hothead = true
			break
	var is_hothead := (not from_rear) and (not is_heavy) and (not has_fsd) and (not has_active_hothead) and not arch.has("gift") and str(arch["shape"]) != "moto" and rng.randf() < float(level_rules.get("hot", 0.34))
	var is_elite: bool = not duel.versus and not is_hothead and not is_heavy and not arch.has("gift") and progress > 0.4 and rng.randf() < 0.24
	var spd := rng.randf_range(float(arch["speed_min"]), float(arch["speed_max"]))
	if from_rear:
		spd = maxf(speed + 68.0, rng.randf_range(212.0, 260.0))
	var hp := 2 if is_hothead else int(arch.get("hp", 1)) + (1 if is_elite else 0)
	traffic.append({
		"x": lx,
		"y": sy,
		"target_x": lx,
		"vx": 0.0,
		"spin": 0.0,
		"spin_vel": 0.0,
		"shift_dir": (-1 if lane == 3 else (1 if lane == 0 else (-1 if rng.randf() < 0.5 else 1))),
		"can_shift": (not from_rear) and (not is_hothead) and (not has_fsd) and rng.randf() < lerpf(0.16, 0.34, progress),
		"shifted": false,
		"telegraph": 0.0,
		"w": GameData.HOTHEAD_SIZE.x if is_hothead else arch["w"],
		"h": GameData.HOTHEAD_SIZE.y if is_hothead else arch["h"],
		"shape": "sport" if is_hothead else str(arch["shape"]),
		"color": Color("#1e293b") if is_hothead else arch["color"],
		"roof": Color("#ef4444") if is_hothead else arch["roof"],
		"team": arch["team"],
		"arch": GameData.TRAFFIC_ARCHETYPES.find(arch),
		"hp": hp,
		"max_hp": hp,
		"heavy": is_heavy,
		"fsd": has_fsd,
		"hothead": is_hothead,
		"enraged": false,
		"chase_timer": 0.0,
		"ram_cd": 0.9,
		"brake_flash": 0.0,
		"from_rear": from_rear,
		"shunted_timer": 0.0,
		"wrecked": false,
		"spd": spd,
		"near_missed": false,
		"roasted": false,
		"hit_cd": 0.0,
	})
	if not duel.versus and not is_hothead and str(arch["shape"]) in ["sedan", "hatch", "muscle", "sport"] and fx_rng.randf() < float(level_rules.get("cabs", 0.0)):
		traffic[-1].merge({"color": Color("#f7c325"), "roof": Color("#1e293b"), "cab": true}, true)
	if is_elite:
		traffic[-1]["elite"] = true
		traffic[-1]["can_shift"] = false
	if arch.has("gift") and not duel.versus:
		traffic[-1]["gift"] = true
		traffic[-1]["can_shift"] = false

# Police and ambulances come from behind with their lights on, and find their own way past you.
func _spawn_service(kind: String) -> void:
	var before := traffic.size()
	_spawn_traffic_car(0.0, true)
	if traffic.size() == before:
		return
	var car: Dictionary = GameData.SERVICE[kind]
	for k: String in ["elite", "gift"]:
		traffic[-1].erase(k)
	traffic[-1].merge({"service": kind, "shape": car["shape"], "color": car["color"], "roof": car["roof"], "w": car["w"], "h": car["h"], "hp": car["hp"], "max_hp": car["hp"],
		"heavy": true, "fsd": false, "team": "GAS", "roasted": true, "siren": 0.0, "spd": maxf(speed + 130.0, 250.0)}, true)

# Look for a lane with room before reaching the car ahead, and keep well clear of the player.
func _drive_service(tc: Dictionary, delta: float) -> void:
	tc["siren"] = float(tc.get("siren", 0.0)) + delta
	if float(tc["siren"]) > 0.62:
		tc["siren"] = 0.0
		tc["siren_low"] = not bool(tc.get("siren_low", false))
		if absf(float(tc["y"]) - player_y) < 620.0:
			sfx.play("siren_low" if tc["siren_low"] else "siren")
	if bool(tc.get("enraged", false)):
		return
	tc["spray"] = maxf(0.0, float(tc.get("spray", 0.0)) - delta)
	if str(tc["service"]) == "fire": # puts out the wrecks it passes
		for other in traffic:
			if bool(other.get("burning", false)) and absf(float(other["y"]) - float(tc["y"])) < 120.0:
				other["burning"] = false
				tc["spray"] = 0.6
				tc["spray_at"] = Vector2(float(other["x"]) - float(tc["x"]), float(other["y"]) - float(tc["y"]))
				_emit_smoke(float(other["x"]), float(other["y"]), 5, 13.0)
	tc["spd"] = lerpf(float(tc["spd"]), maxf(speed + 130.0, 250.0), minf(1.0, 2.0 * delta))
	var best := -1
	var best_cost := INF
	for lane in 4:
		var x := _lane_center(lane)
		var cost := absf(x - float(tc["x"])) * 0.6
		var ahead := float(tc["y"]) - player_y
		if ahead > -90.0 and ahead < 560.0 and absf(x - player_x) < 62.0:
			cost += 900.0
		for other in traffic:
			if is_same(other, tc) or bool(other["wrecked"]):
				continue
			var gap := float(tc["y"]) - float(other["y"])
			if gap > -90.0 and gap < 330.0 and absf(x - float(other["x"])) < 44.0:
				cost += 300.0
		if cost < best_cost:
			best_cost = cost
			best = lane
	tc["target_x"] = _lane_center(best)

func _boss_who() -> String:
	var who: String = villains.who if villains.who != "" else str(level_rules.get("who", "car"))
	return who if GameData.BOSSES.has(who) else "car"

func _spawn_stage_boss() -> void:
	boss_spawned = true
	var wb := _world_bounds()
	var who := _boss_who()
	var boss_hp: float = float(level_rules.get("boss", 5.0)) + villains.extra_life(who)
	var boss_is_ev: bool = GameData.BOSSES[who].get("ev", not _is_ev())
	var from_behind := level % 2 == 0
	var start_y := (wb.end.y + 85.0) if from_behind else (wb.position.y - 75.0)
	var start_lane_x := _lane_center(0 if player_x > ROAD_LEFT + ROAD_W * 0.5 else 3)
	boss = {
		"active": true,
		"is_ev": boss_is_ev,
		"fsd": boss_is_ev,
		"from_behind_intro": from_behind,
		"hp": boss_hp,
		"max_hp": boss_hp,
		"x": start_lane_x,
		"y": start_y,
		"vx": 0.0,
		"who": who,
		"ready": villains.ready(who),
		"w": GameData.BOSSES[who]["w"],
		"h": GameData.BOSSES[who]["h"],
		"attack_cd": 1.9,
		"telegraph": 0.0,
		"lunge_dir": 0.0,
		"lunge_timer": 0.0,
		"stun_timer": 0.0,
		"hit_cd": 0.0,
		"spin": 0.0,
	}

func _spawn_hazard() -> void:
	var wb := _world_bounds()
	var lane := rng.randi_range(0, 3)
	var lx := _lane_center(lane) + rng.randf_range(-10.0, 10.0)
	var kind := "oil" if rng.randf() < float(level_rules.get("oil", 0.70)) else ("pothole" if rng.randf() < 0.55 else "debris")
	hazards.append({
		"kind": kind,
		"x": lx,
		"y": minf(SPAWN_TOP_Y, wb.position.y - 50.0),
		"r": 24.0 if kind == "oil" else 19.0,
		"seed": rng.randf_range(0.0, TAU),
	})

func _spawn_pickup(kind: String) -> void:
	var wb := _world_bounds()
	var lane := rng.randi_range(0, 3)
	var lx := _lane_center(lane)
	pickups.append({
		"kind": kind,
		"x": lx,
		"y": minf(SPAWN_TOP_Y, wb.position.y - 60.0),
		"is_ev": _is_ev(),
		"w": 46.0,
		"h": 52.0,
		"pulse": 0.0,
	})

func _update_boss(delta: float) -> void:
	if not bool(boss.get("active", false)):
		return
	boss["hit_cd"] = maxf(0.0, float(boss["hit_cd"]) - delta)
	boss["stun_timer"] = maxf(0.0, float(boss["stun_timer"]) - delta)
	var hurt := 1.0 - float(boss["hp"]) / maxf(1.0, float(boss["max_hp"]))
	if hurt > 0.3 and fx_rng.randf() < hurt * 0.4: # smoke first, fire near the end
		_emit_smoke(float(boss["x"]), float(boss["y"]) - 22.0, 1, 5.0 + 7.0 * hurt)
		if hurt > 0.65:
			_emit_sparks(float(boss["x"]), float(boss["y"]) - 22.0, 1, Color("#ff8a3d"))

	for i in int(boss.get("wheels_gone", 0)): # the bare axle scrapes along the road
		if fx_rng.randf() < 0.35:
			_emit_sparks(float(boss["x"]) + _boss_wheel(i).x, float(boss["y"]) + _boss_wheel(i).y + 6.0, 1, SUN)
	if bool(boss.get("from_behind_intro", false)):
		boss["y"] = float(boss["y"]) - 430.0 * delta
		if float(boss["y"]) <= player_y - 72.0:
			boss["from_behind_intro"] = false
		return

	var anger := 1.0 - (float(boss["hp"]) / float(boss["max_hp"]))
	var desired_y := player_y - lerpf(82.0, 28.0, anger) + sin(run_time * 2.2) * 32.0
	if float(boss["stun_timer"]) > 0.0:
		boss["y"] = float(boss["y"]) + 40.0 * delta
		boss["x"] = float(boss["x"]) + float(boss["vx"]) * delta
		boss["vx"] = lerpf(float(boss["vx"]), 0.0, minf(1.0, 4.0 * delta))
		boss["spin"] = lerpf(float(boss["spin"]), 0.0, minf(1.0, 7.0 * delta))
	elif str(boss.get("who", "car")) == "ufo" and _fly_ufo(delta, anger):
		pass
	elif villains.trick(delta, anger):
		pass
	else:
		if str(boss.get("who", "car")) == "blaze":
			_leave_flames(delta)
		boss["y"] = lerpf(float(boss["y"]), desired_y, minf(1.0, (2.3 + anger * 1.4) * delta))
		boss["spin"] = clampf(float(boss["vx"]) / 520.0, -0.22, 0.22)

		var dodge_x := 0.0
		for hz in hazards:
			var hy := float(hz["y"])
			if hy < float(boss["y"]) and float(boss["y"]) - hy < 170.0 and absf(float(hz["x"]) - float(boss["x"])) < 44.0:
				dodge_x = 85.0 if float(boss["x"]) < ROAD_LEFT + ROAD_W * 0.5 else -85.0
				break

		if float(boss["lunge_timer"]) > 0.0:
			boss["lunge_timer"] = float(boss["lunge_timer"]) - delta
			boss["x"] = float(boss["x"]) + float(boss["vx"]) * delta
		elif float(boss["telegraph"]) > 0.0:
			boss["telegraph"] = float(boss["telegraph"]) - delta
			if float(boss["telegraph"]) <= 0.0:
				boss["lunge_timer"] = villains.lunge_time(str(boss.get("who", "car")))
				boss["vx"] = float(boss["lunge_dir"]) * lerpf(430.0, 560.0, anger)
				sfx.play_shunt()
		else:
			var beside := maxf(56.0, (PLAYER_W + float(boss["w"])) * 0.46 + 13.0)
			var edge := float(boss["w"]) * 0.5 + 10.0
			var stalk_x := clampf(player_x + (beside if float(boss["x"]) >= player_x else -beside) + dodge_x, ROAD_LEFT + edge, ROAD_RIGHT - edge)
			var dx_stalk := stalk_x - float(boss["x"])
			boss["vx"] = clampf(dx_stalk * (2.6 + anger * 1.6), -260.0, 260.0)
			boss["x"] = float(boss["x"]) + float(boss["vx"]) * delta
			boss["attack_cd"] = float(boss["attack_cd"]) - delta
			if float(boss["attack_cd"]) <= 0.0 and absf(float(boss["y"]) - player_y) < 92.0:
				boss["telegraph"] = lerpf(0.55, 0.38, anger)
				boss["lunge_dir"] = 1.0 if player_x >= float(boss["x"]) else -1.0
				boss["attack_cd"] = lerpf(2.5, 1.45, anger)

	var b_min := ROAD_LEFT + float(boss["w"]) * 0.48
	var b_max := ROAD_RIGHT - float(boss["w"]) * 0.48
	if float(boss["x"]) < b_min or float(boss["x"]) > b_max:
		boss["x"] = clampf(float(boss["x"]), b_min + 4.0, b_max - 4.0)
		if float(boss["stun_timer"]) > 0.05 or float(boss["lunge_timer"]) > 0.0:
			var throw_vx := float(boss["vx"])
			# Thrown hard at the kerb when it is nearly done: it does not come back from that.
			var over := float(boss["stun_timer"]) > 0.05 and absf(throw_vx) > 200.0 and float(boss["hp"]) <= 2.0
			boss["lunge_timer"] = 0.0
			boss["vx"] = -throw_vx * 0.35
			_damage_boss(2.0 if over else 1.0, Villains.WALL)
			if over and not bool(boss.get("active", false)):
				_boss_over_kerb(signf(throw_vx))
		else:
			boss["vx"] = 0.0
	if not bool(boss.get("active", false)):
		return
	_boss_into_cars()
	if not bool(boss.get("active", false)):
		return

	var dx := absf(player_x - float(boss["x"]))
	var dy := absf(player_y - float(boss["y"]))
	var hw := (PLAYER_W + float(boss["w"])) * 0.46
	var hh := (PLAYER_H + float(boss["h"])) * 0.46
	if dx < hw and dy < hh and float(boss["hit_cd"]) <= 0.0:
		boss["hit_cd"] = 0.45
		var push_dir := 1.0 if float(boss["x"]) >= player_x else -1.0
		var player_whip := absf(player_vx) > 155.0 and dx > hw * 0.38
		if ramming():
			boss["vx"] = push_dir * 540.0
			boss["stun_timer"] = 0.85
			boss["lunge_timer"] = 0.0
			boss["telegraph"] = 0.0
			player_vx = -push_dir * 120.0
			_damage_boss(1.5, Villains.NITRO)
		elif player_whip and float(boss["lunge_timer"]) <= 0.0:
			boss["vx"] = push_dir * 460.0
			boss["stun_timer"] = 0.75
			boss["telegraph"] = 0.0
			player_vx = -push_dir * 140.0
			boost = minf(100.0, boost + 18.0)
			shake = maxf(shake, 7.0)
			_emit_sparks((player_x + float(boss["x"])) * 0.5, player_y, 12, Color("#fde047"))
			sfx.play_shunt()
			_damage_boss(0.5, Villains.RAM)
		else:
			player_vx = -push_dir * 260.0
			boss["vx"] = push_dir * 140.0
			boss["lunge_timer"] = 0.0
			_take_damage(1.0)

# Off the road it goes, and blows up in the scenery.
func _boss_over_kerb(side: float) -> void:
	if traffic.is_empty() or not bool(traffic[-1].get("burning", false)):
		return
	var wreck: Dictionary = traffic[-1]
	wreck["vx"] = side * 330.0
	wreck["spin_vel"] = side * 10.0
	_emit_sparks(float(wreck["x"]), float(wreck["y"]), 26, SUN)
	_emit_smoke(float(wreck["x"]) + side * 40.0, float(wreck["y"]), 8, 20.0)
	takedown_banner_sub = "OFF THE ROAD! +2000"
	score += 500
	sfx.play_crash()

# A boss that lunges or is thrown into another car wrecks it, and hurts itself.
func _boss_into_cars() -> void:
	if (float(boss["stun_timer"]) <= 0.05 and float(boss["lunge_timer"]) <= 0.0) or absf(float(boss["vx"])) < 200.0:
		return
	for tc: Dictionary in traffic:
		if bool(tc["wrecked"]) or bool(tc.get("mirror", false)) or GameData.spared(tc) or (float(tc["x"]) - float(boss["x"])) * float(boss["vx"]) <= 0.0:
			continue
		if absf(float(tc["x"]) - float(boss["x"])) < (float(tc["w"]) + float(boss["w"])) * 0.48 and absf(float(tc["y"]) - float(boss["y"])) < (float(tc["h"]) + float(boss["h"])) * 0.46:
			var push := signf(float(boss["vx"]))
			tc["vx"] = push * 300.0
			tc["spin_vel"] = push * 9.0
			boss["vx"] = -push * 120.0
			boss["lunge_timer"] = 0.0
			boss["stun_timer"] = 0.6
			_damage_traffic(tc, 9, "PILE-UP!")
			_damage_boss(1.0, Villains.WALL)
			return

# Flames where the biker has been: harmless beside you, not in front of you.
func _leave_flames(delta: float) -> void:
	boss["flame_cd"] = float(boss.get("flame_cd", 0.5)) - delta
	if float(boss["flame_cd"]) > 0.0 or float(boss["y"]) > player_y - 40.0:
		return
	boss["flame_cd"] = 0.42
	var burning := 0
	for hz in hazards:
		burning += 1 if str(hz.get("kind", "")) == "fire" else 0
	if burning < 6:
		hazards.append({"kind": "fire", "x": float(boss["x"]), "y": float(boss["y"]) + 34.0, "r": 14.0, "seed": fx_rng.randf_range(0.0, TAU)})

# Up ahead, stop, beam. True while it does that. Between two beams it drives beside you like any boss, and can be rammed.
func _fly_ufo(delta: float, anger: float) -> bool:
	var stage := int(boss.get("fly", 0))
	if stage == 0:
		boss["beam_cd"] = float(boss.get("beam_cd", 2.5)) - delta
		boss["attack_cd"] = 9.0 # it never lunges
		if float(boss["beam_cd"]) > 0.0:
			return false
		boss["fly"] = 1
		boss["fly_t"] = 1.1
		return true
	boss["fly_t"] = float(boss.get("fly_t", 0.0)) - delta
	boss["y"] = lerpf(float(boss["y"]), player_y - 250.0, minf(1.0, 3.6 * delta))
	boss["spin"] = 0.0
	boss["vx"] = 0.0
	if stage == 1: # still following you
		var half := float(boss["w"]) * 0.48 + 5.0
		boss["x"] = move_toward(float(boss["x"]), clampf(player_x, ROAD_LEFT + half, ROAD_RIGHT - half), 300.0 * delta)
		if float(boss["fly_t"]) <= 0.0:
			boss["fly"] = 2
			boss["fly_t"] = lerpf(0.75, 0.55, anger)
			sfx.play_horn()
	elif stage == 2: # stands still and warns
		if float(boss["fly_t"]) <= 0.0:
			boss["fly"] = 3
			boss["fly_t"] = 0.55
			boss["beam_hit"] = false
			sfx.play_shunt()
	else:
		if not bool(boss.get("beam_hit", false)) and absf(player_x - float(boss["x"])) < BEAM_HALF + PLAYER_W * 0.3 and float(boss["y"]) < player_y:
			boss["beam_hit"] = true
			boost = maxf(0.0, boost - 25.0)
			_take_damage(0.7)
		if float(boss["fly_t"]) <= 0.0:
			boss["fly"] = 0
			boss["beam_cd"] = lerpf(5.5, 4.0, anger)
	return true

# A boss loses its first wheel at half its life and the second near the end.
func _boss_wheels_gone() -> int:
	if str(boss.get("who", "car")) in ["blaze", "ufo"]:
		return 0
	var left := float(boss["hp"]) / maxf(1.0, float(boss["max_hp"]))
	return 2 if left <= 0.26 else (1 if left <= 0.5 else 0)

func _boss_wheel(i: int) -> Vector2:
	return Vector2(float(boss.get("w", 40.0)) * (-0.5 if i == 0 else 0.5), float(boss.get("h", 74.0)) * 0.5 - 14.0)

func _damage_boss(dmg: float, how := 0) -> void:
	if not bool(boss.get("active", false)):
		return
	if how != 0 and how == int(boss.get("ready", 0)): # it learnt from last time
		dmg *= 0.6
		_add_popup(float(boss["x"]), float(boss["y"]) - 58.0, "PREPARED!", MIST, false)
	boss["hp"] = maxf(0.0, float(boss["hp"]) - dmg)
	var gone := _boss_wheels_gone()
	while int(boss.get("wheels_gone", 0)) < gone:
		var off := _boss_wheel(int(boss.get("wheels_gone", 0)))
		boss["wheels_gone"] = int(boss.get("wheels_gone", 0)) + 1
		_shed_parts(float(boss["x"]) + off.x, float(boss["y"]) + off.y, Color("#1f2937"), 1)
		parts[-1]["kind"] = 0
	if str(boss.get("who", "car")) != "car":
		_shed_parts(float(boss["x"]), float(boss["y"]), Color("#8b96a8"), 1)
	boss["fsd"] = false
	hitstop_timer = 0.08
	shake = maxf(shake, 12.0)
	score += int(300.0 * dmg)
	boost = minf(100.0, boost + 28.0)
	_emit_sparks(float(boss["x"]), float(boss["y"]), 20, Color("#fde047"))
	sfx.play_takedown()
	Input.vibrate_handheld(95)
	if float(boss["hp"]) <= 0.01:
		boss["active"] = false
		boss_defeated = true
		slowmo_timer = SLOWMO_TIME
		sfx.set_music(SoundFX.MusicMode.SCENIC)
		takedowns += 1
		fill_rage(22.0)
		score += 1500
		boost = 100.0
		energy = minf(100.0, energy + 20.0)
		_emit_sparks(float(boss["x"]), float(boss["y"]), 34, Color("#f97316"))
		_emit_smoke(float(boss["x"]), float(boss["y"]), 8, 18.0)
		_leave_boss_wreck()
		var loser := str(boss.get("who", "car"))
		villains.fell(loser, how)
		takedown_banner_text = str(GameData.BOSSES[loser]["name"]) + " KO!"
		takedown_banner_sub = villains.moral()
		takedown_banner_timer = 2.6

func _boss_shape(ev: bool) -> String:
	var who := str(boss.get("who", "car"))
	return who if who != "car" else ("cyber" if ev else "muscle")

# The beaten boss stays on the road as a burning wreck.
func _leave_boss_wreck() -> void:
	var bx := float(boss["x"])
	var ev := bool(boss.get("is_ev", false))
	var side := 1.0 if bx >= player_x else -1.0
	traffic.append({"x": bx, "y": float(boss["y"]), "target_x": bx, "vx": side * 150.0, "spin": 0.0, "spin_vel": side * 5.0, "shift_dir": 1, "can_shift": false, "shifted": false,
		"telegraph": 0.0, "w": float(boss.get("w", 40.0)), "h": float(boss.get("h", 74.0)), "shape": _boss_shape(ev), "color": Color("#1f2937"), "roof": Color("#22d3ee") if ev else Color("#f59e0b"),
		"team": "EV" if ev else "GAS", "arch": 6 if ev else 2, "hp": 0, "max_hp": 1, "heavy": true, "fsd": false, "hothead": false, "enraged": false, "chase_timer": 0.0, "ram_cd": 0.9,
		"brake_flash": 0.0, "from_rear": false, "shunted_timer": 0.0, "wrecked": true, "burning": true, "spd": 60.0, "near_missed": true, "roasted": true, "hit_cd": 0.0})
	_shed_parts(bx, float(boss["y"]), Color("#1f2937"), 9)

func _update_entities(delta: float, px_per_sec: float) -> void:
	var wb := _world_bounds()
	var is_ev := _is_ev()
	var my_team := "EV" if is_ev else "GAS"

	for i in range(emergency_scenes.size() - 1, -1, -1):
		var es: Dictionary = emergency_scenes[i]
		es["y"] = float(es["y"]) + px_per_sec * delta
		es["smoke_t"] = float(es["smoke_t"]) + delta
		if float(es["smoke_t"]) > 0.24:
			es["smoke_t"] = 0.0
			_emit_smoke(ROAD_LEFT - 42.0, float(es["y"]) - 28.0, 1, 8.0)
		if float(es["y"]) > wb.end.y + 180.0:
			emergency_scenes.remove_at(i)

	for i in range(traffic.size() - 1, -1, -1):
		var tc: Dictionary = traffic[i]
		if bool(tc.get("mirror", false)):
			duel.move_mirror(tc, delta)
		else:
			_drive_traffic(tc, i, delta)

		# Subtle smoke wisp on damaged cars!
		if not bool(tc["wrecked"]) and int(tc["hp"]) < int(tc["max_hp"]) and randf() < 0.14:
			_emit_smoke(float(tc["x"]), float(tc["y"]) - 12.0, 1, 5.0)
		if bool(tc.get("burning", false)) and fx_rng.randf() < 0.5:
			_emit_smoke(float(tc["x"]), float(tc["y"]) - 8.0, 1, 11.0)
			_emit_sparks(float(tc["x"]), float(tc["y"]) - 8.0, 1, Color("#ff8a3d"))

		var dx := absf(player_x - float(tc["x"]))
		var dy := absf(player_y - float(tc["y"]))
		var hw := (PLAYER_W + float(tc["w"])) * 0.45
		var hh := (PLAYER_H + float(tc["h"])) * 0.45

		if tc.has("gift") and not bool(tc["wrecked"]) and dx < hw + 4.0 and dy < hh + 4.0: # a friend from the old days
			tc.erase("gift")
			tc["hit_cd"] = 1.2
			tc["near_missed"] = true
			tc["spd"] = speed + 150.0
			energy = minf(100.0, energy + 30.0)
			score += 300
			_add_popup(float(tc["x"]), float(tc["y"]) - 46.0, "+FUEL" if not is_ev else "+POWER", SUN, false)
			sfx.play_pickup(is_ev)
		elif not bool(tc["wrecked"]) and dx < hw and dy < hh and float(tc["hit_cd"]) <= 0.0:
			tc["hit_cd"] = 0.42
			duel.claim(tc)
			var push_sign := 1 if float(tc["x"]) >= player_x else -1
			var push_dir := float(push_sign)
			var hit_from_behind := float(tc["y"]) > player_y + 14.0 and float(tc["spd"]) > speed + 10.0
			var bad_nose_angle := dx <= hw * 0.42 and float(tc["y"]) < player_y - 8.0 and not ramming()
			var hard_whip := absf(player_vx) >= 155.0

			tc["knocked"] = 1.3 # until then, whatever it runs into hurts it too
			var service := str(tc.get("service", ""))
			if GameData.spared(tc) and not hit_from_behind:
				score = maxi(0, score - 500)
				combo = 0
				_add_popup(float(tc["x"]), float(tc["y"]) - 46.0, "-500", CORAL, false)
			if (service == "police" or bool(tc.get("hothead", false))) and not bool(tc.get("enraged", false)):
				tc["enraged"] = true
				tc["chase_timer"] = 9.0
				sfx.play_horn()

			if hit_from_behind and not ramming():
				speed += 42.0
				tc["spd"] = maxf(90.0, speed - 45.0)
				tc["brake_flash"] = 0.6
				tc["target_x"] = _lane_center(_nearest_lane(float(tc["x"])) + push_sign)
				_take_damage(1.0)
			elif ramming():
				tc["fsd"] = false
				tc["vx"] = push_dir * 580.0
				tc["spin_vel"] = push_dir * 11.0
				tc["shunted_timer"] = 1.4
				player_vx = -push_dir * 95.0
				_damage_traffic(tc, 2, "BOOST KO" if boosting else "RAGE KO")
			elif GameData.spared(tc) or (bool(tc["fsd"]) and not hard_whip):
				player_vx = -push_dir * 260.0
				tc["vx"] = push_dir * 85.0
				tc["shunted_timer"] = 0.25
				shake = maxf(shake, 7.0)
				_emit_sparks((player_x + float(tc["x"])) * 0.5, player_y, 10, Color("#38bdf8"))
				sfx.play_shunt()
				_take_damage(0.6 if bad_nose_angle else 0.35)
			elif bad_nose_angle:
				player_vx -= push_dir * 180.0
				speed = maxf(82.0, speed - 65.0)
				tc["brake_flash"] = 0.45
				_take_damage(1.0)
			else:
				# Side hit! Single-HP cars fly across lanes; Multi-HP / damaged cars get knocked cleanly into the NEXT LANE!
				tc["fsd"] = false
				tc["brake_flash"] = 0.55
				player_vx = -push_dir * 135.0
				boost = minf(100.0, boost + 16.0)
				score += 80
				shake = maxf(shake, 5.5)
				_emit_sparks((player_x + float(tc["x"])) * 0.5, player_y, 10, Color("#fde047"))
				sfx.play_shunt()
				Input.vibrate_handheld(45)
				if not hard_whip:
					_take_damage(0.18)

				var cur_lane := _nearest_lane(float(tc["x"]))
				var desired_lane := cur_lane + push_sign
				if int(tc["hp"]) > 1:
					tc["hp"] = int(tc["hp"]) - 1
					_emit_smoke(float(tc["x"]), float(tc["y"]), 2, 7.0)
					_shed_parts(float(tc["x"]), float(tc["y"]), tc["color"], 1)
					if desired_lane < 0 or desired_lane > 3:
						# Already in outer lane -> knocked straight into the guardrail!
						tc["vx"] = push_dir * 420.0
						tc["spin_vel"] = push_dir * 5.0
						tc["shunted_timer"] = 0.85
					else:
						# Damaged car moves decisively into the NEXT LANE!
						tc["target_x"] = _lane_center(desired_lane)
						tc["spin"] = push_dir * 0.16
						tc["shunted_timer"] = 0.0
				else:
					# 1-HP car or last-HP car: full shunt slide toward wall / next lane!
					if hard_whip or desired_lane < 0 or desired_lane > 3:
						tc["vx"] = push_dir * 510.0
						tc["spin_vel"] = push_dir * 5.8
						tc["shunted_timer"] = 1.35
					else:
						tc["target_x"] = _lane_center(desired_lane)
						tc["spin"] = push_dir * 0.18
		elif not bool(tc["wrecked"]) and not tc["near_missed"] and float(tc["y"]) > player_y + 6.0 and dy < 76.0 and dx < hw + 34.0:
			tc["near_missed"] = true
			near_misses += 1
			combo += 1
			combo_timer = 3.5
			fill_rage(12.0 + minf(12.0, float(combo) * 2.0))
			var bonus := 60 + combo * 15
			score += bonus
			boost = minf(100.0, boost + 18.0)
			_emit_sparks((player_x + float(tc["x"])) * 0.5, player_y, 5, Color("#fef08a"))
			sfx.play_near_miss(is_ev)
			if str(tc["team"]) != my_team and not tc["roasted"] and fx_rng.randf() < 0.35:
				tc["roasted"] = true
				var lines: Array = GameData.EV_ROASTS if is_ev else GameData.GAS_ROASTS
				var msg: String = str(lines[fx_rng.randi_range(0, lines.size() - 1)])
				_add_popup(float(tc["x"]), float(tc["y"]) - 42.0, msg, Color("#f8fafc"), true)

		if float(tc["y"]) > wb.end.y + 190.0 or float(tc["y"]) < wb.position.y - 260.0:
			duel.left_view(tc)
			traffic.remove_at(i)

	for i in range(hazards.size() - 1, -1, -1):
		var hz: Dictionary = hazards[i]
		hz["y"] = float(hz["y"]) + px_per_sec * delta
		if Vector2(player_x, player_y).distance_to(Vector2(float(hz["x"]), float(hz["y"]))) < float(hz["r"]) + 14.0:
			var kind := str(hz.get("kind", "oil"))
			if kind == "oil":
				if oil_slip_timer <= 0.0:
					oil_slip_timer = 0.78
					speed = maxf(95.0, speed - 22.0)
					shake = maxf(shake, 3.5)
					sfx.play_oil_slip()
			elif kind == "fire":
				hazards.remove_at(i)
				_emit_sparks(player_x, player_y - 20.0, 8, Color("#ff8a3d"))
				_take_damage(0.35)
				continue
			elif kind == "debris":
				hazards.remove_at(i)
				speed = maxf(92.0, speed - 12.0)
				_scatter_debris(hz)
				_take_damage(0.2)
				continue
			else: # a hole stays a hole, but counts once
				if flat_tire_timer <= 0.0 and not bool(hz.get("hit", false)):
					pothole_hits += 1
					shake = maxf(shake, 4.5)
					_emit_sparks(player_x + 14.0, player_y + 20.0, 6, Color("#a8a29e"))
					if pothole_hits >= 3:
						pothole_hits = 0
						flat_tire_timer = FLAT_TIRE_DURATION
						speed = minf(speed, 130.0)
						sfx.play_tire_flat()
						Input.vibrate_handheld(85)
					else:
						speed = maxf(92.0, speed - 16.0)
						sfx.play_pothole()
						Input.vibrate_handheld(30)
				hz["hit"] = true
		if float(hz["y"]) > wb.end.y + 140.0:
			hazards.remove_at(i)

	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		pk["y"] = float(pk["y"]) + px_per_sec * delta
		pk["pulse"] = float(pk["pulse"]) + delta * 6.0
		var dx := absf(player_x - float(pk["x"]))
		var dy := absf(player_y - float(pk["y"]))
		if dx < float(pk["w"]) * 0.65 + PLAYER_W * 0.45 and dy < float(pk["h"]) * 0.65 + PLAYER_H * 0.45:
			var kind := str(pk.get("kind", "energy"))
			if kind == "view":
				long_view_timer = LONG_VIEW_DURATION
				score += 120
				sfx.play_long_view()
				Input.vibrate_handheld(28)
				_emit_sparks(float(pk["x"]), float(pk["y"]), 10, Color("#38bdf8"))
			elif kind == "weapon":
				if duel.versus:
					duel.open_crate()
				else:
					robots.take(str(pk.get("item", "missile")))
				sfx.play_star()
				Input.vibrate_handheld(28)
			elif kind == "nitro":
				boost = 100.0
				score += 100
				sfx.play_boost(is_ev)
				_emit_sparks(float(pk["x"]), float(pk["y"]), 9, SUN)
			elif kind == "repair":
				hearts = minf(MAX_HEARTS, hearts + 2.0)
				pothole_hits = 0
				flat_tire_timer = 0.0
				sfx.play_heal()
				Input.vibrate_handheld(40)
				_emit_sparks(float(pk["x"]), float(pk["y"]), 12, Color("#4ade80"))
			else:
				var amount := 28.0 if is_ev else 30.0
				energy = minf(100.0, energy + amount)
				boost = minf(100.0, boost + 25.0)
				score += 100
				sfx.play_pickup(is_ev)
				Input.vibrate_handheld(22)
				_emit_sparks(float(pk["x"]), float(pk["y"]), 9, Color("#4ade80" if is_ev else "#fb923c"))
			pickups.remove_at(i)
		elif float(pk["y"]) > wb.end.y + 140.0:
			pickups.remove_at(i)

# One traffic car thinking and moving for itself.
func _drive_traffic(tc: Dictionary, i: int, delta: float) -> void:
	tc["brake_flash"] = maxf(0.0, float(tc.get("brake_flash", 0.0)) - delta)

	if bool(tc.get("enraged", false)) and not bool(tc["wrecked"]):
		tc["chase_timer"] = float(tc["chase_timer"]) - delta
		if float(tc["chase_timer"]) > 0.0:
			var target_spd := speed + clampf((float(tc["y"]) - (player_y - 10.0)) * 0.65, -45.0, 55.0)
			if target_spd < float(tc["spd"]) - 8.0:
				tc["brake_flash"] = 0.25
			tc["spd"] = lerpf(float(tc["spd"]), target_spd, minf(1.0, 3.8 * delta))
		else:
			tc["enraged"] = false

	if not bool(tc["wrecked"]) and not bool(tc.get("enraged", false)):
		_follow_traffic(tc, delta)

	var rel_spd := (speed - float(tc["spd"])) * PX_SPEED
	if bool(tc["wrecked"]):
		rel_spd = maxf(rel_spd, 340.0)
	tc["y"] = float(tc["y"]) + rel_spd * delta
	tc["hit_cd"] = maxf(0.0, float(tc["hit_cd"]) - delta)
	if float(tc.get("knocked", 0.0)) > 0.0 and not bool(tc["wrecked"]):
		tc["knocked"] = float(tc["knocked"]) - delta
		_knock_into_things(tc)
	if tc.has("service") and not bool(tc["wrecked"]):
		_drive_service(tc, delta)
	elif tc.has("elite") and not bool(tc["wrecked"]):
		_hunt_power_ups(tc)
	elif str(tc.get("shape", "")) == "pickup" and is_ev_race() and float(tc["y"]) < player_y - 40.0 and absf(float(tc["x"]) - player_x) < 70.0 and fx_rng.randf() < 0.45:
		_emit_smoke(float(tc["x"]) + 10.0, float(tc["y"]) + 34.0, 1, 9.0) # rolling coal at an electric car

	if float(tc["shunted_timer"]) > 0.0 or bool(tc["wrecked"]):
		tc["shunted_timer"] = maxf(0.0, float(tc["shunted_timer"]) - delta)
		tc["x"] = float(tc["x"]) + float(tc["vx"]) * delta
		tc["spin"] = float(tc["spin"]) + float(tc["spin_vel"]) * delta
		if not bool(tc["wrecked"]) and float(tc["shunted_timer"]) <= 0.02:
			tc["spin"] = 0.0
			tc["spin_vel"] = 0.0
		if randf() < 0.8:
			skid_marks.append({"x": float(tc["x"]) - 8.0, "y": float(tc["y"]) + 14.0, "life": 0.5, "col": Color(0.08, 0.1, 0.14, 0.36)})
		if not bool(tc["wrecked"]) and (float(tc["x"]) < ROAD_LEFT + float(tc["w"]) * 0.45 or float(tc["x"]) > ROAD_RIGHT - float(tc["w"]) * 0.45):
			tc["x"] = clampf(float(tc["x"]), ROAD_LEFT + 14.0, ROAD_RIGHT - 14.0)
			tc["vx"] = -float(tc["vx"]) * 0.25
			_damage_traffic(tc, _knock_dmg(tc), "WALL KO")
			if not bool(tc["wrecked"]): # a tough one bounces back to its lane
				tc["shunted_timer"] = 0.0
				tc["target_x"] = _lane_center(_nearest_lane(float(tc["x"])))
		if not bool(tc["wrecked"]):
			for j in traffic.size():
				if j == i:
					continue
				var other: Dictionary = traffic[j]
				if bool(other["wrecked"]):
					continue
				if absf(float(tc["x"]) - float(other["x"])) < (float(tc["w"]) + float(other["w"])) * 0.48 and absf(float(tc["y"]) - float(other["y"])) < (float(tc["h"]) + float(other["h"])) * 0.48:
					_damage_traffic(tc, _knock_dmg(tc), "CHAIN KO")
					other["fsd"] = false
					_damage_traffic(other, _knock_dmg(other), "CHAIN KO")
					tc["knocked"] = 0.0
					break
	else:
		tc["spin"] = lerpf(float(tc["spin"]), 0.0, minf(1.0, 8.0 * delta))
		if bool(tc["fsd"]):
			for hz in hazards:
				var hy := float(hz["y"])
				if hy < float(tc["y"]) and float(tc["y"]) - hy < 130.0 and absf(float(hz["x"]) - float(tc["x"])) < 36.0:
					var cur_l := _nearest_lane(float(tc["x"]))
					var next_l := cur_l + 1 if cur_l < 2 else cur_l - 1
					tc["target_x"] = _lane_center(next_l)
					break

		if bool(tc.get("enraged", false)):
			tc["ram_cd"] = float(tc["ram_cd"]) - delta
			if float(tc["ram_cd"]) <= 0.0 and absf(float(tc["y"]) - player_y) < 58.0:
				tc["ram_cd"] = 1.25
				sfx.play_horn()
				tc["vx"] = (280.0 if player_x >= float(tc["x"]) else -280.0)
				tc["shunted_timer"] = 0.28
			else:
				tc["target_x"] = clampf(player_x, ROAD_LEFT + 32.0, ROAD_RIGHT - 32.0)
			tc["x"] = lerpf(float(tc["x"]), float(tc["target_x"]), minf(1.0, 3.4 * delta))
		elif tc["can_shift"] and not tc["shifted"] and float(tc["y"]) > 40.0 and float(tc["y"]) < 360.0:
			tc["telegraph"] = float(tc["telegraph"]) + delta
			if float(tc["telegraph"]) > 0.7:
				tc["shifted"] = true
				var next_lane := clampi(_nearest_lane(float(tc["x"])) + int(tc["shift_dir"]), 0, 3)
				tc["target_x"] = _lane_center(next_lane)
				tc["brake_flash"] = 0.35
			tc["x"] = lerpf(float(tc["x"]), float(tc["target_x"]), minf(1.0, 5.2 * delta))
		else:
			tc["x"] = lerpf(float(tc["x"]), float(tc["target_x"]), minf(1.0, (3.2 if tc.has("service") else 5.8) * delta))

func is_ev_race() -> bool:
	return _is_ev() and state == State.PLAYING

# Elite drivers know what a power-up is worth, and race you for it.
func _hunt_power_ups(tc: Dictionary) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		var ahead := float(tc["y"]) - float(pk["y"])
		if ahead < -20.0 or ahead > 380.0:
			continue
		if float(tc["shunted_timer"]) <= 0.0:
			tc["target_x"] = _lane_center(_nearest_lane(float(pk["x"])))
		if ahead < 46.0 and absf(float(pk["x"]) - float(tc["x"])) < 30.0:
			pickups.remove_at(i)
			tc["hp"] = int(tc["max_hp"])
			tc["spd"] = float(tc["spd"]) + 35.0
			_emit_sparks(float(tc["x"]), float(tc["y"]), 9, SUN)
			_add_popup(float(tc["x"]), float(tc["y"]) - 44.0, "MINE!", SUN, false)
			sfx.play_near_miss(true)
		return

# Big cars lose one life at a time, small ones two.
func _knock_dmg(tc: Dictionary) -> int:
	return 1 if bool(tc.get("heavy", false)) else 2

# A car you knocked aside gets hurt by what it lands on: a hole, loose parts or another car.
func _knock_into_things(tc: Dictionary) -> void:
	var at := Vector2(float(tc["x"]), float(tc["y"]))
	for i in range(hazards.size() - 1, -1, -1):
		var hz: Dictionary = hazards[i]
		if str(hz.get("kind", "oil")) in ["oil", "fire"] or absf(float(hz["x"]) - at.x) > float(tc["w"]) * 0.5 + 8.0 or absf(float(hz["y"]) - at.y) > float(tc["h"]) * 0.5 + 6.0:
			continue
		var hole := str(hz["kind"]) == "pothole"
		tc["knocked"] = 0.0
		if not hole:
			hazards.remove_at(i)
			_scatter_debris(hz)
		_shed_parts(at.x, at.y, tc["color"], 1)
		_damage_traffic(tc, 1, "POTHOLE KO" if hole else "SCRAP KO")
		return
	if float(tc["shunted_timer"]) > 0.0:
		return # a sliding car has its own check
	for other in traffic:
		if is_same(other, tc) or bool(other["wrecked"]):
			continue
		if absf(at.x - float(other["x"])) < (float(tc["w"]) + float(other["w"])) * 0.48 and absf(at.y - float(other["y"])) < (float(tc["h"]) + float(other["h"])) * 0.46:
			tc["knocked"] = 0.0
			_damage_traffic(tc, 1, "CHAIN KO")
			_damage_traffic(other, 1, "CHAIN KO")
			return

# Cars brake for the car ahead instead of driving through it.
func _follow_traffic(tc: Dictionary, delta: float) -> void:
	for other in traffic:
		if is_same(other, tc) or bool(other["wrecked"]):
			continue
		var gap := float(tc["y"]) - float(other["y"]) - (float(tc["h"]) + float(other["h"])) * 0.5
		if gap > -30.0 and gap < 46.0 and absf(float(tc["x"]) - float(other["x"])) < 34.0 and float(tc["spd"]) > float(other["spd"]) - 6.0:
			tc["spd"] = lerpf(float(tc["spd"]), float(other["spd"]) - 6.0, minf(1.0, 9.0 * delta))
			tc["brake_flash"] = maxf(float(tc["brake_flash"]), 0.15)

# ─── SOLID CARS ───────────────────────────────────────────────────────────────
# Hits decide who gets hurt. This decides where the cars end up: never inside each other.
# It runs last in every step. Cars the other player owns are never moved from here.

const SOLID := 0.45 # share of both cars' size, the same as the hit check, so touching still counts

func _separate(delta: float) -> void:
	var boss_on := bool(boss.get("active", false))
	for pass_i in 4:
		var touched := false
		for i in traffic.size():
			var a: Dictionary = traffic[i]
			for j in i:
				touched = _part_traffic(a, traffic[j], delta) or touched
			if boss_on:
				touched = _part_from_boss(a, delta) or touched
			touched = _part_from_player(a, delta) or touched
		if boss_on:
			touched = _part_boss() or touched
		if not touched:
			return

# Bodies may sink into each other a little, but a long truck no more than a small car.
func _bumper(both: float) -> float:
	return maxf(both * SOLID, both * 0.5 - 7.0)

func _side_of(x: float, from_x: float) -> float:
	if absf(x - from_x) > 0.5:
		return signf(x - from_x)
	return 1.0 if from_x < W * 0.5 else -1.0

func _road_clamp(x: float, w: float) -> float:
	return clampf(x, ROAD_LEFT + w * 0.45, ROAD_RIGHT - w * 0.45)

# A wreck rides on the bumper that hit it and slides off sideways.
func _bulldoze(wreck: Dictionary, x: float, y: float, hw: float, hh: float, delta: float) -> void:
	var side := _side_of(float(wreck["x"]), x)
	var px := hw - absf(float(wreck["x"]) - x)
	var py := hh - absf(float(wreck["y"]) - y)
	if px < 8.0:
		wreck["x"] = x + side * hw
	else:
		wreck["y"] = float(wreck["y"]) + (py if float(wreck["y"]) > y else -py)
		wreck["x"] = float(wreck["x"]) + side * minf(px, 420.0 * delta)
	wreck["vx"] = side * maxf(absf(float(wreck["vx"])), 260.0)

func _part_from_player(tc: Dictionary, delta: float) -> bool:
	var hw := (PLAYER_W + float(tc["w"])) * SOLID
	var hh := _bumper(PLAYER_H + float(tc["h"]))
	var px := hw - absf(float(tc["x"]) - player_x)
	var py := hh - absf(float(tc["y"]) - player_y)
	if px <= 0.01 or py <= 0.01:
		return false
	if bool(tc["wrecked"]):
		_bulldoze(tc, player_x, player_y, hw, hh, delta)
		return true
	var side := _side_of(float(tc["x"]), player_x)
	var lo := left_limit()
	var hi := ROAD_RIGHT - PLAYER_W * 0.5 - 4.0
	if bool(tc.get("mirror", false)):
		player_x = clampf(player_x - side * minf(px, 420.0 * delta), lo, hi)
		return false
	if px < py:
		tc["x"] = _road_clamp(float(tc["x"]) + side * px * 0.5, float(tc["w"]))
		player_x = clampf(float(tc["x"]) - side * hw, lo, hi)
		tc["x"] = player_x + side * hw
		if absf(float(tc["target_x"]) - player_x) < hw:
			tc["target_x"] = _road_clamp(player_x + side * (hw + 3.0), float(tc["w"]))
		if float(tc["x"]) == _road_clamp(float(tc["x"]), float(tc["w"])):
			return true
		tc["x"] = _road_clamp(float(tc["x"]), float(tc["w"])) # squeezed against the rail: slip past lengthways
	var shared := speed * 0.55 + float(tc["spd"]) * 0.45
	if float(tc["y"]) < player_y:
		tc["y"] = player_y - hh
		if speed > float(tc["spd"]):
			speed = maxf(74.0, minf(speed, shared))
			tc["spd"] = maxf(float(tc["spd"]), shared + 6.0)
	else:
		tc["y"] = player_y + hh
		tc["spd"] = minf(float(tc["spd"]), speed - 6.0)
	return true

# The boss is stronger than traffic: cars in its way are shoved aside.
func _part_from_boss(tc: Dictionary, delta: float) -> bool:
	var lead := boss
	var hw := (float(lead["w"]) + float(tc["w"])) * SOLID
	var hh := _bumper(float(lead["h"]) + float(tc["h"]))
	var lx := float(lead["x"])
	var ly := float(lead["y"])
	var px := hw - absf(float(tc["x"]) - lx)
	var py := hh - absf(float(tc["y"]) - ly)
	if px <= 0.01 or py <= 0.01:
		return false
	if bool(tc["wrecked"]):
		_bulldoze(tc, lx, ly, hw, hh, delta)
		return true
	var side := _side_of(float(tc["x"]), lx)
	if lx + side * hw != _road_clamp(lx + side * hw, float(tc["w"])):
		side = -side # no room there
		px = hw + absf(float(tc["x"]) - lx)
	tc["target_x"] = _road_clamp(lx + side * (hw + 6.0), float(tc["w"]))
	if px < py:
		tc["x"] = lx + side * hw
	else:
		tc["y"] = ly + (hh if float(tc["y"]) > ly else -hh)
		tc["x"] = float(tc["x"]) + side * minf(px, 300.0 * delta)
	return true

func _part_boss() -> bool:
	var hw := (PLAYER_W + float(boss["w"])) * SOLID
	var hh := _bumper(PLAYER_H + float(boss["h"]))
	var px := hw - absf(float(boss["x"]) - player_x)
	var py := hh - absf(float(boss["y"]) - player_y)
	if px <= 0.01 or py <= 0.01:
		return false
	var side := _side_of(float(boss["x"]), player_x)
	if px < py:
		boss["x"] = _road_clamp(float(boss["x"]) + side * px * 0.5, float(boss["w"]))
		player_x = clampf(float(boss["x"]) - side * hw, left_limit(), ROAD_RIGHT - PLAYER_W * 0.5 - 4.0)
		boss["x"] = player_x + side * hw
		if float(boss["x"]) == _road_clamp(float(boss["x"]), float(boss["w"])):
			return true
		boss["x"] = _road_clamp(float(boss["x"]), float(boss["w"]))
	boss["y"] = player_y + (hh if float(boss["y"]) > player_y else -hh)
	return true

func _part_traffic(a: Dictionary, b: Dictionary, delta: float) -> bool:
	var hw := (float(a["w"]) + float(b["w"])) * SOLID
	var hh := _bumper(float(a["h"]) + float(b["h"]))
	var px := hw - absf(float(a["x"]) - float(b["x"]))
	var py := hh - absf(float(a["y"]) - float(b["y"]))
	if px <= 0.01 or py <= 0.01:
		return false
	if bool(a["wrecked"]) or bool(b["wrecked"]):
		var w := a if bool(a["wrecked"]) else b
		var o := b if bool(a["wrecked"]) else a
		_bulldoze(w, float(o["x"]), float(o["y"]), hw, hh, delta)
		return true
	var a_fixed := bool(a.get("mirror", false))
	var b_fixed := bool(b.get("mirror", false))
	if a_fixed and b_fixed:
		return false
	var side := _side_of(float(a["x"]), float(b["x"]))
	if px < py:
		var share := 0.0 if a_fixed else (1.0 if b_fixed else 0.5)
		a["x"] = _road_clamp(float(a["x"]) + side * px * share, float(a["w"]))
		if not b_fixed:
			b["x"] = _road_clamp(float(a["x"]) - side * hw, float(b["w"]))
		if not a_fixed:
			a["x"] = _road_clamp(float(b["x"]) + side * hw, float(a["w"]))
			if absf(float(a["target_x"]) - float(b["x"])) < hw:
				a["target_x"] = _road_clamp(float(b["x"]) + side * (hw + 2.0), float(a["w"]))
		if not b_fixed and absf(float(b["target_x"]) - float(a["x"])) < hw:
			b["target_x"] = _road_clamp(float(a["x"]) - side * (hw + 2.0), float(b["w"]))
		return true
	var rear := a if float(a["y"]) >= float(b["y"]) else b
	var front := b if is_same(rear, a) else a
	if bool(rear.get("mirror", false)):
		front["y"] = float(rear["y"]) - hh
		front["spd"] = maxf(float(front["spd"]), float(rear["spd"]) + 4.0)
	else:
		rear["y"] = float(front["y"]) + hh
		rear["spd"] = minf(float(rear["spd"]), float(front["spd"]) - 4.0)
	return true

# While you are wrecked or rolling over the line, traffic steers around you.
func _pass_by(tc: Dictionary, delta: float) -> void:
	tc["y"] = float(tc["y"]) + (speed - float(tc["spd"])) * PX_SPEED * delta
	if bool(tc["wrecked"]) or bool(tc.get("mirror", false)):
		return
	var hw := (PLAYER_W + float(tc["w"])) * 0.5 + 6.0
	if float(tc["y"]) > player_y and float(tc["y"]) < player_y + 420.0 and absf(float(tc["target_x"]) - player_x) < hw:
		tc["target_x"] = _road_clamp(player_x + (hw if player_x < W * 0.5 else -hw), float(tc["w"]))
	tc["x"] = lerpf(float(tc["x"]), float(tc["target_x"]), minf(1.0, 5.0 * delta))

func _damage_traffic(tc: Dictionary, dmg: int, reason: String) -> void:
	if bool(tc["wrecked"]) or GameData.spared(tc):
		return
	duel.claim(tc)
	tc["hp"] = int(tc["hp"]) - dmg
	if int(tc["hp"]) > 0:
		shake = maxf(shake, 8.0)
		_emit_sparks(float(tc["x"]), float(tc["y"]), 12, Color("#fde047"))
		sfx.play_shunt()
		return
	_trigger_takedown(tc, reason)

func _trigger_takedown(tc: Dictionary, reason: String) -> void:
	if bool(tc["wrecked"]):
		return
	tc["wrecked"] = true
	takedowns += 1
	fill_rage(22.0)
	takedown_streak += 1
	takedown_streak_timer = 6.0
	var is_heavy := bool(tc.get("heavy", false))
	var is_hot := bool(tc.get("hothead", false))
	var base_pts := 500 if (is_heavy or is_hot) else 250
	var pts := base_pts * takedown_streak
	score += pts
	boost = minf(100.0, boost + (60.0 if (is_heavy or is_hot) else 45.0))
	energy = minf(100.0, energy + 8.0)
	hitstop_timer = 0.085
	shake = 13.0
	_emit_sparks(float(tc["x"]), float(tc["y"]), 22, Color("#fde047"))
	_emit_smoke(float(tc["x"]), float(tc["y"]), 4, 12.0)
	_shed_parts(float(tc["x"]), float(tc["y"]), tc["color"], 7 if is_heavy else 5)
	tc["burning"] = is_heavy or is_hot
	sfx.play_takedown()
	Input.vibrate_handheld(110)
	takedown_banner_text = reason
	takedown_banner_sub = "+%d" % pts
	takedown_banner_timer = 1.1

func _emit_sparks(x: float, y: float, count: int, col: Color) -> void:
	for _i in count:
		var ang := fx_rng.randf_range(0.0, TAU)
		var spd := fx_rng.randf_range(110.0, 310.0)
		sparks.append({
			"x": x,
			"y": y,
			"vx": cos(ang) * spd,
			"vy": sin(ang) * spd,
			"size": fx_rng.randf_range(2.2, 5.0),
			"streak": fx_rng.randf() < 0.62,
			"life": fx_rng.randf_range(0.16, 0.36),
			"max_life": 0.36,
			"col": col,
		})

# Real pieces fly off, tumble, and stay on the road until you have passed them.
func _shed_parts(x: float, y: float, paint: Color, count: int) -> void:
	for i in count:
		if parts.size() >= 48:
			parts.remove_at(0)
		var away := Vector2.from_angle(fx_rng.randf_range(0.0, TAU)) * fx_rng.randf_range(60.0, 210.0)
		parts.append({"x": x, "y": y, "vx": away.x, "vy": away.y, "rot": fx_rng.randf_range(0.0, TAU), "spin": fx_rng.randf_range(-13.0, 13.0),
			"kind": (i + fx_rng.randi_range(0, 1)) % 4, "col": paint.darkened(0.12)})

func _scatter_debris(hz: Dictionary) -> void:
	_shed_parts(float(hz["x"]), float(hz["y"]), Color("#8b96a8"), 4)
	_emit_sparks(float(hz["x"]), float(hz["y"]), 7, Color("#fbbf24"))
	sfx.play_pothole()

func _emit_smoke(x: float, y: float, count: int, radius: float) -> void:
	for _i in count:
		smoke_puffs.append({
			"x": x + fx_rng.randf_range(-4.0, 4.0),
			"y": y + fx_rng.randf_range(-4.0, 4.0),
			"vx": fx_rng.randf_range(-24.0, 24.0),
			"vy": fx_rng.randf_range(-55.0, -20.0),
			"r": radius * fx_rng.randf_range(0.75, 1.25),
			"life": 0.65,
			"max_life": 0.65,
		})

func _add_popup(x: float, y: float, text: String, col: Color, bubble: bool) -> void:
	popups.append({
		"x": clampf(x, 60.0, W - 60.0),
		"y": y,
		"text": text,
		"col": col,
		"bubble": bubble,
		"life": 0.95 if bubble else 0.65,
		"max_life": 0.95 if bubble else 0.65,
	})

func _update_fx(delta: float, px_per_sec: float) -> void:
	flash = maxf(0.0, flash - delta * 2.2)
	for i in range(sparks.size() - 1, -1, -1):
		var sp: Dictionary = sparks[i]
		sp["x"] = float(sp["x"]) + float(sp["vx"]) * delta
		sp["y"] = float(sp["y"]) + float(sp["vy"]) * delta
		sp["life"] = float(sp["life"]) - delta
		if float(sp["life"]) <= 0.0:
			sparks.remove_at(i)

	for i in range(smoke_puffs.size() - 1, -1, -1):
		var sm: Dictionary = smoke_puffs[i]
		sm["x"] = float(sm["x"]) + float(sm["vx"]) * delta
		sm["y"] = float(sm["y"]) + (float(sm["vy"]) + px_per_sec * 0.35) * delta
		sm["r"] = float(sm["r"]) + 14.0 * delta
		sm["life"] = float(sm["life"]) - delta
		if float(sm["life"]) <= 0.0:
			smoke_puffs.remove_at(i)

	for i in range(popups.size() - 1, -1, -1):
		var pp: Dictionary = popups[i]
		pp["y"] = float(pp["y"]) - (28.0 if pp["bubble"] else 44.0) * delta
		pp["life"] = float(pp["life"]) - delta
		if float(pp["life"]) <= 0.0:
			popups.remove_at(i)

	var wb := _world_bounds()
	var scroll_dy := px_per_sec * delta
	for i in range(parts.size() - 1, -1, -1):
		var bit: Dictionary = parts[i]
		var slow := maxf(0.0, 1.0 - 2.6 * delta)
		bit["x"] = float(bit["x"]) + float(bit["vx"]) * delta
		bit["y"] = float(bit["y"]) + float(bit["vy"]) * delta + scroll_dy
		bit["rot"] = float(bit["rot"]) + float(bit["spin"]) * delta
		for k: String in ["vx", "vy", "spin"]:
			bit[k] = float(bit[k]) * slow
		if float(bit["y"]) > wb.end.y + 60.0:
			parts.remove_at(i)
	for i in range(skid_marks.size() - 1, -1, -1):
		var sk: Dictionary = skid_marks[i]
		sk["y"] = float(sk["y"]) + scroll_dy
		sk["life"] = float(sk["life"]) - delta
		if float(sk["life"]) <= 0.0 or float(sk["y"]) > wb.end.y + 80.0:
			skid_marks.remove_at(i)

# ─── RENDERING ────────────────────────────────────────────────────────────────

func _draw() -> void:
	tap_buttons.clear()
	if state == State.SCENE:
		_set_ui_transform()
		scenes.draw()
		return
	var pal := _pal()
	var sx := fx_rng.randf_range(-shake, shake) if shake > 0.2 else 0.0
	var sy := fx_rng.randf_range(-shake, shake) if shake > 0.2 else 0.0
	shake_offset = Vector2(sx, sy)

	_set_world_transform()
	signs.fresh_picture()
	_draw_environment(pal)
	signs.draw()
	_draw_emergency_scenes()
	_off_bend()
	_draw_skid_marks()
	_draw_hazards()
	_off_bend()
	_draw_parts()
	_off_bend()
	robots.draw_ground()
	eras.draw_ground()
	guests.draw_ground()
	_off_bend()
	folk.draw()
	herd.draw()
	surprise.draw_ground()
	villains.draw_ground()
	_off_bend()
	_draw_pickups()
	_off_bend()
	_draw_traffic()
	_off_bend()
	_draw_boss()
	_off_bend()
	duel.draw_rival()
	_off_bend()
	var racing := state != State.TITLE and state != State.LOBBY and state != State.MAP
	if racing:
		sprint.draw()
		_draw_player()
		_off_bend()
		robots.draw_air()
		guests.draw_air()
		surprise.draw_air()
		duel.draw_missiles()
		_off_bend()
	scenery.draw_over(pal, _world_bounds())
	signs.draw_plane()
	_draw_finish_banner()
	passage.draw()
	_off_bend()
	_draw_smoke()
	_draw_streetlight_glows()
	_draw_gulls()
	_draw_sparks()
	_draw_popups()

	_set_ui_transform()
	if flash > 0.0:
		draw_rect(_full_rect(), Color(CREAM, flash))
	_draw_rain()
	passage.draw_dust()
	_draw_speed_lines()
	_draw_damage_vignette()
	_draw_telegraphs()
	if racing:
		_draw_top_bar_hud()
		_draw_nitro()
		if state == State.PLAYING:
			robots.draw_button()
			duel.draw_warning()
			sprint.draw_lights()
	_draw_story()
	_draw_takedown_banner()
	_draw_first_race_hint()

	if state == State.BOSS_INTRO:
		_draw_boss_intro_modal()
	elif state == State.TITLE:
		_draw_title_overlay(pal)
		if intro > 0.0:
			_draw_intro()
	elif state == State.LOBBY:
		duel.draw_lobby()
	elif state == State.MAP:
		_draw_map()
	elif state == State.PAUSED:
		_draw_pause_overlay(pal)
	elif state == State.COUNTDOWN:
		_draw_countdown()
	elif (state == State.WIN and finish_roll <= 0.0) or state == State.EMPTY:
		_draw_result_overlay()
	if sound_panel:
		_draw_sound_panel()
	elif gift.open:
		gift.draw_panel()
	elif account != null and account.open:
		account.draw_panel()

func _draw_environment(pal: Dictionary) -> void:
	var wb := _world_bounds()
	var x_left := wb.position.x
	var x_right := wb.end.x
	var y_top := wb.position.y
	var y_bot := wb.end.y
	var span_h := y_bot - y_top

	draw_rect(Rect2(x_left, y_top, ROAD_LEFT + 60.0 - x_left, span_h), pal["sand"])
	var dune_step := 44.0
	var dune_poly := PackedVector2Array([Vector2(x_left, y_top)])
	var dune_from := y_top - dune_step + fposmod(coast_phase - y_top, dune_step) # the corners travel with the road
	for yi in int(span_h / dune_step) + 4:
		var wy := dune_from + float(yi) * dune_step
		var dx := ROAD_LEFT - 46.0 + sin((wy - coast_phase) * 0.0075) * 18.0
		dune_poly.append(Vector2(dx + bend_at(wy), wy))
	dune_poly.append(Vector2(x_left, y_bot))
	draw_colored_polygon(dune_poly, pal["sand_dune"])
	scenery.draw_left(pal, wb)
	strip(ROAD_LEFT - 10.0, 12.0, pal["sand_wet"], wb)

	draw_rect(Rect2(ROAD_RIGHT - 60.0, y_top, x_right - ROAD_RIGHT + 60.0, span_h), pal["ocean_deep"])
	var shore_step := 34.0
	var n_steps := int(span_h / shore_step) + 4
	var shore_from := y_top - shore_step + fposmod(coast_phase - y_top, shore_step)

	var azure_poly := PackedVector2Array([Vector2(ROAD_RIGHT - 100.0, y_top)])
	var mid_poly := PackedVector2Array([Vector2(ROAD_RIGHT - 100.0, y_top)])
	var shallow_poly := PackedVector2Array([Vector2(ROAD_RIGHT - 100.0, y_top)])
	var wet_poly := PackedVector2Array([Vector2(ROAD_RIGHT - 100.0, y_top)])
	var dry_poly := PackedVector2Array([Vector2(ROAD_RIGHT - 100.0, y_top)])
	var foam_outer := PackedVector2Array()
	var foam_inner := PackedVector2Array()
	var rough := float(pal.get("rough", 1.0)) # each level has its own sea
	var inland: float = passage.inland()
	var far := inland * (x_right - ROAD_RIGHT + 190.0) # the sea falls back

	for s_i in n_steps:
		var wy := shore_from + float(s_i) * shore_step
		var world_y := wy - coast_phase
		var cove := sin(world_y * 0.0065) * 13.0 + cos(world_y * 0.015) * 5.0
		# waves belong to the water, so they pass by with the coast, and the whole edge washes in and out
		var swell := (sin(world_y * 0.021 + wave_time * 1.7) * 4.6 + cos(world_y * 0.043 - wave_time * 1.2) * 2.4 + sin(wave_time * 1.05 + world_y * 0.003) * 6.0) * rough

		var dry_x := ROAD_RIGHT + 18.0 + cove * 0.7 + bend_at(wy) + far
		var wet_x := dry_x + 11.0 + swell * 0.35
		var sh_x := wet_x + 24.0 + swell
		var mid_x := sh_x + 30.0 + cove * 0.4
		var az_x := mid_x + 48.0

		dry_poly.append(Vector2(dry_x, wy))
		wet_poly.append(Vector2(wet_x, wy))
		shallow_poly.append(Vector2(sh_x, wy))
		mid_poly.append(Vector2(mid_x, wy))
		azure_poly.append(Vector2(az_x, wy))
		foam_inner.append(Vector2(wet_x + 2.0 + swell * 0.5, wy))
		foam_outer.append(Vector2(sh_x - 2.0 + swell * 0.4, wy))

	var last_y := shore_from + float(n_steps - 1) * shore_step
	azure_poly.append(Vector2(ROAD_RIGHT - 100.0, last_y))
	mid_poly.append(Vector2(ROAD_RIGHT - 100.0, last_y))
	shallow_poly.append(Vector2(ROAD_RIGHT - 100.0, last_y))
	wet_poly.append(Vector2(ROAD_RIGHT - 100.0, last_y))
	dry_poly.append(Vector2(ROAD_RIGHT - 100.0, last_y))

	draw_colored_polygon(azure_poly, pal["ocean_azure"])
	draw_colored_polygon(mid_poly, pal["ocean_mid"])
	draw_colored_polygon(shallow_poly, pal["water_shallow"])
	# Wave crests roll in from the deep and break near the beach
	for w_i in 4:
		var way := fposmod(wave_time * 0.11 * rough + float(w_i) * 0.25, 1.0)
		var crest := Color(pal["foam"], sin(way * PI) * 0.55)
		for i in range(foam_outer.size() - 1):
			var at_y := foam_outer[i].y - coast_phase
			if sin(at_y * 0.012 + float(w_i) * 2.3) < -0.15:
				continue
			var a := lerpf(150.0, 6.0, way) + sin(at_y * 0.02 + float(w_i)) * 7.0
			var b := lerpf(150.0, 6.0, way) + sin((at_y + shore_step) * 0.02 + float(w_i)) * 7.0
			draw_line(foam_outer[i] + Vector2(a, 0.0), foam_outer[i + 1] + Vector2(b, 0.0), crest, 1.5 + 2.0 * way)
	draw_colored_polygon(wet_poly, pal["sand_wet"])
	draw_colored_polygon(dry_poly, pal["sand"])

	for i in range(foam_inner.size() - 1):
		draw_line(foam_inner[i], foam_inner[i + 1], pal["foam"], 3.8)
		if i % 2 == 0:
			draw_line(foam_outer[i], foam_outer[i + 1], Color(pal["foam"], 0.52), 2.2)

	var glint_span := int(maxf(120.0, x_right - ROAD_RIGHT - 90.0))
	for s_i in (16 + int(_ox() / 12.0) if inland < 0.98 else 0):
		var sy := fmod(float(s_i) * 149.0 + coast_phase, span_h) + y_top
		var sx := ROAD_RIGHT + 66.0 + float((s_i * 131) % glint_span) + sin(wave_time * 1.3 + float(s_i)) * 7.0 + bend_at(sy) + far
		var sw := 9.0 + float((s_i * 11) % 14)
		draw_line(Vector2(sx, sy), Vector2(sx + sw, sy), Color(pal["foam"], 0.48), 2.0)

	scenery.draw_right(pal, wb)
	if not scenery.land(pal) in ["grid", "savanna", "tunnel", "avenue", "square"] and eras.here == "" and inland <= 0.0:
		_draw_boats(pal, y_top, span_h)

	strip(ROAD_LEFT, ROAD_W, pal["road"], wb)
	strip(ROAD_LEFT, 6.0, pal["road_shoulder"], wb)
	strip(ROAD_RIGHT - 6.0, 6.0, pal["road_shoulder"], wb)
	strip(ROAD_LEFT + 5.0, 2.0, Color(pal["lane"], 0.72), wb)
	strip(ROAD_RIGHT - 7.0, 2.0, Color(pal["lane"], 0.72), wb)

	var lane_w := ROAD_W / 4.0
	for lane in range(1, 4):
		var lx := ROAD_LEFT + float(lane) * lane_w
		for y_idx in range(int(y_top / 96.0) - 1, int(y_bot / 96.0) + 2):
			var ly := float(y_idx) * 96.0 + scroll_offset
			var lcol: Color = pal["lane"]
			if lane == 2 and _is_dark():
				lcol = Color("#f59e0b")
			draw_line(Vector2(lx + bend_at(ly), ly), Vector2(lx + bend_at(ly + 40.0), ly + 40.0), Color(lcol, 0.82), 4.0)

	var remaining: float = stage_len - distance
	if remaining < 420.0 and state != State.TITLE:
		var fy := _finish_y()
		_on_bend(fy)
		var sq := 20.0
		var cols := int(ROAD_W / sq) + 1
		for r in 2:
			for c in cols:
				var col := Color.WHITE if (r + c) % 2 == 0 else Color("#0f172a")
				draw_rect(Rect2(ROAD_LEFT + float(c) * sq, fy + float(r) * sq, sq, sq), col)

	_off_bend()
	for item in roadside_items:
		var iy := float(item["y"])
		if iy < y_top - 60.0 or iy > y_bot + 60.0:
			continue
		_on_bend(iy)
		var sc := float(item["scale"])
		var ix := ROAD_LEFT - 14.0 - float(item["offset"])
		if bool(item.get("right", false)):
			ix = ROAD_RIGHT + 14.0 + minf(float(item["offset"]), 50.0 + _ox())
			if signs.near(iy):
				continue
		var kind := str(item["kind"])
		match kind:
			"palm", "palm_small":
				_draw_lush_palm(ix, iy, sc * (0.76 if kind == "palm_small" else 1.12), int(item["fronds"]), float(item["lean"]), float(item["rot"]), pal)
			"streetlight":
				if _is_dark():
					# Slim, subtle, understated scenic lamp post
					var base_x := ROAD_LEFT - 7.0
					draw_line(Vector2(base_x, iy), Vector2(ROAD_LEFT + 10.0, iy), Color(0.32, 0.38, 0.48, 0.85), 2.2)
					draw_circle(Vector2(base_x, iy), 2.6, Color("#334155"))
					draw_circle(Vector2(ROAD_LEFT + 11.0, iy), 2.0, Color(1.0, 0.92, 0.72, 0.9))
			"bush":
				draw_circle(Vector2(ix + 4.0, iy + 4.0), 10.5 * sc, Color(0, 0, 0, 0.16))
				draw_circle(Vector2(ix, iy), 9.5 * sc, pal["palm_dark"])
				draw_circle(Vector2(ix - 6.0 * sc, iy + 2.5), 7.0 * sc, pal["palm_leaf"])
				draw_circle(Vector2(ix + 5.5 * sc, iy + 2.0), 6.5 * sc, pal["palm_leaf"])
				draw_circle(Vector2(ix - 1.0 * sc, iy - 2.5 * sc), 5.2 * sc, pal["palm_leaf"].lightened(0.16))
			"rock":
				draw_circle(Vector2(ix + 2.5, iy + 3.0), 8.0 * sc, Color(0, 0, 0, 0.14))
				draw_circle(Vector2(ix, iy), 7.5 * sc, Color("#78716c"))
				draw_circle(Vector2(ix - 2.0 * sc, iy - 1.5 * sc), 4.5 * sc, Color("#a8a29e"))
			"umbrella":
				var ucol: Color = item["color"]
				draw_circle(Vector2(ix + 4.0, iy + 4.5), 12.5 * sc, Color(0, 0, 0, 0.18))
				draw_circle(Vector2(ix, iy), 12.0 * sc, ucol)
				draw_arc(Vector2(ix, iy), 12.0 * sc, 0.0, PI * 0.5, 6, Color.WHITE, 3.0 * sc)
				draw_arc(Vector2(ix, iy), 12.0 * sc, PI, PI * 1.5, 6, Color.WHITE, 3.0 * sc)
				draw_circle(Vector2(ix, iy), 2.5 * sc, Color.WHITE)
			_:
				scenery.draw_prop(kind, Vector2(ix, iy), sc, item, pal)
	_off_bend()

func _finish_y() -> float:
	return player_y - (stage_len - distance - roll_dist) * PX_PER_M

# A banner over the road, one poles-width past the painted line. Cars pass underneath.
func _draw_finish_banner() -> void:
	if state == State.TITLE or state == State.MAP or state == State.LOBBY:
		return
	if stage_len - distance <= 420.0:
		_draw_gate(_finish_y() - 46.0)
	if is_finite(gate_y):
		_draw_gate(gate_y - 46.0)

func _draw_gate(y: float) -> void:
	_on_bend(y)
	draw_rect(Rect2(ROAD_LEFT - 12.0, y + 26.0, ROAD_W + 24.0, 10.0), Color(0, 0, 0, 0.2))
	for x: float in [ROAD_LEFT - 12.0, ROAD_RIGHT + 12.0]:
		draw_circle(Vector2(x + 3.0, y + 18.0), 8.0, Color(0, 0, 0, 0.22))
		draw_circle(Vector2(x, y + 13.0), 7.5, Color("#e2e8f0"))
		draw_circle(Vector2(x, y + 13.0), 3.5, Color("#64748b"))
	draw_rect(Rect2(ROAD_LEFT - 12.0, y, ROAD_W + 24.0, 26.0), Color("#0f172a"))
	draw_rect(Rect2(ROAD_LEFT - 12.0, y, (ROAD_W + 24.0) * 0.5, 3.0), Color("#22d3ee"))
	draw_rect(Rect2(W * 0.5, y, (ROAD_W + 24.0) * 0.5, 3.0), Color("#f97316"))
	_say(Vector2(ROAD_LEFT, y + 21.0), "NEXT ROAD" if endless else "FINISH", HORIZONTAL_ALIGNMENT_CENTER, ROAD_W, 17, Color("#f8fafc"))

# One small sailboat now and then. Decoration only, placed from the scroll position.
func _draw_boats(pal: Dictionary, y_top: float, span_h: float) -> void:
	var gap := 2600.0
	var y := fmod(coast_phase * 0.97 + 1500.0, gap) + y_top - 60.0
	if y > y_top + span_h + 60.0:
		return
	var x := ROAD_RIGHT + 71.0 + _ox() * 0.45 + sin(wave_time * 0.5) * 2.0 + bend_at(y)
	var bob := sin(wave_time * 1.7) * 0.05
	var hull := PackedVector2Array()
	var sail := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -17), Vector2(5.5, -5), Vector2(5, 12), Vector2(-5, 12), Vector2(-5.5, -5)]:
		hull.append(Vector2(x, y) + p.rotated(bob))
	for p: Vector2 in [Vector2(0, -11), Vector2(11, 5), Vector2(0, 8)]:
		sail.append(Vector2(x, y) + p.rotated(bob))
	draw_line(Vector2(x - 4.0, y + 15.0), Vector2(x - 9.0, y + 34.0), Color(pal["foam"], 0.5), 2.0)
	draw_line(Vector2(x + 4.0, y + 15.0), Vector2(x + 9.0, y + 34.0), Color(pal["foam"], 0.5), 2.0)
	draw_colored_polygon(hull, Color("#9a5b34"))
	draw_colored_polygon(sail, Color("#fffaf0"))

# Three gulls gliding along the beach, away from the road so they never hide anything.
func _draw_gulls() -> void:
	if _is_dark() or scenery.land(_style()) in ["grid", "tunnel"] or eras.here != "" or passage.inland() > 0.0:
		return
	var wb := _world_bounds()
	var y := fmod(coast_phase * 0.6 + 900.0, 3100.0) + wb.position.y - 80.0
	if y > wb.end.y + 80.0:
		return
	for i in 3:
		var p := Vector2(ROAD_LEFT - 56.0 + sin(wave_time * 0.4) * 8.0 + float(i - 1) * 17.0, y + absf(float(i - 1)) * 18.0)
		var flap := sin(wave_time * 5.0 + float(i) * 1.3) * 2.6
		draw_line(p + Vector2(-7, 13.0), p + Vector2(9, 13.0), Color(0, 0, 0, 0.1), 3.0)
		draw_polyline(PackedVector2Array([p + Vector2(-9, 3.0 - flap), p + Vector2(-4, -1), p, p + Vector2(4, -1), p + Vector2(9, 3.0 - flap)]), Color.WHITE, 2.4)

func _draw_lush_palm(ix: float, iy: float, sc: float, fronds: int, lean: float, base_rot: float, pal: Dictionary) -> void:
	var p0 := Vector2(ix, iy + 10.0 * sc)
	var p1 := Vector2(ix + lean * 0.28, iy - 3.0 * sc)
	var p2 := Vector2(ix + lean * 0.68, iy - 17.0 * sc)
	draw_circle(Vector2(p2.x + 9.0 * sc, iy + 6.0 * sc), 18.0 * sc, Color(0, 0, 0, 0.17))
	draw_line(p0, p1, pal["palm_trunk"].darkened(0.18), 6.6 * sc)
	draw_line(p1, p2, pal["palm_trunk"], 5.0 * sc)
	draw_circle(p2, 9.0 * sc, pal["palm_dark"])
	draw_circle(p2 + Vector2(-2.2 * sc, 2.5 * sc), 2.4 * sc, Color("#5c3a21"))
	draw_circle(p2 + Vector2(2.2 * sc, 2.2 * sc), 2.3 * sc, Color("#6b4423"))
	var rot := base_rot + sin(wave_time * 0.9 + iy * 0.01) * 0.006
	for k in fronds:
		var ang := rot + float(k) * (TAU / float(fronds))
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x)
		var tip := p2 + dir * 23.0 * sc + Vector2(cos(ang + 0.22), sin(ang + 0.22)) * 4.0 * sc
		var leaf := PackedVector2Array([
			p2,
			p2 + dir * 10.0 * sc + perp * 4.6 * sc,
			tip,
			p2 + dir * 10.0 * sc - perp * 3.4 * sc,
		])
		draw_colored_polygon(leaf, pal["palm_leaf"] if k % 2 == 0 else pal["palm_leaf"].lightened(0.1))
		draw_line(p2, tip, pal["palm_dark"], 1.4 * sc)
	draw_circle(p2, 3.6 * sc, pal["palm_leaf"].lightened(0.14))

func _draw_emergency_scenes() -> void:
	var strobe_red := sin(wave_time * 18.0) > 0.0
	for es in emergency_scenes:
		var ey := float(es["y"])
		_on_bend(ey)
		for c_i in 3:
			var cy := ey - 48.0 + float(c_i) * 46.0
			draw_circle(Vector2(ROAD_LEFT - 12.0, cy), 4.0, Color("#f97316"))
			draw_circle(Vector2(ROAD_LEFT - 12.0, cy), 1.6, Color.WHITE)

		_draw_car_shape(ROAD_LEFT - 44.0, ey - 26.0, 32.0, 58.0, Color(es["crash_col"]).darkened(0.25), Color("#1e293b"), -0.42, false, false, "sedan")
		if strobe_red:
			draw_circle(Vector2(ROAD_LEFT - 34.0, ey - 48.0), 3.5, Color("#f59e0b"))

		if bool(es["is_ambulance"]):
			_draw_car_shape(ROAD_LEFT - 38.0, ey + 42.0, 38.0, 72.0, Color("#f8fafc"), Color("#ef4444"), 0.16, false, false, "van")
			draw_rect(Rect2(ROAD_LEFT - 41.0, ey + 38.0, 6.0, 16.0), Color("#dc2626"))
			draw_rect(Rect2(ROAD_LEFT - 46.0, ey + 43.0, 16.0, 6.0), Color("#dc2626"))
		else:
			_draw_car_shape(ROAD_LEFT - 38.0, ey + 40.0, 34.0, 64.0, Color("#0f172a"), Color("#f8fafc"), 0.18, false, false, "sedan")
		var s_col := Color(0.95, 0.15, 0.2, 0.36) if strobe_red else Color(0.15, 0.55, 1.0, 0.36)
		draw_circle(Vector2(ROAD_LEFT - 38.0, ey + 32.0), 20.0, s_col)
		draw_rect(Rect2(ROAD_LEFT - 46.0, ey + 29.0, 8.0, 4.5), Color("#ef4444") if strobe_red else Color("#1e293b"))
		draw_rect(Rect2(ROAD_LEFT - 38.0, ey + 29.0, 8.0, 4.5), Color("#1e293b") if strobe_red else Color("#3b82f6"))

func _draw_streetlight_glows() -> void:
	# Subtle, scenic night ambiance — soft warm wash that lets the ocean & road breathe!
	if not _is_dark():
		return
	var wb := _world_bounds()
	for item in roadside_items:
		if str(item["kind"]) != "streetlight":
			continue
		var iy := float(item["y"])
		if iy < wb.position.y - 110.0 or iy > wb.end.y + 110.0:
			continue
		var lamp_pos := Vector2(ROAD_LEFT + 14.0 + bend_at(iy), iy)
		draw_circle(lamp_pos, 84.0, Color(1.0, 0.8, 0.42, 0.042))
		draw_circle(lamp_pos, 42.0, Color(1.0, 0.88, 0.58, 0.068))

func _draw_skid_marks() -> void:
	for sk in skid_marks:
		var a := clampf(float(sk["life"]) / 0.45, 0.0, 1.0)
		var col: Color = sk["col"]
		draw_rect(Rect2(float(sk["x"]) + bend_at(float(sk["y"])) - 2.5, float(sk["y"]) - 7.0, 5.0, 14.0), Color(col.r, col.g, col.b, col.a * a))

func _draw_hazards() -> void:
	for hz in hazards:
		var x := float(hz["x"])
		var y := float(hz["y"])
		_on_bend(y)
		var r := float(hz["r"])
		var kind := str(hz.get("kind", "oil"))
		if kind == "oil":
			draw_circle(Vector2(x - 4.0, y + 2.0), r * 0.85, Color("#090d14"))
			draw_circle(Vector2(x + 6.0, y - 3.0), r * 0.72, Color("#090d14"))
			draw_circle(Vector2(x, y), r * 0.78, Color("#111827"))
			draw_circle(Vector2(x - 4.0, y - 3.0), r * 0.35, Color(0.38, 0.28, 0.62, 0.55))
			draw_circle(Vector2(x + 4.0, y + 2.0), r * 0.22, Color(0.16, 0.65, 0.72, 0.45))
		elif kind == "fire":
			draw_circle(Vector2(x, y + 4.0), r, Color(0.05, 0.05, 0.07, 0.5))
			_draw_flames(Vector2(x, y + 9.0), r, float(hz.get("seed", 0.0)))
		elif kind == "debris": # a bumper, a wheel, a door and a bent panel
			var s := float(hz.get("seed", 0.0))
			_draw_part(Vector2(x, y + 10.0), s * 0.12 - 0.3, 2, Color("#b9c2d0"))
			_draw_part(Vector2(x - 13.0, y - 7.0), s, 0, Color("#b9c2d0"))
			_draw_part(Vector2(x + 9.0, y - 8.0), s * 0.7, 1, Color("#d9534a"))
			_draw_part(Vector2(x + 16.0, y + 9.0), s * 1.7, 3, Color("#8b96a8"))
		else:
			_draw_pothole(Vector2(x, y), r, float(hz.get("seed", 0.0)))

func _draw_parts() -> void:
	for bit in parts:
		_on_bend(float(bit["y"]))
		_draw_part(Vector2(float(bit["x"]), float(bit["y"])), float(bit["rot"]), int(bit["kind"]), bit["col"])

# 0 wheel, 1 door, 2 bumper, 3 torn panel
func _draw_part(at: Vector2, rot: float, kind: int, paint: Color) -> void:
	_set_world_transform(at, rot)
	match kind:
		0:
			draw_circle(Vector2(2.0, 3.0), 6.5, Color(0, 0, 0, 0.25))
			draw_circle(Vector2.ZERO, 6.5, Color("#10151f"))
			draw_circle(Vector2.ZERO, 3.2, Color("#aab4c2"))
			draw_circle(Vector2.ZERO, 1.2, Color("#10151f"))
		1:
			draw_rect(Rect2(-6.0, -8.0, 13.0, 19.0), Color(0, 0, 0, 0.22))
			draw_rect(Rect2(-7.0, -10.0, 13.0, 19.0), Color("#10151f"))
			draw_rect(Rect2(-5.5, -8.5, 10.0, 16.0), paint)
			draw_rect(Rect2(-4.0, -7.0, 7.0, 6.0), Color("#1e293b"))
		2:
			draw_polyline(PackedVector2Array([Vector2(-15.0, 3.5), Vector2(-10.0, -1.0), Vector2(10.0, 0.0), Vector2(15.0, 5.0)]), Color("#10151f"), 7.5)
			draw_polyline(PackedVector2Array([Vector2(-14.0, 2.5), Vector2(-10.0, -1.0), Vector2(10.0, 0.0), Vector2(14.0, 4.0)]), paint, 4.0)
		_:
			draw_colored_polygon(PackedVector2Array([Vector2(-8.0, -5.0), Vector2(3.0, -8.0), Vector2(9.0, -1.0), Vector2(4.0, 7.0), Vector2(-6.0, 5.0)]), Color("#10151f"))
			draw_colored_polygon(PackedVector2Array([Vector2(-6.0, -4.0), Vector2(2.5, -6.0), Vector2(6.5, -1.0), Vector2(3.0, 5.0), Vector2(-4.5, 3.5)]), paint)
	_set_world_transform()

# A worn, round hole: crumbled edge, sloping wall, dark bottom, a few cracks and crumbs.
func _draw_pothole(at: Vector2, r: float, s: float) -> void:
	var road: Color = _pal()["road"]
	var rings: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	for k in 28:
		var a := float(k) * TAU / 28.0
		var far := r * (0.94 + 0.08 * sin(a * 2.0 + s) + 0.05 * sin(a * 3.0 + s * 2.1) + 0.025 * sin(a * 7.0 + s))
		var p := Vector2(cos(a), sin(a) * 0.86) * far
		rings[0].append(at + p * 1.2)
		rings[1].append(at + p * 1.02)
		rings[2].append(at + p * 0.9 + Vector2(0.0, -0.8))
		rings[3].append(at + p * 0.66 + Vector2(0.0, -2.2))
	for i in 4:
		var a := s + float(i) * 1.7
		var out := Vector2(cos(a), sin(a) * 0.86)
		var bend := Vector2(-out.y, out.x) * (3.0 if i % 2 == 0 else -3.0)
		draw_polyline(PackedVector2Array([at + out * r, at + out * r * 1.28 + bend, at + out * r * 1.52]), road.darkened(0.42), 1.6)
	draw_colored_polygon(rings[0], road.darkened(0.16))
	draw_colored_polygon(rings[1], road.lightened(0.24))
	draw_colored_polygon(rings[2], road.darkened(0.5))
	draw_colored_polygon(rings[3], road.darkened(0.82))
	for i in 5:
		var a := s * 1.3 + float(i) * 1.26
		draw_circle(at + Vector2(cos(a), sin(a) * 0.86) * r * (1.16 + 0.07 * float(i % 3)), 1.2 + 0.4 * float(i % 2), road.lightened(0.3))

func _draw_pickups() -> void:
	for pk in pickups:
		var x := float(pk["x"])
		var y := float(pk["y"])
		_on_bend(y)
		var at := Vector2(x, y + sin(float(pk["pulse"]) * 0.8) * 2.5)
		var kind := str(pk.get("kind", "energy"))
		if kind == "view":
			draw_circle(Vector2(x + 9.0, y + 20.0), 17.0, Color(0, 0, 0, 0.22))
			robots.draw_drone(at, 1.25, false)
			continue
		draw_rect(Rect2(x - 15.0, y - 15.0, 40.0, 48.0), Color(0, 0, 0, 0.24))
		match kind:
			"repair":
				_draw_repair_pickup(at)
			"nitro":
				_draw_nitro_pickup(at)
			"weapon":
				_draw_weapon_pickup(at, str(pk.get("item", "missile")))
			_:
				_draw_energy_pickup(at, bool(pk["is_ev"]))

# All power-ups share one look: a dark outline, one bright colour, a small shadow, a gentle bob.
func _draw_energy_pickup(at: Vector2, is_ev: bool) -> void:
	if is_ev: # a battery, filling up
		draw_rect(Rect2(at + Vector2(-9.0, -30.0), Vector2(18.0, 9.0)), INK)
		draw_rect(Rect2(at + Vector2(-6.0, -27.0), Vector2(12.0, 5.0)), MIST)
		_pixel_box(Rect2(at + Vector2(-19.0, -24.0), Vector2(38.0, 50.0)), CREAM, INK, 3.0)
		var level_up := 0.55 + 0.45 * fposmod(wave_time * 0.8, 1.0)
		draw_rect(Rect2(at + Vector2(-13.0, 20.0 - 38.0 * level_up), Vector2(26.0, 38.0 * level_up)), Color("#5fd068"))
		_draw_bolt(at + Vector2(0.0, 1.0), 0.72, INK)
	else: # a jerrycan
		draw_line(at + Vector2(11.0, -20.0), at + Vector2(20.0, -31.0), INK, 9.0)
		draw_line(at + Vector2(11.0, -20.0), at + Vector2(19.0, -30.0), SUN, 4.0)
		draw_rect(Rect2(at + Vector2(-14.0, -29.0), Vector2(20.0, 12.0)), INK, false, 7.0)
		draw_rect(Rect2(at + Vector2(-14.0, -29.0), Vector2(20.0, 12.0)), MIST, false, 2.5)
		_pixel_box(Rect2(at + Vector2(-19.0, -22.0), Vector2(38.0, 48.0)), CORAL, INK, 3.0)
		draw_rect(Rect2(at + Vector2(-13.0, -17.0), Vector2(26.0, 3.0)), CORAL.lightened(0.3))
		for lean: float in [-1.0, 1.0]:
			draw_line(at + Vector2(-10.0 * lean, -9.0), at + Vector2(10.0 * lean, 17.0), CORAL.darkened(0.25), 4.0)
		var drop := PackedVector2Array([at + Vector2(0.0, -9.0), at + Vector2(8.0, 5.0), at + Vector2(5.0, 12.0), at + Vector2(-5.0, 12.0), at + Vector2(-8.0, 5.0)])
		draw_colored_polygon(drop, CREAM)

const BOLT: Array[Vector2] = [Vector2(5, -22), Vector2(-14, 4), Vector2(-2, 4), Vector2(-6, 22), Vector2(14, -5), Vector2(2, -5)]

func _draw_bolt(at: Vector2, sc: float, col: Color) -> void:
	var bolt := PackedVector2Array()
	for p: Vector2 in BOLT:
		bolt.append(at + p * sc)
	draw_colored_polygon(bolt, col)

func _draw_nitro_pickup(at: Vector2) -> void: # a bottle
	draw_rect(Rect2(at + Vector2(-8.0, -31.0), Vector2(16.0, 10.0)), INK)
	draw_rect(Rect2(at + Vector2(-5.0, -28.0), Vector2(10.0, 6.0)), CREAM)
	_pixel_box(Rect2(at + Vector2(-15.0, -23.0), Vector2(30.0, 50.0)), SUN, INK, 4.0)
	draw_rect(Rect2(at + Vector2(-9.0, -16.0), Vector2(4.0, 34.0)), SUN.lightened(0.5))
	_draw_bolt(at + Vector2(2.0, 3.0), 0.68, INK)

func _draw_repair_pickup(at: Vector2) -> void: # a toolbox
	draw_rect(Rect2(at + Vector2(-10.0, -23.0), Vector2(20.0, 12.0)), INK, false, 7.0)
	draw_rect(Rect2(at + Vector2(-10.0, -23.0), Vector2(20.0, 12.0)), MIST, false, 2.5)
	_pixel_box(Rect2(at + Vector2(-24.0, -15.0), Vector2(48.0, 36.0)), CREAM, INK, 3.0)
	draw_rect(Rect2(at + Vector2(-21.0, -5.0), Vector2(42.0, 3.0)), MIST)
	_draw_heart_shape(at.x, at.y + 6.0, 15.0, CORAL)

func _draw_weapon_pickup(at: Vector2, item: String) -> void: # a crate
	_pixel_box(Rect2(at + Vector2(-25.0, -25.0), Vector2(50.0, 50.0)), Color("#31457f"), INK, 3.0)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		draw_rect(Rect2(at + corner * 18.0 - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), SUN)
	robots.draw_icon(item, at, 0.8)

# Upgraded Night Headlamp Beams (soft 2-layer gradient wash — ONLY drawn at night!)
func _draw_night_headlamp_beams(cx: float, cy: float, cw: float, ch: float, rot: float, is_ev: bool, high_beam: bool) -> void:
	_set_world_transform(Vector2(cx, cy), rot)
	var hw := cw * 0.5
	var hh := ch * 0.5
	var len_outer := 96.0 if high_beam else 68.0
	var len_inner := 48.0 if high_beam else 34.0
	var col_outer := Color(0.75, 0.94, 1.0, 0.085) if is_ev else Color(1.0, 0.95, 0.78, 0.085)
	var col_inner := Color(0.85, 0.97, 1.0, 0.16) if is_ev else Color(1.0, 0.97, 0.84, 0.16)
	var sides: Array[float] = [-1.0, 1.0]
	for side in sides:
		var bx: float = side * (hw - 7.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx - 2.5, -hh),
			Vector2(bx + 2.5, -hh),
			Vector2(bx + 13.0 + side * 3.0, -hh - len_outer),
			Vector2(bx - 13.0 + side * 3.0, -hh - len_outer),
		]), col_outer)
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx - 2.0, -hh),
			Vector2(bx + 2.0, -hh),
			Vector2(bx + 6.5, -hh - len_inner),
			Vector2(bx - 6.5, -hh - len_inner),
		]), col_inner)
	_set_world_transform()

func _draw_traffic() -> void:
	var dark := _is_dark()
	for tc in traffic:
		var tx := float(tc["x"])
		var ty := float(tc["y"])
		_on_bend(ty)
		var tw := float(tc["w"])
		var th := float(tc["h"])
		var is_hot := bool(tc.get("hothead", false))
		var enraged := bool(tc.get("enraged", false))
		var is_car_ev := str(tc["team"]) == "EV"
		var bcol: Color = tc["color"]
		if bool(tc["wrecked"]):
			bcol = bcol.darkened(0.45)
		elif int(tc["hp"]) < int(tc["max_hp"]):
			bcol = bcol.darkened(0.14)

		# Night beams ONLY in dark mode! In daytime, Hothead shows bright glowing headlamp lenses (no road cone!)
		if dark and not bool(tc["wrecked"]):
			_draw_night_headlamp_beams(tx, ty, tw, th, float(tc["spin"]), is_car_ev, is_hot)

		if bool(tc["fsd"]) and not bool(tc["wrecked"]):
			var lidar_a := 0.22 + 0.1 * sin(wave_time * 10.0)
			draw_arc(Vector2(tx, ty - th * 0.5), 24.0, PI * 1.2, PI * 1.8, 12, Color(0.22, 0.85, 0.98, lidar_a), 2.4)

		var lights_lit := (dark or is_hot) and not bool(tc["wrecked"])
		var bright_day_hl := is_hot and (not enraged or sin(wave_time * 28.0) > -0.3)
		var braking_tc := float(tc.get("brake_flash", 0.0)) > 0.0 or enraged
		if not eras.draw_car(tc, bcol):
			_draw_car_shape(tx, ty, tw, th, bcol, tc["roof"], float(tc["spin"]), false, is_car_ev, str(tc.get("shape", "sedan")), false, lights_lit, braking_tc, bright_day_hl)

		if tc.has("cab") and not bool(tc["wrecked"]) and eras.here == "": # the lamp on a taxi's roof
			draw_rect(Rect2(tx - 8.0, ty - 3.0, 16.0, 8.0), INK)
			draw_rect(Rect2(tx - 6.0, ty - 1.0, 12.0, 4.0), CREAM)
		if tc.has("service"):
			_draw_service_marks(tc)
			continue
		if tc.has("elite") and not bool(tc["wrecked"]):
			_draw_star(tx, ty + 1.0, 9.0, true)
		var max_hp := int(tc.get("max_hp", 1))
		var hp := int(tc.get("hp", 1))
		if max_hp > 1 and not bool(tc["wrecked"]):
			var total_w := float(max_hp) * 10.0 - 2.0
			for p in max_hp:
				var px := tx - total_w * 0.5 + float(p) * 10.0
				var pcol := (Color("#ef4444") if is_hot else (Color("#38bdf8") if bool(tc["fsd"]) else Color("#facc15"))) if p < hp else Color(0.15, 0.2, 0.28, 0.7)
				draw_rect(Rect2(px, ty - th * 0.5 - 9.0, 8.0, 3.8), pcol)

		if tc["can_shift"] and not tc["shifted"] and float(tc["telegraph"]) > 0.05 and sin(wave_time * 26.0) > 0.0:
			var side_x := tx + float(tc["shift_dir"]) * (tw * 0.48)
			draw_circle(Vector2(side_x, ty - th * 0.34), 3.6, Color("#facc15"))
			draw_circle(Vector2(side_x, ty + th * 0.34), 3.6, Color("#facc15"))

func _draw_service_marks(tc: Dictionary) -> void:
	var w := float(tc["w"])
	var alive := not bool(tc["wrecked"])
	_set_world_transform(Vector2(float(tc["x"]), float(tc["y"])), float(tc["spin"]))
	if str(tc["service"]) == "ambulance":
		draw_rect(Rect2(-w * 0.5 + 1.0, -8.0, 4.0, 40.0), CORAL)
		draw_rect(Rect2(w * 0.5 - 5.0, -8.0, 4.0, 40.0), CORAL)
		draw_rect(Rect2(-3.5, 5.0, 7.0, 21.0), Color("#dc2626"))
		draw_rect(Rect2(-10.5, 12.0, 21.0, 7.0), Color("#dc2626"))
	elif str(tc["service"]) == "fire":
		draw_rect(Rect2(-w * 0.5 + 1.0, -14.0, w - 2.0, 3.0), CREAM)
		for side: float in [-6.5, 4.0]: # the ladder
			draw_rect(Rect2(side, -1.0, 2.5, 44.0), Color("#d7dde6"))
		for k in 6:
			draw_rect(Rect2(-6.0, 2.0 + 7.0 * float(k), 12.0, 2.0), Color("#d7dde6"))
		if float(tc.get("spray", 0.0)) > 0.0:
			var to: Vector2 = tc.get("spray_at", Vector2.ZERO)
			for k in 9:
				var p := fmod(float(k) / 9.0 + wave_time * 2.4, 1.0)
				draw_circle(to * p, 2.0 + 4.0 * p, Color(0.62, 0.88, 1.0, 0.75 - 0.4 * p))
	else:
		draw_rect(Rect2(-w * 0.5 + 1.0, -6.0, w - 2.0, 16.0), Color("#f8fafc"))
		draw_rect(Rect2(-w * 0.5 + 6.0, -4.0, w - 12.0, 12.0), Color("#1f2f5c"))
	var left := sin(wave_time * 16.0) > 0.0
	draw_rect(Rect2(-13.0, -11.0, 26.0, 7.0), INK)
	draw_rect(Rect2(-12.0, -10.0, 11.0, 5.0), Color("#ff3b3b") if left and alive else Color("#5c1f2a"))
	draw_rect(Rect2(1.0, -10.0, 11.0, 5.0), Color("#4aa3ff") if not left and alive else Color("#1f3564"))
	if alive:
		draw_circle(Vector2(-7.0 if left else 7.0, -7.5), 13.0, Color(1.0, 0.25, 0.25, 0.26) if left else Color(0.3, 0.6, 1.0, 0.26))
	_set_world_transform()

func _draw_boss() -> void:
	if not bool(boss.get("active", false)):
		return
	var bx := float(boss["x"])
	var by := float(boss["y"])
	_on_bend(by)
	var bw := float(boss["w"])
	var bh := float(boss["h"])
	var b_ev := bool(boss["is_ev"])

	var who := str(boss.get("who", "car"))
	if who == "ufo" and int(boss.get("fly", 0)) >= 2:
		var half := BEAM_HALF if int(boss["fly"]) == 3 else 3.0
		var down := _world_bounds().end.y - by
		var glow := Color(0.45, 1.0, 0.75, 0.5) if int(boss["fly"]) == 3 else Color(1.0, 0.4, 0.35, 0.45 + 0.35 * sin(wave_time * 30.0))
		draw_rect(Rect2(bx - half, by, half * 2.0, down), glow)
		if half > 5.0:
			draw_rect(Rect2(bx - half * 0.5, by, half, down), Color(0.85, 1.0, 0.92, 0.55))
	if _is_dark() and who != "ufo":
		_draw_night_headlamp_beams(bx, by, bw, bh, float(boss["spin"]), b_ev, true)
	if float(boss["telegraph"]) > 0.0 or float(boss["lunge_timer"]) > 0.0:
		var dir := float(boss["lunge_dir"])
		draw_circle(Vector2(bx + dir * 10.0, by), 42.0, Color(0.95, 0.2, 0.2, 0.32))

	var body := Color("#111827")
	var acc := Color("#22d3ee") if b_ev else Color("#f59e0b")
	_draw_car_shape(bx, by, bw, bh, body, acc, float(boss["spin"]), true, b_ev, _boss_shape(b_ev), false, true, float(boss["stun_timer"]) > 0.0, true)
	if int(boss.get("ready", 0)) > 0:
		_set_world_transform(Vector2(bx, by), float(boss["spin"]))
		villains.armour(bw * 0.5, bh * 0.5, int(boss["ready"]))
		_set_world_transform()

	for i in int(boss.get("wheels_gone", 0)): # an empty arch
		var arch := _boss_wheel(i)
		draw_rect(Rect2(bx + arch.x - 4.5, by + arch.y - 8.0, 9.0, 16.0), Color("#475569"))
		draw_rect(Rect2(bx + arch.x - 2.0, by + arch.y - 2.0, 4.0, 4.0), SUN)
	if float(boss["hp"]) / maxf(1.0, float(boss["max_hp"])) <= 0.35: # on fire
		for i in 4:
			var high := 15.0 + 7.0 * sin(wave_time * 13.0 + float(i) * 2.1)
			var at := Vector2(bx - 12.0 + 8.0 * float(i), by - bh * 0.5 + 21.0 + 3.0 * float(i % 2))
			draw_colored_polygon(PackedVector2Array([at + Vector2(-6.0, 0.0), at + Vector2(6.0, 0.0), at + Vector2(sin(wave_time * 9.0 + float(i)) * 3.0, high)]), Color("#ff6b35"))
			draw_colored_polygon(PackedVector2Array([at + Vector2(-3.0, 0.0), at + Vector2(3.0, 0.0), at + Vector2(0.0, high * 0.55)]), SUN)
	_draw_life(bx, by - bh * 0.5 - 10.0, float(boss["hp"]), int(boss["max_hp"]))

# Life over a car: one flat bar. The left end stays put and the right end moves left.
func _draw_life(cx: float, bottom: float, life: float, count: int) -> void:
	var wide := float(count) * 11.0
	var left := cx - wide * 0.5
	draw_rect(Rect2(left - 2.0, bottom - 10.0, wide + 4.0, 10.0), INK)
	draw_rect(Rect2(left, bottom - 8.0, wide, 6.0), INK_SOFT)
	var full := wide * clampf(life / maxf(float(count), 1.0), 0.0, 1.0)
	if full > 0.0:
		draw_rect(Rect2(left, bottom - 8.0, full, 6.0), CORAL)

func _draw_player() -> void:
	var car := _current_car()
	var is_ev := _is_ev()
	var hide_blink := (state == State.PLAYING) and invuln_timer > 0.25 and int(invuln_timer * 18.0) % 2 == 0
	if hide_blink:
		return
	_on_bend(player_y)

	var rot := dying_spin if state == State.DYING and dying_is_wreck else player_tilt
	if _is_dark() and not (state == State.DYING and not dying_is_wreck):
		_draw_night_headlamp_beams(player_x, player_y, PLAYER_W, PLAYER_H, rot, is_ev, boosting)

	if (state == State.PLAYING or state == State.BOSS_INTRO) and speed > 140.0 and not braking_visual:
		if is_ev:
			var alpha := 0.25 + 0.3 * (speed / float(car["max_speed"]))
			var len_y := 86.0 if boosting else 56.0
			draw_line(Vector2(player_x - 10.0, player_y + 28.0), Vector2(player_x - 12.0, player_y + len_y), Color(0.18, 0.9, 1.0, alpha), 4.0)
			draw_line(Vector2(player_x + 10.0, player_y + 28.0), Vector2(player_x + 12.0, player_y + len_y), Color(0.18, 0.9, 1.0, alpha), 4.0)
		else:
			var fl := (24.0 if boosting else 11.0) + randf_range(0.0, 13.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(player_x - 11.0, player_y + 32.0),
				Vector2(player_x - 5.0, player_y + 32.0),
				Vector2(player_x - 8.0, player_y + 32.0 + fl),
			]), Color("#ff8800"))
			draw_colored_polygon(PackedVector2Array([
				Vector2(player_x + 5.0, player_y + 32.0),
				Vector2(player_x + 11.0, player_y + 32.0),
				Vector2(player_x + 8.0, player_y + 32.0 + fl),
			]), Color("#ff8800"))

	var p_body: Color = car["body_color"]
	if state == State.DYING and dying_is_wreck:
		p_body = p_body.darkened(0.45)
	var p_shape := str(car.get("shape", "cyber" if is_ev else "muscle"))
	_draw_car_shape(player_x, player_y, PLAYER_W, PLAYER_H, p_body, car["accent_color"], rot, true, is_ev, p_shape, false, _is_dark() or boosting, braking_visual, boosting)
	if not (state == State.DYING and dying_is_wreck):
		gift.draw_bow(player_x, player_y, rot, 0.9)

	if state == State.DYING and not dying_is_wreck and sin(wave_time * 16.0) > 0.0:
		draw_circle(Vector2(player_x - 15.0, player_y - 26.0), 3.5, Color("#f59e0b"))
		draw_circle(Vector2(player_x + 15.0, player_y - 26.0), 3.5, Color("#f59e0b"))

	if flat_tire_timer > 0.0 and state == State.PLAYING:
		var jx := player_x + 16.0 + fx_rng.randf_range(-2.5, 2.5)
		var jy := player_y + 20.0 + fx_rng.randf_range(-2.5, 2.5)
		draw_line(Vector2(jx - 4.0, jy - 3.0), Vector2(jx + 4.0, jy + 3.0), Color("#f59e0b"), 2.0)
		draw_circle(Vector2(jx + 2.0, jy + 2.0), 3.5, Color(0.12, 0.14, 0.18, 0.7))

func _draw_car_shape(cx: float, cy: float, cw: float, ch: float, body: Color, accent: Color, rot: float, is_player: bool, is_ev: bool, shape := "sedan", in_screen_space := false, lights_on := false, brake_on := false, high_headlamp := false) -> void:
	if in_screen_space:
		draw_set_transform(Vector2(cx + _ox(), cy), rot, Vector2.ONE * car_scale)
	else:
		_set_world_transform(Vector2(cx, cy), rot)
	var hw := cw * 0.5
	var hh := ch * 0.5
	if shape in ["moto", "ufo"] or Villains.PAINTED.has(shape):
		if shape == "ufo":
			_draw_ufo(hw, lights_on)
		elif Villains.PAINTED.has(shape):
			villains.paint(shape, hw, hh, lights_on)
		else:
			_draw_moto(hw, hh, body, accent, lights_on, brake_on)
		if in_screen_space:
			_set_ui_transform()
		else:
			_set_world_transform()
		return
	if shape == "cyber":
		draw_colored_polygon(_cyber_outline(hw, hh, Vector2(4.0, 6.0)), Color(0, 0, 0, 0.28))
	else:
		draw_rect(Rect2(-hw + 4.0, -hh + 6.0, cw, ch), Color(0, 0, 0, 0.28))
	var wheel_col := Color("#0f172a")
	draw_rect(Rect2(-hw - 2.5, -hh + 8.0, 5.0, 12.0), wheel_col)
	draw_rect(Rect2(hw - 2.5, -hh + 8.0, 5.0, 12.0), wheel_col)
	draw_rect(Rect2(-hw - 2.5, hh - 20.0, 5.0, 12.0), wheel_col)
	var rr_off := fx_rng.randf_range(-2.2, 2.2) if (is_player and flat_tire_timer > 0.0 and not in_screen_space) else 0.0
	draw_rect(Rect2(hw - 2.5 + rr_off, hh - 20.0, 5.0, 12.0), wheel_col)

	if shape == "cyber":
		_draw_cyber_body(hw, hh, body, accent, lights_on or is_player, lights_on or high_headlamp, high_headlamp, brake_on)
	else:
		draw_rect(Rect2(-hw, -hh, cw, ch), body)
		draw_rect(Rect2(-hw, -hh, cw, ch), Color("#0f172a"), false, 2.0)
		if shape == "van":
			draw_rect(Rect2(-hw + 3.0, -hh + 14.0, cw - 6.0, ch - 19.0), accent)
			draw_rect(Rect2(-hw + 4.0, -hh + 8.0, cw - 8.0, 8.0), Color("#1e293b"))
		elif shape == "kombi": # a minibus taxi: roof rack and a stripe
			draw_rect(Rect2(-hw + 3.0, -hh + 7.0, cw - 6.0, 9.0), Color("#1e293b"))
			draw_rect(Rect2(-hw + 1.0, -hh + 20.0, 4.0, ch - 26.0), accent)
			draw_rect(Rect2(hw - 5.0, -hh + 20.0, 4.0, ch - 26.0), accent)
			draw_rect(Rect2(-hw + 8.0, -hh + 22.0, cw - 16.0, ch - 34.0), body.darkened(0.12))
			for k in 3:
				draw_rect(Rect2(-hw + 8.0, -hh + 26.0 + 12.0 * float(k), cw - 16.0, 2.5), body.darkened(0.4))
			draw_rect(Rect2(-hw + 11.0, -hh + 30.0, 9.0, 9.0), Color("#b45309"))
		elif shape == "pickup": # open bed, two exhaust stacks
			draw_rect(Rect2(-hw + 4.0, -hh + 16.0, cw - 8.0, 20.0), accent)
			draw_rect(Rect2(-hw + 7.0, -hh + 20.0, cw - 14.0, 12.0), body)
			draw_rect(Rect2(-hw + 4.0, -hh + 40.0, cw - 8.0, ch - 46.0), body.darkened(0.5))
			for k in 3:
				draw_rect(Rect2(-hw + 6.0, -hh + 44.0 + 8.0 * float(k), cw - 12.0, 2.0), body.darkened(0.3))
			draw_circle(Vector2(-hw + 6.0, -hh + 39.0), 3.0, Color("#94a3b8"))
			draw_circle(Vector2(hw - 6.0, -hh + 39.0), 3.0, Color("#94a3b8"))
		elif shape == "rig": # a cab pulling a long box
			draw_rect(Rect2(-hw + 1.0, -hh + 1.0, cw - 2.0, 24.0), accent)
			draw_rect(Rect2(-hw + 4.0, -hh + 6.0, cw - 8.0, 8.0), Color("#1e293b"))
			draw_rect(Rect2(-hw, -hh + 25.0, cw, 5.0), Color("#0f172a"))
			draw_rect(Rect2(-hw + 3.0, -hh + 33.0, cw - 6.0, ch - 38.0), body.darkened(0.08))
			for k in 6:
				draw_rect(Rect2(-hw + 3.0, -hh + 40.0 + 12.5 * float(k), cw - 6.0, 1.6), body.darkened(0.25))
			for side: float in [-1.0, 1.0]:
				draw_rect(Rect2(side * hw - 2.5, 8.0, 5.0, 12.0), wheel_col)
		elif shape == "rainbow":
			var bands: Array[Color] = [Color("#ef4444"), Color("#fb923c"), Color("#facc15"), Color("#4ade80"), Color("#38bdf8"), Color("#a78bfa")]
			for k in 6:
				draw_rect(Rect2(-hw + 1.0, -hh + 1.0 + float(k) * (ch - 2.0) / 6.0, cw - 2.0, (ch - 2.0) / 6.0), bands[(k + int(wave_time * 5.0)) % 6])
			draw_rect(Rect2(-hw + 6.0, -hh + 22.0, cw - 12.0, ch - 40.0), Color("#f8fafc"))
		elif shape == "sport":
			draw_rect(Rect2(-hw + 3.0, -hh + 3.0, cw - 6.0, 6.0), body.lightened(0.16))
			draw_rect(Rect2(-hw + 2.0, hh - 6.0, cw - 4.0, 4.0), accent)
			draw_rect(Rect2(-hw + 5.0, -hh + 14.0, cw - 10.0, ch - 28.0), Color("#1e293b"))
		elif shape == "hatch":
			draw_rect(Rect2(-hw + 5.0, -hh + 14.0, cw - 10.0, ch - 20.0), Color("#0f172a") if is_ev else accent)
		elif is_player and not is_ev:
			draw_rect(Rect2(-6.0, -hh + 2.0, 4.5, ch - 4.0), accent)
			draw_rect(Rect2(1.5, -hh + 2.0, 4.5, ch - 4.0), accent)
		elif is_ev:
			draw_rect(Rect2(-hw + 5.5, -hh + 14.0, cw - 11.0, ch - 28.0), Color("#0f172a"))
		else:
			draw_rect(Rect2(-hw + 5.0, -hh + 15.0, cw - 10.0, ch - 32.0), accent)
		if shape != "van" and shape != "kombi" and shape != "pickup" and shape != "rig":
			draw_rect(Rect2(-hw + 5.0, -hh + 12.0, cw - 10.0, 9.5), Color("#1e293b"))
			draw_rect(Rect2(-hw + 5.5, hh - 17.0, cw - 11.0, 7.0), Color("#1e293b"))

		# Improved Headlamps: daytime lights-on shows crisp bright glowing lenses + tight lens bloom!
		if lights_on or high_headlamp:
			var glow_c := Color(0.82, 0.96, 1.0, 0.46 if high_headlamp else 0.3) if is_ev else Color(1.0, 0.96, 0.72, 0.48 if high_headlamp else 0.3)
			var core_c := Color("#ffffff") if high_headlamp else (Color("#e0f2fe") if is_ev else Color("#fef08a"))
			var gr := 6.2 if high_headlamp else 4.6
			draw_circle(Vector2(-hw + 7.5, -hh + 2.0), gr, glow_c)
			draw_circle(Vector2(hw - 7.5, -hh + 2.0), gr, glow_c)
			draw_rect(Rect2(-hw + 3.5, -hh + 0.6, 8.0, 3.6), core_c)
			draw_rect(Rect2(hw - 11.5, -hh + 0.6, 8.0, 3.6), core_c)
		else:
			draw_rect(Rect2(-hw + 4.0, -hh + 1.0, 7.0, 2.8), Color("#334155"))
			draw_rect(Rect2(hw - 11.0, -hh + 1.0, 7.0, 2.8), Color("#334155"))

		# Unmistakable Rear Brake Taillights (corner LED blooms + high-mount 3rd brake strip!)
		if brake_on:
			draw_circle(Vector2(-hw + 7.5, hh - 2.5), 6.5, Color(1.0, 0.12, 0.12, 0.46))
			draw_circle(Vector2(hw - 7.5, hh - 2.5), 6.5, Color(1.0, 0.12, 0.12, 0.46))
			draw_rect(Rect2(-hw + 3.2, hh - 4.6, 8.5, 4.0), Color("#ff2424"))
			draw_rect(Rect2(hw - 11.7, hh - 4.6, 8.5, 4.0), Color("#ff2424"))
			draw_rect(Rect2(-hw + 4.8, hh - 4.0, 5.2, 2.2), Color("#fecaca"))
			draw_rect(Rect2(hw - 10.0, hh - 4.0, 5.2, 2.2), Color("#fecaca"))
			# Center high-mount 3rd brake light strip!
			draw_rect(Rect2(-5.5, hh - 11.0, 11.0, 2.4), Color("#ff2424"))
		else:
			var tl_col := Color("#dc2626") if lights_on else Color("#5c1616")
			draw_rect(Rect2(-hw + 4.0, hh - 4.0, 7.2, 3.0), tl_col)
			draw_rect(Rect2(hw - 11.2, hh - 4.0, 7.2, 3.0), tl_col)

	if in_screen_space:
		_set_ui_transform()
	else:
		_set_world_transform()

# A delivery scooter with a box on the back.
# Three tongues of fire that lean and flicker, the foot at the given spot.
func _draw_flames(foot: Vector2, wide: float, salt: float) -> void:
	for i in 3:
		var off := (float(i) - 1.0) * wide * 0.6
		var high := wide * (1.5 if i == 1 else 1.0) * (0.85 + 0.25 * sin(wave_time * 13.0 + salt + float(i) * 2.1))
		var tip := Vector2(off + sin(wave_time * 8.0 + salt + float(i)) * wide * 0.2, -high)
		draw_colored_polygon(PackedVector2Array([foot + Vector2(off - wide * 0.5, 0.0), foot + tip, foot + Vector2(off + wide * 0.5, 0.0)]), Color("#ff6b35"))
		draw_colored_polygon(PackedVector2Array([foot + Vector2(off - wide * 0.25, 0.0), foot + tip * Vector2(1.0, 0.55), foot + Vector2(off + wide * 0.25, 0.0)]), SUN)

func _draw_ufo(r: float, alive: bool) -> void:
	draw_circle(Vector2(12.0, 22.0) if alive else Vector2(3.0, 4.0), r * 0.92, Color(0, 0, 0, 0.26))
	draw_circle(Vector2.ZERO, r, INK)
	draw_circle(Vector2.ZERO, r - 2.5, Color("#8b96a8") if alive else Color("#475569"))
	draw_circle(Vector2.ZERO, r * 0.68, Color("#c3ccd9") if alive else Color("#64748b"))
	for i in 8:
		var on := alive and (int(wave_time * 9.0) + i) % 4 == 0
		draw_circle(Vector2.from_angle(TAU * float(i) / 8.0) * r * 0.82, 3.2, SUN if on else Color("#3b4760"))
	draw_circle(Vector2.ZERO, r * 0.42, INK)
	draw_circle(Vector2.ZERO, r * 0.42 - 2.0, Color("#38c6d9") if alive else Color("#1f3a4a"))
	draw_circle(Vector2(-r * 0.12, -r * 0.14), r * 0.12, Color(1.0, 1.0, 1.0, 0.7 if alive else 0.15))

func _draw_moto(hw: float, hh: float, body: Color, accent: Color, lit: bool, braking: bool) -> void:
	draw_rect(Rect2(-6.0 + 4.0, -hh + 6.0, 12.0, hh * 2.0), Color(0, 0, 0, 0.28))
	draw_rect(Rect2(-3.0, -hh, 6.0, 13.0), INK)
	draw_rect(Rect2(-3.0, hh - 13.0, 6.0, 13.0), INK)
	draw_rect(Rect2(-5.0, -hh + 9.0, 10.0, hh * 2.0 - 18.0), body)
	draw_rect(Rect2(-hw, -hh + 11.0, hw * 2.0, 3.5), INK)
	draw_rect(Rect2(-9.5, 5.0, 19.0, 15.0), INK)
	draw_rect(Rect2(-7.5, 7.0, 15.0, 11.0), body.lightened(0.15))
	draw_rect(Rect2(-8.5, -8.0, 17.0, 11.0), accent)
	draw_circle(Vector2(0.0, -5.0), 6.5, INK)
	draw_circle(Vector2(0.0, -5.0), 5.0, SUN)
	if lit:
		draw_rect(Rect2(-3.0, -hh - 1.0, 6.0, 3.0), Color("#fef08a"))
	draw_rect(Rect2(-3.5, hh - 3.0, 7.0, 3.0), Color("#ff2424") if braking else Color("#7f1d1d"))

func _cyber_outline(hw: float, hh: float, off := Vector2.ZERO) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p: Vector2 in [Vector2(-hw + 5.0, -hh), Vector2(hw - 5.0, -hh), Vector2(hw - 0.5, -hh + 7.0), Vector2(hw, hh - 5.0), Vector2(hw - 2.5, hh), Vector2(-hw + 2.5, hh), Vector2(-hw, hh - 5.0), Vector2(-hw + 0.5, -hh + 7.0)]:
		pts.append(p + off)
	return pts

# Folded steel seen from above: a short nose, one big sheet of glass that narrows to the roof peak,
# and a bed that widens to the tail. The left faces catch the sun and the right faces are in shade.
func _draw_cyber_body(hw: float, hh: float, body: Color, accent: Color, bar_lit: bool, glow: bool, high: bool, brake_on: bool) -> void:
	var ink := Color("#0b1220")
	var glass_y := -hh + hh * 0.36 # foot of the windscreen
	var peak_y := -hh * 0.08
	var bed_y := hh * 0.16
	var tail_y := hh - 6.5
	var foot := hw - 3.6
	var peak := hw - 8.6
	var tail := hw - 4.4

	# Angular black wheel arches
	for side: float in [-1.0, 1.0]:
		for ay: float in [-hh + 14.0, hh - 14.0]:
			draw_colored_polygon(PackedVector2Array([Vector2(side * (hw - 3.0), ay - 9.5), Vector2(side * (hw + 1.8), ay - 6.0), Vector2(side * (hw + 1.8), ay + 6.0), Vector2(side * (hw - 3.0), ay + 9.5)]), ink)

	draw_colored_polygon(_cyber_outline(hw, hh), body)
	# Nose, folded down the middle
	draw_colored_polygon(PackedVector2Array([Vector2(-hw + 5.0, -hh), Vector2(0, -hh), Vector2(0, glass_y), Vector2(-foot, glass_y), Vector2(-hw + 0.5, -hh + 7.0)]), body.lightened(0.3))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -hh), Vector2(hw - 5.0, -hh), Vector2(hw - 0.5, -hh + 7.0), Vector2(foot, glass_y), Vector2(0, glass_y)]), body.lightened(0.08))
	# Long shoulders either side of the glass and bed
	draw_colored_polygon(PackedVector2Array([Vector2(-hw + 0.5, -hh + 7.0), Vector2(-foot, glass_y), Vector2(-peak, peak_y), Vector2(-tail, tail_y), Vector2(-hw + 1.0, hh - 3.0), Vector2(-hw, hh - 5.0)]), body.lightened(0.18))
	draw_colored_polygon(PackedVector2Array([Vector2(hw - 0.5, -hh + 7.0), Vector2(hw, hh - 5.0), Vector2(hw - 1.0, hh - 3.0), Vector2(tail, tail_y), Vector2(peak, peak_y), Vector2(foot, glass_y)]), body.darkened(0.24))

	# Windscreen and roof: one dark sheet with a slanted reflection
	draw_colored_polygon(PackedVector2Array([Vector2(-foot, glass_y), Vector2(foot, glass_y), Vector2(peak, peak_y), Vector2(peak, bed_y), Vector2(-peak, bed_y), Vector2(-peak, peak_y)]), ink)
	draw_colored_polygon(PackedVector2Array([Vector2(-foot + 3.0, glass_y + 1.6), Vector2(-foot + 9.5, glass_y + 1.6), Vector2(-peak + 5.0, peak_y - 1.0), Vector2(-peak + 1.2, peak_y - 1.0)]), Color(0.45, 0.62, 0.78, 0.5))
	draw_line(Vector2(-peak, peak_y), Vector2(peak, peak_y), Color(0.5, 0.62, 0.74, 0.55), 1.0)

	# Covered bed
	var bed := body.darkened(0.42)
	draw_colored_polygon(PackedVector2Array([Vector2(-peak, bed_y), Vector2(peak, bed_y), Vector2(tail, tail_y), Vector2(-tail, tail_y)]), bed)
	for i in range(1, 5):
		var t := float(i) / 5.0
		var half := lerpf(peak, tail, t) - 1.0
		var y := lerpf(bed_y, tail_y, t)
		draw_line(Vector2(-half, y), Vector2(half, y), bed.darkened(0.28), 1.0)
	draw_line(Vector2(-peak + 0.5, bed_y), Vector2(peak - 0.5, bed_y), accent, 1.6)

	var edge := _cyber_outline(hw, hh)
	edge.append(edge[0])
	draw_polyline(edge, ink, 1.5)

	# One thin light across the nose, one across the tail
	var front := Color("#ffffff") if high else (Color("#a5f3fc") if bar_lit else Color("#475569"))
	if glow:
		draw_rect(Rect2(-hw + 3.5, -hh - 2.0, hw * 2.0 - 7.0, 6.0), Color(front, 0.34))
	draw_rect(Rect2(-hw + 5.0, -hh + 0.6, hw * 2.0 - 10.0, 2.0), front)
	draw_rect(Rect2(-hw + 2.5, hh - 5.0, hw * 2.0 - 5.0, 4.2), ink)
	if brake_on:
		draw_rect(Rect2(-hw + 0.5, hh - 6.5, hw * 2.0 - 1.0, 8.5), Color(1.0, 0.12, 0.12, 0.46))
		draw_rect(Rect2(-hw + 3.0, hh - 4.4, hw * 2.0 - 6.0, 3.4), Color("#ff2424"))
		draw_rect(Rect2(-hw + 7.0, hh - 3.6, hw * 2.0 - 14.0, 1.8), Color("#fecaca"))
	else:
		draw_rect(Rect2(-hw + 3.5, hh - 3.9, hw * 2.0 - 7.0, 1.9), Color("#ef4444") if bar_lit else Color("#8f1d1d"))

func _draw_smoke() -> void:
	for sm in smoke_puffs:
		var a := clampf(float(sm["life"]) / float(sm["max_life"]), 0.0, 1.0) * 0.52
		draw_circle(Vector2(float(sm["x"]) + bend_at(float(sm["y"])), float(sm["y"])), float(sm["r"]), Color(0.14, 0.16, 0.2, a))

func _draw_sparks() -> void:
	for sp in sparks:
		var a := clampf(float(sp["life"]) / float(sp["max_life"]), 0.0, 1.0)
		var pos := Vector2(float(sp["x"]) + bend_at(float(sp["y"])), float(sp["y"]))
		var sz := float(sp.get("size", 3.2))
		var col := Color(sp["col"], a)
		if bool(sp.get("streak", false)):
			var dir := Vector2(float(sp["vx"]), float(sp["vy"])).normalized()
			draw_line(pos, pos - dir * (sz * 2.8), col, maxf(1.4, sz * 0.55))
		else:
			draw_rect(Rect2(pos.x - sz * 0.5, pos.y - sz * 0.5, sz, sz), col)

func _draw_popups() -> void:
	for pp in popups:
		var a := clampf(float(pp["life"]) / float(pp["max_life"]), 0.0, 1.0)
		var y := float(pp["y"])
		var x := float(pp["x"]) + bend_at(y)
		var txt := str(pp["text"])
		if bool(pp["bubble"]):
			var bw := maxf(88.0, float(txt.length()) * 12.0 + 18.0)
			var rect := Rect2(x - bw * 0.5, y - 14.0, bw, 24.0)
			draw_rect(rect, Color(1, 1, 1, 0.94 * a))
			draw_rect(rect, Color(0.06, 0.09, 0.16, a), false, 2.0)
			_say(Vector2(x - bw * 0.5, y + 3.0), txt, HORIZONTAL_ALIGNMENT_CENTER, bw, 12, Color(0.06, 0.09, 0.16, a))
		else:
			_say(Vector2(x - 60.0, y), txt, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 16, Color(pp["col"], a))

func _draw_speed_lines() -> void:
	if not boosting and speed < 305.0:
		return
	var vp := _vp()
	var col := Color(0.2, 0.9, 1.0, 0.26) if _is_ev() else Color(1.0, 0.55, 0.15, 0.26)
	if not boosting:
		col = Color(1.0, 1.0, 1.0, 0.14)
	for i in 8:
		var lx := 38.0 if i % 2 == 0 else W - 16.0
		var ly := fmod(float(i) * 150.0 + coast_phase * 1.6, vp.y + 80.0) - 40.0
		draw_line(Vector2(lx, ly), Vector2(lx, ly + 42.0), col, 2.2)

func _draw_damage_vignette() -> void:
	if damage_flash <= 0.0:
		return
	var vp := _vp()
	var a := clampf(damage_flash / 0.36, 0.0, 1.0) * 0.45
	draw_rect(_full_rect(), Color(0.9, 0.12, 0.12, a), false, 16.0)

func _draw_telegraphs() -> void:
	var vp := _vp()
	for hz in hazards:
		if str(hz.get("kind", "oil")) == "oil":
			continue
		var sp := _world_to_screen(Vector2(float(hz["x"]), float(hz["y"])))
		if sp.y < _hud_h() - 4.0 and sp.y > -200.0:
			draw_rect(Rect2(sp.x - 10.0, _hud_h() + 6.0, 20.0, 18.0), Color(0.95, 0.62, 0.05, 0.9))
			_say(Vector2(sp.x - 10.0, _hud_h() + 20.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 20.0, 13, Color("#0f172a"))

	if sin(wave_time * 22.0) > -0.2:
		for tc in traffic:
			if not bool(tc["wrecked"]) and float(tc["y"]) > player_y + 42.0 and float(tc["spd"]) > speed + 12.0:
				var sp := _world_to_screen(Vector2(float(tc["x"]), player_y))
				var by := vp.y - 22.0
				draw_colored_polygon(PackedVector2Array([
					Vector2(sp.x, by - 12.0),
					Vector2(sp.x - 10.0, by + 4.0),
					Vector2(sp.x + 10.0, by + 4.0),
				]), Color("#ef4444"))

# Prominent Center-Screen Boss Announcement Modal (while gameplay is paused!)
func _draw_boss_intro_modal() -> void:
	var cy := _vp().y * 0.48
	draw_rect(_full_rect(), Color(INK, 0.5))
	var card := Rect2(30.0, cy - 160.0, W - 60.0, 320.0)
	var pulse := 0.72 + 0.28 * absf(sin(wave_time * 12.0))
	_pixel_box(card, INK, CORAL.lerp(SUN, pulse))
	var who := _boss_who()
	var boss_is_ev := not _is_ev()
	var size := Vector2(float(GameData.BOSSES[who]["w"]), float(GameData.BOSSES[who]["h"]))
	var normal := car_scale
	car_scale *= minf(1.75, 156.0 / size.y)
	_draw_car_shape(116.0, cy - 50.0, size.x, size.y, Color("#111827"), Color("#22d3ee") if boss_is_ev else Color("#f59e0b"), -0.14, true, boss_is_ev, who if who != "car" else ("cyber" if boss_is_ev else "muscle"), true, true, false, true)
	if villains.ready(who) > 0:
		draw_set_transform(Vector2(116.0 + _ox(), cy - 50.0), -0.14, Vector2.ONE * car_scale)
		villains.armour(size.x * 0.5, size.y * 0.5, villains.ready(who))
		_set_ui_transform()
	car_scale = normal
	_say(Vector2(190.0, cy - 104.0), "LOOK WHO IS BACK" if villains.beaten(who) > 0 else "WARNING", HORIZONTAL_ALIGNMENT_CENTER, 300.0, 22, Color(SUN, pulse))
	var words := str(GameData.BOSSES[who]["name"]).split(" ")
	for i in words.size():
		_say(Vector2(190.0, cy - 40.0 + (float(i) - float(words.size() - 1) * 0.5) * 42.0), words[i], HORIZONTAL_ALIGNMENT_CENTER, 300.0, 50 if words.size() == 1 else 36, CREAM)
	# How hard this boss is: five rising bars
	var hard := GameData.boss_grade(float(level_rules.get("boss", 5.0)) + villains.extra_life(who))
	var heat_col := SUN.lerp(CORAL, float(hard - 1) / 4.0)
	for i in 5:
		var tall := 10.0 + float(i) * 4.0
		draw_rect(Rect2(287.0 + float(i) * 22.0, cy + 34.0 - tall, 18.0, tall), heat_col if i < hard else INK_SOFT)
	# What they say, and what Jr says back
	var t := BOSS_INTRO_DURATION - boss_intro_timer
	draw_rect(Rect2(50.0, cy + 54.0, W - 100.0, 3.0), INK_SOFT)
	_say(Vector2(46.0, cy + 92.0), str(villains.talk[0]).left(int(t * 40.0)), HORIZONTAL_ALIGNMENT_CENTER, W - 92.0, 19, CORAL)
	_say(Vector2(46.0, cy + 132.0), str(villains.talk[1]).left(maxi(0, int((t - 1.2) * 40.0))), HORIZONTAL_ALIGNMENT_CENTER, W - 92.0, 19, CREAM)

# First where we are, then one thought on every third road, typed out letter by letter, and the goal. It never stops the race.
func _draw_story() -> void:
	if duel.versus or takedown_banner_timer > 0.0 or level_rules.is_empty() or state == State.TITLE or state == State.MAP or state == State.LOBBY or state == State.SCENE:
		return
	var told := run_time - place_from # starts over when you turn off
	if told < PLACE_TIME and leg == 0:
		var show := clampf(told / 0.25, 0.0, 1.0) * clampf((PLACE_TIME - told) / 0.4, 0.0, 1.0)
		var y := _hud_h() + 74.0
		_say(Vector2(30.0, y), str(_road()["place"]), HORIZONTAL_ALIGNMENT_CENTER, W - 60.0, 36, Color(CREAM, show), true)
		_say(Vector2(30.0, y + 32.0), str(_road()["country"]), HORIZONTAL_ALIGNMENT_CENTER, W - 60.0, 20, Color(SUN, show), true)
		return
	if endless or told > STORY_TIME or told < PLACE_TIME:
		return
	var lines: Array = level_rules.get("story", [])
	var typed := int((told - PLACE_TIME) * 26.0)
	var a := clampf((STORY_TIME - told) / 0.5, 0.0, 1.0)
	for i in lines.size():
		var line := str(lines[i])
		if typed > 0:
			_say(Vector2(30.0, _hud_h() + 60.0 + 30.0 * float(i)), line.left(typed), HORIZONTAL_ALIGNMENT_CENTER, W - 60.0, 20, Color(CREAM if i == 0 else SUN, a), true)
		typed -= line.length() + 6
	if level_rules.has("goal"):
		_draw_goal(Vector2(W * 0.5, _hud_h() + 62.0 + 34.0 * float(lines.size())), level_rules["goal"], 26, Color(CREAM, a * clampf((told - PLACE_TIME) / 0.3, 0.0, 1.0)), true)

# The goal of a road without words: a star, a stopwatch or a heart, and a number.
func _draw_goal(c: Vector2, goal: Dictionary, size: int, col: Color, edge := false) -> void:
	var number := GameData.goal_number(goal)
	var wide := float(number.length()) * float(size) * 0.8
	var r := float(size) * 0.52
	var at := Vector2(c.x - wide * 0.5 - r * 0.6, c.y)
	var red := Color(CORAL, col.a)
	var gold := Color(SUN, col.a)
	if goal.has("life"):
		draw_colored_polygon(_make_heart_poly(at.x, at.y, r * 2.35), Color(INK, col.a))
		draw_colored_polygon(_make_heart_poly(at.x, at.y, r * 1.85), red)
	elif goal.has("time"):
		draw_rect(Rect2(at.x - r * 0.28, at.y - r * 1.5, r * 0.56, r * 0.6), Color(INK, col.a))
		draw_circle(at, r * 1.18, Color(INK, col.a))
		draw_circle(at, r * 0.95, Color(CREAM, col.a))
		draw_line(at, at + Vector2(0.0, -r * 0.7), Color(INK, col.a), 2.5)
		draw_line(at, at + Vector2(r * 0.5, r * 0.2), red, 2.5)
	else:
		for pass_i in 2:
			var pts := PackedVector2Array()
			for k in 10:
				pts.append(at + Vector2.from_angle(-PI * 0.5 + float(k) * PI / 5.0) * r * (1.45 if pass_i == 0 else 1.1) * (1.0 if k % 2 == 0 else 0.5))
			draw_colored_polygon(pts, Color(INK, col.a) if pass_i == 0 else gold)
	_say(Vector2(at.x + r * 1.7, c.y + float(size) * 0.42), number, HORIZONTAL_ALIGNMENT_LEFT, 260.0, size, col, edge)

func _draw_takedown_banner() -> void:
	if takedown_banner_timer <= 0.0:
		return
	var a := clampf(takedown_banner_timer / 0.35, 0.0, 1.0)
	_say(Vector2(60.0, _hud_h() + 52.0), takedown_banner_text, HORIZONTAL_ALIGNMENT_CENTER, W - 120.0, 34, Color(SUN, a), true)
	_say(Vector2(60.0, _hud_h() + 84.0), takedown_banner_sub, HORIZONTAL_ALIGNMENT_CENTER, W - 120.0, 20, Color(CREAM, a), true)

# How far along the road you are: a strip under the score, the same size as the ones on the left.
func _draw_road_strip(box: Rect2) -> void:
	_pixel_box(box, INK.darkened(0.35), CREAM, 3.0)
	var from := box.position.x + 6.0
	var to := box.end.x - 6.0
	var y := box.position.y + 6.0
	for i in 4: # the flag at the end
		draw_rect(Rect2(to - 8.0 + float(i % 2) * 4.0, y + float(i >> 1) * 5.0, 4.0, 5.0), CREAM if i == 0 or i == 3 else INK_SOFT)
	to -= 10.0
	var here := lerpf(from, to, clampf(leg_share(distance), 0.0, 1.0))
	draw_rect(Rect2(from, y + 3.0, maxf(1.0, here - from), 4.0), MIST)
	if not duel.versus:
		draw_rect(Rect2(lerpf(from, to, boss_at) - 1.5, y, 3.0, 10.0), CORAL)
	duel.draw_progress(from, to, y)
	draw_rect(Rect2(here - 3.0, y, 6.0, 10.0), _current_car()["accent_color"] if _is_ev() else SUN)

# The part of a shape left of a line. Points on the line are kept once, so the result can always be filled.
func _clip_poly_left(pts: PackedVector2Array, clip_x: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		if a.x <= clip_x:
			out.append(a)
		if (a.x < clip_x and b.x > clip_x) or (a.x > clip_x and b.x < clip_x):
			out.append(a.lerp(b, (clip_x - a.x) / (b.x - a.x)))
	return out

func _make_heart_poly(cx: float, cy: float, sz: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(cx, cy + sz * 0.65),
		Vector2(cx - sz * 0.62, cy - sz * 0.05),
		Vector2(cx - sz * 0.56, cy - sz * 0.42),
		Vector2(cx - sz * 0.28, cy - sz * 0.56),
		Vector2(cx, cy - sz * 0.26),
		Vector2(cx + sz * 0.28, cy - sz * 0.56),
		Vector2(cx + sz * 0.56, cy - sz * 0.42),
		Vector2(cx + sz * 0.62, cy - sz * 0.05),
	])

func _draw_heart_shape(cx: float, cy: float, sz: float, col: Color, fill := 1.0) -> void:
	var hp := _make_heart_poly(cx, cy, sz)
	draw_colored_polygon(hp, INK_SOFT)
	if fill > 0.03: # drains from right to left
		var clipped := _clip_poly_left(hp, cx + sz * 0.62 * (clampf(fill, 0.0, 1.0) * 2.0 - 1.0))
		if clipped.size() >= 3:
			draw_colored_polygon(clipped, col)

func _draw_top_bar_hud() -> void:
	var vp := _vp()
	var ox := _ox()
	draw_rect(Rect2(-ox, 0.0, vp.x, _hud_h()), INK)
	draw_rect(Rect2(-ox, _hud_h() - 4.0, vp.x, 4.0), CREAM)
	draw_set_transform(Vector2(ox, safe_top), 0.0, Vector2.ONE) # below the camera cut-out

	# Left: life over battery or fuel, two strips of the same size
	var life := Rect2(44.0, 13.0, 136.0, 22.0)
	draw_colored_polygon(_make_heart_poly(28.0, 24.5, 19.0), CORAL)
	_pixel_box(life, INK.darkened(0.35), CREAM, 3.0)
	var left := clampf(hearts / MAX_HEARTS, 0.0, 1.0)
	if left > 0.0: # drains from right to left
		draw_rect(Rect2(life.position + Vector2(6.0, 6.0), Vector2(maxf(2.0, 124.0 * left), 10.0)), CORAL)

	var b := Rect2(44.0, 41.0, 136.0, 22.0)
	_draw_energy_mark(Vector2(28.0, 52.0))
	_pixel_box(b, INK.darkened(0.35), Color("#4ade80") if regen_active else CREAM, 3.0)
	var bars := 0 if energy <= 0.5 else ceili(energy / 25.0)
	var col := Color("#5fd068")
	if bars <= 1:
		col = CORAL if sin(wave_time * 14.0) > 0.0 else SUN
	elif bars == 2:
		col = SUN
	for i in bars:
		draw_rect(Rect2(b.position.x + 6.0 + float(i) * 32.0, b.position.y + 6.0, 28.0, 10.0), Color("#a7f3ae") if regen_active and i == bars - 1 else col)

	# Middle: speed, in the unit on the road signs of this country
	_say(Vector2(200.0, 44.0), str(_shown_speed()), HORIZONTAL_ALIGNMENT_CENTER, 140.0, 35, CREAM)
	_say(Vector2(200.0, 63.0), "MPH" if mph else "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 140.0, 15, MIST)

	if long_view_timer > 0.0:
		draw_rect(Rect2(0.0, HUD_H - 4.0, W * clampf(long_view_timer / LONG_VIEW_DURATION, 0.0, 1.0), 4.0), Color("#38d6e8"))

	# Right: score over the road, a mirror of the left
	_say(Vector2(360.0, 32.0), "%06d" % score, HORIZONTAL_ALIGNMENT_CENTER, 136.0, 24, SUN)
	_draw_road_strip(Rect2(360.0, 41.0, 136.0, 22.0))
	if state == State.PLAYING or state == State.BOSS_INTRO:
		tap_buttons["pause"] = Rect2(484.0, safe_top, 64.0, 76.0)
		draw_rect(Rect2(504.0, 26.5, 7.0, 23.0), CREAM)
		draw_rect(Rect2(517.0, 26.5, 7.0, 23.0), CREAM)
	_set_ui_transform()

# A small bolt for electric, a drop for gas.
func _draw_energy_mark(c: Vector2) -> void:
	var pts := PackedVector2Array()
	if _is_ev():
		for p: Vector2 in [Vector2(3, -11), Vector2(-7, 2), Vector2(-1, 2), Vector2(-3, 11), Vector2(7, -3), Vector2(1, -3)]:
			pts.append(c + p)
	else:
		pts.append(c + Vector2(0, -11))
		for k in 9:
			pts.append(c + Vector2(0, 3) + Vector2.from_angle(-0.45 + float(k) * (PI + 0.9) / 8.0) * 7.5)
	draw_colored_polygon(pts, SUN)

# ─── LOOK ─────────────────────────────────────────────────────────────────────

const INK := Color("#1a2340")
const INK_SOFT := Color("#2d3a5f")
const SPLASH_SAND := Color("#f1d59a")
const CREAM := Color("#fff3d6")
const CORAL := Color("#ff6b4a")
const SUN := Color("#ffc94d")
const TEAL := Color("#1fb5a8")
const MIST := Color("#a9b8d6")
const SUNSET: Array[Color] = [Color("#fff3d6"), Color("#ffe49a"), Color("#ffc94d"), Color("#ffa24a"), Color("#ff7f4a"), Color("#f8604f"), Color("#d94a63")]

# Pixel letters. Same order as draw_string: `pos` is the left end of the base line.
func _say(pos: Vector2, text: String, align: int, w: float, size: int, col: Color, edge := false) -> void:
	text = text.to_upper()
	var px := PixelFont.fit(text, size, w)
	var tw := float(text.length()) * 8.0 * px - px
	var x := pos.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x += (w - tw) * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x += w - tw
	var at := Vector2(snappedf(x, 0.5), snappedf(pos.y - 7.0 * px, 0.5))
	if edge:
		var dark := Color(INK, col.a)
		for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(1, 2), Vector2(0, 2)]:
			letters.put(self, at + d * px, text, px, dark)
	letters.put(self, at, text, px, col)

# A box with stepped corners, like a tile in an old arcade game.
func _pixel_box(rect: Rect2, fill: Color, border: Color, step := 4.0) -> void:
	draw_rect(rect.grow_individual(-step, 0.0, -step, 0.0), border)
	draw_rect(rect.grow_individual(0.0, -step, 0.0, -step), border)
	var inner := rect.grow(-step)
	draw_rect(inner.grow_individual(-step, 0.0, -step, 0.0), fill)
	draw_rect(inner.grow_individual(0.0, -step, 0.0, -step), fill)

func _draw_button(id: String, rect: Rect2, label: String, bg: Color, fg := Color.WHITE, _border := Color.WHITE, font_size := 20) -> void:
	tap_buttons[id] = rect
	_pixel_box(Rect2(rect.position + Vector2(0.0, 5.0), rect.size), bg.darkened(0.45), INK)
	_pixel_box(rect, bg, INK)
	draw_rect(Rect2(rect.position.x + 8.0, rect.position.y + 4.0, rect.size.x - 16.0, 3.0), bg.lightened(0.28))
	var px := PixelFont.fit(label, font_size, rect.size.x - 20.0)
	_say(Vector2(rect.position.x + 10.0, rect.position.y + (rect.size.y + 7.0 * px) * 0.5), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 20.0, font_size, fg)

# One disc that fills up from the bottom. Full colour means ready.
func _draw_nitro() -> void:
	if state != State.PLAYING and state != State.COUNTDOWN and state != State.BOSS_INTRO:
		return
	var c := _nitro_center()
	var ready_now := boost >= 25.0 or boosting
	var r := 40.0
	draw_circle(c + Vector2(0.0, 5.0), r + 5.0, Color(INK, 0.35))
	draw_circle(c, r + 5.0, CREAM if ready_now else INK_SOFT)
	draw_circle(c, r, INK)
	if not duel.versus: # the rage meter: a ring around it
		draw_arc(c, r + 13.0, -PI * 0.5, PI * 1.5, 48, Color(INK, 0.55), 9.0)
		if rage > 0.5:
			var hot := CORAL if rage_time <= 0.0 else CORAL.lerp(SUN, 0.5 + 0.5 * sin(wave_time * 16.0))
			draw_arc(c, r + 13.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(rage / 100.0, 0.0, 1.0), 48, hot, 6.0)
	var top := r - 2.0 * r * clampf(boost / 100.0, 0.0, 1.0) # height of the fill, from +r (empty) to -r (full)
	if top < r - 1.0:
		var half := acos(clampf(top / r, -1.0, 1.0))
		var fill := PackedVector2Array()
		for k in 25:
			var a := PI * 0.5 - half + 2.0 * half * float(k) / 24.0
			fill.append(c + Vector2.from_angle(a) * (r - 0.5))
		draw_colored_polygon(fill, CORAL if boosting else (SUN if ready_now else SUN.darkened(0.45)))
	var bolt := PackedVector2Array()
	for p: Vector2 in BOLT:
		bolt.append(c + p * 1.15)
	draw_colored_polygon(bolt, CREAM)
	bolt.append(bolt[0])
	draw_polyline(bolt, INK, 3.0)

# Every column has its own drop, which starts somewhere new each time, so no strings form.
func _draw_rain() -> void:
	if not _style().has("rain"):
		return
	var vp := _vp()
	var columns := int(vp.x / 11.0)
	var wide := (vp.x + 30.0) / float(columns)
	for i in columns:
		var t := wave_time * (0.72 + 0.16 * fposmod(float(i) * 0.381966, 1.0)) + float(i) * 0.618034
		var turn := floorf(t)
		var x := (float(i) + fposmod(sin(turn * 12.9898 + float(i) * 78.233) * 43758.5453, 1.0)) * wide - _ox()
		var y := (t - turn) * (vp.y + 50.0) - 30.0
		draw_line(Vector2(x, y), Vector2(x - 3.0, y + 20.0), Color(0.88, 0.94, 1.0, 0.28), 1.6)

func _draw_stat_bars(x: float, y: float, vals: Array, col: Color) -> void:
	for i in vals.size():
		var by := y + float(i) * 9.0
		draw_rect(Rect2(x, by, 72.0, 4.5), Color(0.16, 0.22, 0.3, 0.9))
		draw_rect(Rect2(x, by, 72.0 * float(vals[i]), 4.5), col)

func _draw_level_stars(cx: float, cy: float, count: int, r: float) -> void:
	for i in 3:
		_draw_star(cx + float(i - 1) * r * 2.5, cy, r, i < count)

func _draw_wordmark(ty: float) -> void:
	for line: Array in [["ROAD", 0.0], ["RAGER", 80.0]]:
		var word: String = line[0]
		var at := Vector2((W - (float(word.length()) * 8.0 - 1.0) * 10.0) * 0.5, ty + float(line[1]))
		for d: Vector2 in [Vector2(-5, 0), Vector2(5, 0), Vector2(0, -5), Vector2(0, 5), Vector2(-5, 10), Vector2(5, 10), Vector2(0, 14)]:
			letters.put(self, at + d, word, 10.0, INK)
		letters.put_striped(self, at, word, 10.0, SUNSET)

# Start-up: the truck drives across, then the screen lifts away. The still part is also the
# boot picture (icons/splash.png, made by tools/draw_splash.gd), so one runs into the other.
const INTRO_TIME := 1.5
const INTRO_LIFT := 0.25

func _draw_intro() -> void:
	var lift := 1.0 - clampf(intro / INTRO_LIFT, 0.0, 1.0)
	var top := -_vp().y * lift * lift
	_draw_splash(top)
	var gone := clampf((INTRO_TIME - intro) / (INTRO_TIME - INTRO_LIFT), 0.0, 1.0)
	_draw_splash_truck(lerpf(-_ox() - 40.0, W + _ox() + 40.0, gone), top)
	_draw_version(top)

func _draw_splash(top: float) -> void:
	var full := _full_rect()
	var cy := _vp().y * 0.5 + top
	draw_rect(Rect2(full.position + Vector2(0.0, top), full.size), SPLASH_SAND)
	_draw_wordmark(cy - 200.0)
	draw_rect(Rect2(full.position.x, cy + 30.0, full.size.x, 48.0), INK)
	draw_rect(Rect2(full.position.x, cy + 33.0, full.size.x, 42.0), Color("#434853"))
	for i in range(floori(full.position.x / 30.0) - 1, ceili(full.end.x / 30.0) + 1):
		draw_rect(Rect2(float(i) * 30.0 + 8.0, cy + 53.0, 14.0, 2.0), CREAM)

func _draw_splash_truck(x: float, top: float) -> void:
	var car: Dictionary = GameData.CARS["volt_hatch"]
	car_scale = 0.36
	_draw_car_shape(x, _vp().y * 0.5 + top + 54.0, 60.0, 108.0, car["body_color"], car["accent_color"], PI * 0.5, true, true, "cyber", true)
	car_scale = 1.0
	_set_ui_transform()

func _draw_version(top := 0.0) -> void:
	_say(Vector2(0.0, _vp().y - 28.0 + top), "V" + str(ProjectSettings.get_setting("application/config/version", "")), HORIZONTAL_ALIGNMENT_CENTER, W, 14, CREAM, true)

func _draw_title_overlay(_pal: Dictionary) -> void:
	var cy := _vp().y * 0.5
	_draw_wordmark(cy - 392.0)

	if on_web:
		var way := Rect2(0.0, safe_top, 72.0, 68.0) # small to look at, easy to hit
		tap_buttons["leave"] = way
		for pass_i in 2: # a pixel arrow: dark edge first, then the arrow
			for k in 5:
				var dot := Rect2(way.position + Vector2(17.0 + absf(float(k) - 2.0) * 4.0, 18.0 + float(k) * 4.0), Vector2(7.0, 4.0))
				draw_rect(dot.grow(2.0) if pass_i == 0 else dot, INK if pass_i == 0 else CREAM)

	# Two cars on the road. Tap one.
	for side in 2:
		var ev := side == 0
		var car: Dictionary = GameData.CARS["volt_hatch" if ev else "pony_gt"]
		var on := car_id == ("volt_hatch" if ev else "pony_gt")
		var rect := Rect2(66.0 if ev else 278.0, cy - 206.0, 196.0, 214.0)
		tap_buttons["pick_ev" if ev else "pick_gas"] = rect
		var sway := bend_at(cy - 118.0) # they follow the road
		var turn := -atan((bend_at(cy - 88.0) - bend_at(cy - 148.0)) / 60.0)
		var x := rect.get_center().x + sway
		var big := 1.32 if on else 1.0
		_draw_car_shape(x, cy - 118.0 + (sin(wave_time * 5.0) * 1.5 if on else 0.0), 42.0 * big, 76.0 * big, car["body_color"], car["accent_color"], turn, true, ev, "cyber" if ev else "muscle", true, on)
		if on:
			gift.draw_bow(x, cy - 118.0 + sin(wave_time * 5.0) * 1.5, turn, big * 1.1)
		if not on:
			draw_rect(Rect2(x - 26.0, cy - 160.0, 58.0, 90.0), Color(_style()["road"], 0.5))
		_say(Vector2(rect.position.x + sway, cy - 34.0), "EV" if ev else "GAS", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 24 if on else 18, SUN if on else MIST, true)

	# The next stretch of road
	var lv: Dictionary = GameData.road(level)
	var strip := Rect2(124.0, cy + 34.0, 292.0, 104.0)
	tap_buttons["map"] = strip
	_say(Vector2(strip.position.x, strip.position.y + 46.0), str(lv["name"]), HORIZONTAL_ALIGNMENT_CENTER, strip.size.x, 27, CREAM, true)
	_draw_level_stars(W * 0.5, strip.position.y + 72.0, save.level_stars(level), 10.0)
	for go in 2:
		if _beside(-1 if go == 0 else 1) < 0:
			continue
		var box := Rect2(56.0 if go == 0 else 424.0, cy + 50.0, 60.0, 72.0)
		tap_buttons["lvl_prev" if go == 0 else "lvl_next"] = box
		var c := box.get_center()
		var d := -1.0 if go == 0 else 1.0
		draw_colored_polygon(PackedVector2Array([c + Vector2(17.0 * d, 0.0), c + Vector2(-13.0 * d, -22.0), c + Vector2(-13.0 * d, 22.0)]), INK)
		draw_colored_polygon(PackedVector2Array([c + Vector2(11.0 * d, 0.0), c + Vector2(-9.0 * d, -15.0), c + Vector2(-9.0 * d, 15.0)]), CREAM)

	var two_up: bool = duel.available()
	_draw_button("start", Rect2(56.0, cy + 162.0, 292.0 if two_up else 428.0, 88.0), "RACE", CORAL, CREAM, INK, 44)
	if two_up:
		_draw_button("vs_open", Rect2(360.0, cy + 162.0, 124.0, 88.0), "2P", TEAL, CREAM, INK, 34)
	var aside := 46.0 if account != null else 0.0
	_draw_sound_button(Rect2(190.0 - aside, cy + 274.0, 68.0, 60.0))
	gift.draw_button(Rect2(282.0 - aside, cy + 274.0, 68.0, 60.0))
	if account != null:
		account.draw_button(Rect2(328.0, cy + 274.0, 68.0, 60.0))
	_draw_version()
	if updates != null and updates.newest != "": # one quiet line, no pop-up
		var note := Rect2(130.0, cy + 350.0, 280.0, 48.0)
		tap_buttons["update"] = note
		_pixel_box(note.grow_individual(0.0, -5.0, 0.0, -5.0), INK, SUN, 3.0)
		_say(Vector2(note.position.x + 14.0, note.get_center().y + 6.0), "UPDATE TO " + updates.newest, HORIZONTAL_ALIGNMENT_CENTER, 252.0, 15, SUN)

func _draw_sound_button(box: Rect2) -> void:
	_draw_button("sound_open", box, "", INK_SOFT)
	var c := box.get_center()
	var col := CREAM if sfx.enabled else MIST
	draw_rect(Rect2(c.x - 17.0, c.y - 6.0, 8.0, 12.0), col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -6), c + Vector2(1, -15), c + Vector2(1, 15), c + Vector2(-10, 6)]), col)
	if sfx.enabled:
		draw_rect(Rect2(c.x + 6.0, c.y - 5.0, 4.0, 10.0), col)
		draw_rect(Rect2(c.x + 13.0, c.y - 11.0, 4.0, 22.0), col)
	else:
		draw_line(c + Vector2(6, -8), c + Vector2(18, 8), CORAL, 4.0)
		draw_line(c + Vector2(18, -8), c + Vector2(6, 8), CORAL, 4.0)

# Where a place on the map of Africa lands on the screen.
func _map_spot(at: Vector2) -> Vector2:
	return Vector2(142.0 + at.x * 7.2, _vp().y * 0.5 + 6.0 - at.y * 7.2)

# The qualifier waits in the open Atlantic, everything else is a real place.
func _level_spot(i: int) -> Vector2:
	if i < GameData.QUALIFIERS:
		return Vector2(32.0 + 53.0 * float(i), _vp().y * 0.5 + 216.0)
	return _map_spot(GameData.road(i)["at"])

func _map_shape(points: Array[Vector2]) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points.size(): # corners cut once, so that the coast looks drawn by hand
		out.append(_map_spot(points[i].lerp(points[i - 1], 0.22)))
		out.append(_map_spot(points[i].lerp(points[(i + 1) % points.size()], 0.22)))
	return out

func _draw_flight(from: Vector2, to: Vector2, ready: bool) -> void:
	var over := (from + to) * 0.5 + Vector2(0.0, 70.0)
	var col := CORAL if ready else Color(INK, 0.4)
	for k in range(1, 24):
		draw_circle(from.bezier_interpolate(over, over, to, float(k) / 24.0), 2.2, col)
	if not ready:
		return
	var t := fmod(wave_time * 0.07, 1.0)
	var at := from.bezier_interpolate(over, over, to, t)
	draw_set_transform(at, (from.bezier_interpolate(over, over, to, t + 0.01) - at).angle(), Vector2.ONE)
	for part: Array in [[Color(INK, 0.25), Vector2(3.0, 5.0)], [CREAM, Vector2.ZERO]]:
		var o: Vector2 = part[1]
		draw_line(o + Vector2(-11.0, 0.0), o + Vector2(11.0, 0.0), part[0], 5.0)
		draw_colored_polygon(PackedVector2Array([o + Vector2(4.0, 0.0), o + Vector2(-5.0, -12.0), o + Vector2(-9.0, -12.0), o + Vector2(-3.0, 0.0), o + Vector2(-9.0, 12.0), o + Vector2(-5.0, 12.0)]), part[0])
		draw_line(o + Vector2(-10.0, -5.0), o + Vector2(-10.0, 5.0), part[0], 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _open_map(which := 0) -> void:
	state = State.MAP
	map_season = clampi(which if which > 0 else GameData.season(level), 1, GameData.SEASONS.size())

func _draw_map() -> void:
	map_season = clampi(map_season, 1, GameData.SEASONS.size())
	var stops := GameData.roads_of(map_season, false)
	var trips := GameData.roads_of(map_season, true)
	var here: Array[int] = stops + trips
	var cy := _vp().y * 0.5
	var sea := Color("#1d6f8c")
	draw_rect(_full_rect(), sea)
	for k in 26: # a few small waves
		var at := Vector2(fposmod(float(k) * 211.0, W + 2.0 * _ox()) - _ox(), fposmod(float(k) * 137.0, _vp().y))
		draw_rect(Rect2(snappedf(at.x + sin(wave_time * 0.8 + float(k)) * 4.0, 1.0), at.y, 14.0, 2.0), sea.lightened(0.16))
	for shape: Array[Vector2] in [GameData.AFRICA, GameData.MADAGASCAR]:
		var land := _map_shape(shape)
		var shore := land.duplicate()
		shore.append(land[0])
		draw_polyline(shore, Color("#3fa3ad"), 15.0)
		draw_polyline(shore, CREAM, 6.0)
		draw_colored_polygon(land, Color("#e3bf7f"))
	draw_colored_polygon(_map_shape(GameData.RAINFOREST), Color("#c3b56e"))
	draw_polyline(_map_shape(GameData.NILE).slice(1, -1), Color("#3fa3ad"), 3.0)
	draw_colored_polygon(_map_shape(GameData.LAKE), Color("#3fa3ad"))

	var total := 0
	for i in here:
		total += save.level_stars(i)
	_say(Vector2(0.0, cy - 332.0), str(GameData.SEASONS[map_season - 1]), HORIZONTAL_ALIGNMENT_CENTER, W, 42, SUN, true)
	_say(Vector2(0.0, cy - 302.0), "SEASON %d" % map_season, HORIZONTAL_ALIGNMENT_CENTER, W, 16, CREAM, true)
	for go in 2:
		var to := map_season - 1 + 2 * go
		if to < 1 or to > GameData.SEASONS.size():
			continue
		var c := Vector2(46.0 if go == 0 else W - 46.0, cy - 338.0)
		tap_buttons["season_prev" if go == 0 else "season_next"] = Rect2(c - Vector2(34.0, 30.0), Vector2(68.0, 60.0))
		var d := -1.0 if go == 0 else 1.0
		draw_colored_polygon(PackedVector2Array([c + Vector2(17.0 * d, 0.0), c + Vector2(-13.0 * d, -22.0), c + Vector2(-13.0 * d, 22.0)]), INK)
		draw_colored_polygon(PackedVector2Array([c + Vector2(11.0 * d, 0.0), c + Vector2(-9.0 * d, -15.0), c + Vector2(-9.0 * d, 15.0)]), CREAM)

	# The road: asphalt as far as you have come, dots where it goes next
	for k_stop in stops.size() - 1:
		var i := stops[k_stop]
		var on := stops[k_stop + 1]
		var way := PackedVector2Array([_level_spot(i)])
		for bend: Vector2 in GameData.BENDS.get(i, []):
			way.append(_map_spot(bend))
		way.append(_level_spot(on))
		if save.level_open(on):
			draw_polyline(way, CREAM, 11.0)
			draw_polyline(way, Color("#4a5163"), 7.0)
		else:
			for k in range(1, way.size()):
				draw_dashed_line(way[k - 1], way[k], Color(INK, 0.55), 4.0, 6.0)

	for i in trips: # side trips: a dirt track inland
		var from := _level_spot(int(GameData.road(i)["from"]))
		if GameData.road(i).has("fly"): # over the ocean, by plane
			_draw_flight(from, _level_spot(i), save.level_open(i))
		elif save.level_open(i):
			draw_line(from, _level_spot(i), CREAM, 8.0)
			draw_line(from, _level_spot(i), Color("#a8703c"), 4.5)
		else:
			draw_dashed_line(from, _level_spot(i), Color(INK, 0.4), 3.0, 6.0)

	for i in here:
		var p := _level_spot(i)
		var trip := GameData.is_trip(i)
		if not save.level_open(i):
			_pixel_box(Rect2(p - Vector2(13.0, 13.0), Vector2(26.0, 26.0)), INK_SOFT, INK, 3.0)
			draw_arc(p + Vector2(0.0, -2.0), 4.0, PI, TAU, 8, MIST, 2.5)
			draw_rect(Rect2(p.x - 6.0, p.y - 2.0, 12.0, 8.0), MIST)
			continue
		var won: int = save.level_stars(i)
		var half := 18.0 if trip else 22.0
		var box := Rect2(p - Vector2(half, half), Vector2(half, half) * 2.0)
		tap_buttons["lvl_%d" % i] = Rect2(p - Vector2(22.0, 22.0), Vector2(44.0, 44.0))
		if i == level:
			_pixel_box(box.grow(1.0), CREAM, CREAM)
		_pixel_box(box.grow(-2.0), CORAL if won == 0 else Color("#8a5a9c") if trip else TEAL, INK, 3.0)
		_say(Vector2(box.position.x, p.y + 3.0), GameData.road_tag(i), HORIZONTAL_ALIGNMENT_CENTER, half * 2.0 + 2.0, 18, CREAM)
		_draw_level_stars(p.x, p.y + 11.0, won, 4.5)
		if save.has_medal(i):
			_draw_medal(p + Vector2(half - 3.0, 3.0 - half), 9.0, true)

	# The stop you are at, in the open Atlantic
	var lv: Dictionary = GameData.road(level)
	_say(Vector2(16.0, cy + 86.0), ("SIDE TRIP " if GameData.is_trip(level) else "STOP ") + GameData.road_tag(level), HORIZONTAL_ALIGNMENT_LEFT, 190.0, 15, SUN, true)
	_say(Vector2(16.0, cy + 112.0), str(lv["place"]), HORIZONTAL_ALIGNMENT_LEFT, 190.0, 22, CREAM, true)
	_say(Vector2(16.0, cy + 134.0), str(lv["country"]), HORIZONTAL_ALIGNMENT_LEFT, 190.0, 15, CREAM, true)
	_draw_star(26.0, cy + 160.0, 10.0, true)
	_say(Vector2(44.0, cy + 167.0), "%d/%d" % [total, here.size() * 3], HORIZONTAL_ALIGNMENT_LEFT, 150.0, 18, CREAM, true)
	_draw_goal(Vector2(W * 0.5 + 14.0, cy + 280.0), lv["goal"], 22, CREAM, true)
	_draw_medal(Vector2(W * 0.5 - 98.0, cy + 280.0), 11.0, save.has_medal(level))
	_draw_button("title", Rect2(56.0, cy + 318.0, 150.0, 70.0), "BACK", INK_SOFT, CREAM, INK, 22)
	_draw_button("endless", Rect2(222.0, cy + 318.0, 262.0, 70.0), "ENDLESS", CORAL, CREAM, INK, 30)
	if int(save.data["best_endless_m"]) > 0:
		_say(Vector2(222.0, cy + 414.0), "BEST %.1f KM" % (float(save.data["best_endless_m"]) / 1000.0), HORIZONTAL_ALIGNMENT_CENTER, 262.0, 15, SUN, true)
	_say(Vector2(0.0, _vp().y - 28.0), "ROADS FROM OPENSTREETMAP", HORIZONTAL_ALIGNMENT_CENTER, W, 14, Color(CREAM, 0.7), true)

# ─── SOUND PANEL ──────────────────────────────────────────────────────────────

func _open_sound() -> void:
	sound_panel = true
	sfx.set_suspended(false) # so that you hear what you change
	sfx.set_engine(false, 0.0, true, false)
	if state == State.TITLE:
		sfx.set_music(SoundFX.MusicMode.SCENIC)

func _close_sound() -> void:
	if not sound_panel:
		return
	sound_panel = false
	slider_held = ""
	slider_finger = -1
	save.save_data()
	if state == State.TITLE:
		sfx.set_music(SoundFX.MusicMode.NONE)
	elif state == State.PAUSED:
		sfx.set_suspended(true)

func _use_volumes() -> void:
	sfx.music_volume = clampf(float(save.data["music_volume"]) / 10.0, 0.0, 1.0)
	sfx.effects_volume = clampf(float(save.data["effects_volume"]) / 10.0, 0.0, 1.0)

func _slider_rect(id: String) -> Rect2:
	return Rect2(96.0, _vp().y * 0.5 + (-76.0 if id == "music_volume" else 24.0), 348.0, 60.0)

# Ten blocks. The left edge of the track means silent.
func _slide(id: String, x: float) -> void:
	var to := clampi(ceili((x - 116.0) / 30.8), 0, 10)
	if to == int(save.data[id]) and sfx.enabled:
		return
	save.data[id] = to
	if not sfx.enabled:
		_toggle_sound()
	_use_volumes()
	if id == "effects_volume":
		sfx.play_star()

func _sound_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position - Vector2(_ox(), 0.0)
		if not event.pressed:
			if event.index == slider_finger:
				slider_finger = -1
				slider_held = ""
				save.save_data()
			return
		for id: String in ["music_volume", "effects_volume"]:
			if slider_finger == -1 and _slider_rect(id).has_point(pos):
				slider_finger = event.index
				slider_held = id
				_slide(id, pos.x)
				return
		_handle_ui_tap(event.position)
	elif event is InputEventScreenDrag and event.index == slider_finger:
		_slide(slider_held, event.position.x - _ox())
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE, KEY_P]:
		_close_sound()

func _draw_sound_panel() -> void:
	tap_buttons.clear() # nothing behind the panel can be pressed
	var cy := _vp().y * 0.5
	draw_rect(_full_rect(), Color(INK, 0.6))
	_pixel_box(Rect2(70.0, cy - 178.0, 400.0, 370.0), INK, CREAM)
	_say(Vector2(70.0, cy - 118.0), "SOUND", HORIZONTAL_ALIGNMENT_CENTER, 400.0, 34, SUN)
	for id: String in ["music_volume", "effects_volume"]:
		var r := _slider_rect(id)
		var on := int(save.data[id]) if sfx.enabled else 0
		_say(Vector2(116.0, r.position.y + 14.0), "MUSIC" if id == "music_volume" else "EFFECTS", HORIZONTAL_ALIGNMENT_LEFT, 200.0, 16, CREAM)
		for i in 10:
			draw_rect(Rect2(116.0 + float(i) * 30.8, r.position.y + 24.0, 26.0, 26.0), (TEAL if id == "music_volume" else CORAL) if i < on else INK_SOFT)
	_draw_button("sound_toggle", Rect2(96.0, cy + 106.0, 164.0, 62.0), "QUIET", INK_SOFT if sfx.enabled else CORAL, CREAM, INK, 22)
	_draw_button("sound_done", Rect2(280.0, cy + 106.0, 164.0, 62.0), "OK", CORAL if sfx.enabled else INK_SOFT, CREAM, INK, 22)

func _draw_pause_overlay(_pal: Dictionary) -> void:
	var cy := _vp().y * 0.5
	draw_rect(_full_rect(), Color(INK, 0.6))
	_pixel_box(Rect2(86.0, cy - 190.0, 368.0, 392.0), INK, CREAM)
	_say(Vector2(86.0, cy - 118.0), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, 368.0, 38, SUN)
	_draw_button("resume", Rect2(116.0, cy - 84.0, 308.0, 84.0), "GO", CORAL, CREAM, INK, 40)
	if not duel.versus:
		_draw_button("retry", Rect2(116.0, cy + 20.0, 308.0, 62.0), "RESTART", INK_SOFT, CREAM, INK, 22)
	_draw_sound_button(Rect2(116.0, cy + 102.0, 76.0, 66.0))
	_draw_button("menu", Rect2(204.0, cy + 102.0, 220.0, 66.0), "HOME", INK_SOFT, CREAM, INK, 22)

func _draw_result_overlay() -> void:
	var cy := _vp().y * 0.5
	var won := state == State.WIN
	draw_rect(_full_rect(), Color(INK, 0.6))
	if duel.versus:
		won = duel.verdict != "LOSE"
	var goal: Dictionary = {} if endless or duel.versus else level_rules.get("goal", {})
	_pixel_box(Rect2(46.0, cy - 268.0, W - 92.0, 520.0 if goal.is_empty() else 556.0), INK, SUN if won else CORAL)
	if not goal.is_empty():
		_draw_medal(Vector2(W * 0.5 - 98.0, cy + 256.0), 13.0, medal and result_time > 1.2)
		_draw_goal(Vector2(W * 0.5 + 14.0, cy + 256.0), goal, 22, SUN if medal else MIST)

	var title: String = duel.result_title() if duel.versus else "FINISH!" if won else (fail_reason if fail_reason != "" else "OUT")
	if not duel.versus:
		_say(Vector2(66.0, cy - 228.0), "ENDLESS" if endless else "%s %s" % [GameData.road_tag(level), GameData.road(level)["name"]], HORIZONTAL_ALIGNMENT_CENTER, W - 132.0, 16, MIST)
	_say(Vector2(66.0, cy - 176.0), title, HORIZONTAL_ALIGNMENT_CENTER, W - 132.0, 46, SUN if won else CORAL)
	var order: bool = duel.pack and duel.place > 0 # everyone in their place, instead of stars
	if order:
		duel.draw_standings(cy)
	elif endless:
		_say(Vector2(66.0, cy - 88.0), "%.1f KM" % (total_distance() / 1000.0), HORIZONTAL_ALIGNMENT_CENTER, W - 132.0, 58, CREAM)
		_say(Vector2(66.0, cy - 52.0), "%s   ROAD %d" % [_road()["place"], leg + 1], HORIZONTAL_ALIGNMENT_CENTER, W - 132.0, 16, MIST)
	for i in 0 if endless or order else 3:
		var pop := clampf((result_time - _star_time(i)) / 0.16, 0.0, 1.0)
		var lit := stars[i] and pop > 0.0
		var sx := W * 0.5 + float(i - 1) * 100.0
		_draw_star(sx, cy - 118.0, 34.0 + (12.0 * (1.0 - pop) if lit else 0.0), lit)
		_draw_star_goal(i, sx, cy - 62.0, CREAM if stars[i] else Color("#6b7aa0"))
	_say(Vector2(66.0, cy - 2.0), "%06d" % score, HORIZONTAL_ALIGNMENT_CENTER, W - 132.0, 40, CREAM)
	var note := "BEST %.1f KM   KO %d" % [float(save.data["best_endless_m"]) / 1000.0, takedowns] if endless else "%.1f KM   KO %d" % [distance / 1000.0, takedowns]
	if duel.versus and endless:
		note = "%d:%02d   KO %d" % [int(run_time / 60.0), int(run_time) % 60, takedowns]
	if won and not endless and not duel.versus and _new_trip() >= 0:
		_say(Vector2(66.0, cy + 26.0), "NEW SIDE TRIP ON THE MAP!", HORIZONTAL_ALIGNMENT_CENTER, W - 132.0, 18, SUN)
	elif bool(last_run_summary.get("new_best", false)):
		_say(Vector2(66.0, cy + 26.0), "NEW BEST!", HORIZONTAL_ALIGNMENT_CENTER, W - 132.0, 18, TEAL.lightened(0.2))
	else:
		_say(Vector2(66.0, cy + 26.0), note, HORIZONTAL_ALIGNMENT_CENTER, W - 132.0, 18, MIST)

	var left := Rect2(76.0, cy + 156.0, 188.0, 66.0)
	var right := Rect2(276.0, cy + 156.0, 188.0, 66.0)
	var big := Rect2(76.0, cy + 50.0, 388.0, 84.0)
	if duel.versus:
		if duel.connected() and duel.verdict != "" and not duel.my_ready:
			_draw_button("retry", big, "AGAIN", CORAL, CREAM, INK, 36)
		elif duel.verdict != "":
			_say(Vector2(66.0, cy + 100.0), ("WAITING FOR THE OTHERS" if duel.pack else "WAITING FOR FRIEND") if duel.connected() else ("ALL LEFT" if duel.pack else "FRIEND LEFT"), HORIZONTAL_ALIGNMENT_CENTER, W - 132.0, 20, SUN)
		_draw_button("menu", Rect2(170.0, cy + 156.0, 200.0, 66.0), "HOME", INK_SOFT, CREAM, INK, 22)
	elif won and not endless and (_next_stop() > level or scenes.due(level)):
		_draw_button("next", big, "NEXT", CORAL, CREAM, INK, 40)
		_draw_button("retry", left, "AGAIN", INK_SOFT, CREAM, INK, 22)
		_draw_button("menu", right, "HOME", INK_SOFT, CREAM, INK, 22)
	else:
		_draw_button("retry", big, "AGAIN", CORAL, CREAM, INK, 40)
		_draw_button("map", left, "MAP", INK_SOFT, CREAM, INK, 22)
		_draw_button("menu", right, "HOME", INK_SOFT, CREAM, INK, 22)

# ─── ICONS (shapes, not font symbols, so they look the same on every device) ──

func _draw_star(cx: float, cy: float, r: float, lit: bool) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var ang := -PI * 0.5 + float(k) * PI / 5.0
		pts.append(Vector2(cx, cy) + Vector2(cos(ang), sin(ang)) * (r if k % 2 == 0 else r * 0.46))
	draw_colored_polygon(pts, Color("#facc15") if lit else Color(0.16, 0.21, 0.3))
	pts.append(pts[0])
	draw_polyline(pts, Color("#fef08a") if lit else Color(0.3, 0.37, 0.48), 1.6)

# A coin on a ribbon.
func _draw_medal(c: Vector2, r: float, lit: bool) -> void:
	var tail := CORAL if lit else INK_SOFT
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.8, -r * 1.6), c + Vector2(-r * 0.1, -r * 1.6), c + Vector2(r * 0.5, 0.0), c + Vector2(-r * 0.3, 0.0)]), tail)
	draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.8, -r * 1.6), c + Vector2(r * 0.1, -r * 1.6), c + Vector2(-r * 0.5, 0.0), c + Vector2(r * 0.3, 0.0)]), tail.darkened(0.15))
	draw_circle(c, r + 2.0, INK)
	draw_circle(c, r, SUN if lit else Color("#46527a"))
	draw_circle(c, r * 0.55, Color("#ffe49a") if lit else INK_SOFT)

# What earns each star: chequered flag, boss skull-car, three hearts.
func _draw_star_goal(i: int, cx: float, cy: float, col: Color) -> void:
	match i:
		0:
			for row in 3:
				for c in 4:
					if (row + c) % 2 == 0:
						draw_rect(Rect2(cx - 10.0 + float(c) * 5.0, cy - 8.0 + float(row) * 5.0, 5.0, 5.0), col)
			draw_line(Vector2(cx - 11.0, cy - 9.0), Vector2(cx - 11.0, cy + 11.0), col, 2.0)
		1:
			draw_rect(Rect2(cx - 7.0, cy - 9.0, 14.0, 20.0), col)
			draw_rect(Rect2(cx - 5.0, cy - 4.0, 10.0, 5.0), Color("#0f172a"))
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 9.0, cy - 9.0), Vector2(cx - 9.0, cy - 15.0), Vector2(cx - 4.0, cy - 11.0), Vector2(cx, cy - 16.0), Vector2(cx + 4.0, cy - 11.0), Vector2(cx + 9.0, cy - 15.0), Vector2(cx + 9.0, cy - 9.0)]), Color("#ef4444"))
		2:
			# the life strip, still three fifths full
			draw_rect(Rect2(cx - 22.0, cy - 7.0, 44.0, 14.0), col, false, 2.0)
			draw_rect(Rect2(cx - 19.0, cy - 4.0, 23.0, 8.0), col)

func _draw_countdown() -> void:
	var beat := fmod(countdown_timer, 0.5) / 0.5
	var size := int(lerpf(84.0, 120.0, beat))
	var y := player_y - 190.0
	_say(Vector2(0.0, y), str(ceili(countdown_timer / 0.5)), HORIZONTAL_ALIGNMENT_CENTER, W, size, Color.WHITE)

# First two races only: a thumb shows drag, then the nitro button. No words.
func _draw_first_race_hint() -> void:
	if state != State.PLAYING or int(save.data["runs"]) >= 2 or run_time > 9.0:
		return
	var t := fmod(run_time, 4.5)
	var fade := clampf(minf(t, 4.5 - t) / 0.4, 0.0, 1.0)
	var base := Vector2(W * 0.5, minf(player_y + 160.0, _vp().y - 90.0))
	var col := Color(1.0, 1.0, 1.0, 0.85 * fade)
	if run_time < 4.5:
		for k in 4:
			var d := Vector2.RIGHT.rotated(float(k) * PI * 0.5)
			var tip := base + d * 62.0
			var side := Vector2(-d.y, d.x) * 9.0
			draw_colored_polygon(PackedVector2Array([tip, tip - d * 13.0 + side, tip - d * 13.0 - side]), col)
		_draw_thumb(base + Vector2(sin(t * 3.2) * 30.0, 0.0), fade)
	else:
		base = _nitro_center()
		var beat := fmod(t, 1.1)
		for k in 2:
			var age := beat - float(k) * 0.2
			if age > 0.0 and age < 0.5:
				draw_arc(base, 46.0 + age * 70.0, 0.0, TAU, 32, Color(0.4, 0.92, 1.0, (0.5 - age) * 1.8 * fade), 3.0)
		_draw_thumb(base + Vector2(14.0, 14.0), fade)

func _draw_thumb(p: Vector2, fade: float) -> void:
	draw_circle(p, 22.0, Color(1.0, 1.0, 1.0, 0.28 * fade))
	draw_arc(p, 22.0, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.9 * fade), 2.6)
