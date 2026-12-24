extends Node
# Plays the game by itself through real touches, to look for crashes on a real phone.
# Only in debug builds, and only while the file user://soak.txt exists. It uses its own save folder,
# so nobody's scores are touched. Every 10 seconds it prints a line that starts with SOAK.

const FLAG := "user://soak.txt"
const SAVES := "user://soak/"

var m: Node
var r := RandomNumberGenerator.new()
var thumb := Vector2.ZERO
var down := false
var act_in := 1.0
var tap_in := 1.0
var log_in := 10.0
var up_time := 0.0
var races := 0
var ended := 0
var pauses := 0
var worst_ms := 0.0
var frames := 0
var was := -1
var stuck := 0.0

static func wanted() -> bool:
	return OS.is_debug_build() and FileAccess.file_exists(FLAG)

func _init(main: Node) -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)
	m = main
	r.randomize()

func _touch(on: bool, at: Vector2, index := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = on
	e.position = at
	m._input(e)

func _drag(to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = to
	e.relative = to - thumb
	thumb = to
	m._input(e)

func _process(delta: float) -> void:
	up_time += delta
	frames += 1
	worst_ms = maxf(worst_ms, delta * 1000.0)
	log_in -= delta
	if log_in <= 0.0:
		log_in = 10.0
		print("SOAK up=%d races=%d ended=%d pauses=%d fps=%d worst_ms=%d mem_mb=%.1f objects=%d state=%d hearts=%.1f dist=%d" % [int(up_time), races, ended, pauses, frames / 10, int(worst_ms), OS.get_static_memory_usage() / 1048576.0, int(Performance.get_monitor(Performance.OBJECT_COUNT)), m.state, m.hearts, int(m.distance)])
		frames = 0
		worst_ms = 0.0
	if m.state != was:
		if m.state == m.State.WIN or m.state == m.State.EMPTY:
			ended += 1
		if was == m.State.TITLE and m.state == m.State.PLAYING:
			races += 1
		was = m.state
		stuck = 0.0
	stuck += delta
	if stuck > 180.0:
		print("SOAK STUCK in state %d" % m.state)
		stuck = 0.0
	if m.state == m.State.PLAYING:
		_play(delta)
	else:
		_press_something(delta)

func _play(delta: float) -> void:
	act_in -= delta
	if not down:
		down = true
		thumb = Vector2(r.randf_range(0.25, 0.75), r.randf_range(0.8, 0.92)) * Vector2(m._vp())
		_touch(true, thumb)
	# Follow the emptiest lane, badly.
	var best := 0
	var best_room := -1.0
	for lane in 4:
		var room := 900.0
		for tc in m.traffic:
			if absf(float(tc["x"]) - m._lane_center(lane)) < 40.0 and float(tc["y"]) < m.player_y + 40.0:
				room = minf(room, m.player_y - float(tc["y"]))
		room -= absf(m._lane_center(lane) - m.player_x) * 0.6
		if room > best_room:
			best_room = room
			best = lane
	var pull := clampf((m._lane_center(best) - m.player_x) * 0.12, -9.0, 9.0)
	_drag(thumb + Vector2(pull + r.randf_range(-2.0, 2.0), 0.0))
	if act_in > 0.0:
		return
	act_in = r.randf_range(0.2, 1.4)
	match r.randi_range(0, 11):
		0, 1, 2:
			_touch(true, Vector2(80.0, m._vp().y * 0.8), 1) # second finger: nitro
			_touch(false, Vector2(80.0, m._vp().y * 0.8), 1)
		3:
			_touch(false, thumb)
			down = false
		4:
			_drag(thumb + Vector2(r.randf_range(-160.0, 160.0), r.randf_range(-120.0, 120.0)))
		5:
			if r.randf() < 0.08:
				pauses += 1
				m._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
				down = false

func _press_something(delta: float) -> void:
	down = false
	tap_in -= delta
	if tap_in > 0.0:
		return
	tap_in = r.randf_range(0.25, 0.9)
	var ids: Array = m.tap_buttons.keys()
	if ids.is_empty():
		return
	var id: String = str(ids[r.randi_range(0, ids.size() - 1)])
	for go: String in ["retry", "next", "start"]:
		if m.tap_buttons.has(go) and r.randf() < 0.45:
			id = go
	if m.tap_buttons.has("resume") and r.randf() < 0.85: # most races should reach the boss and the finish
		id = "resume"
	if m.state == m.State.LOBBY and r.randf() < 0.3 and m.tap_buttons.has("menu"):
		id = "menu"
	var at: Vector2 = (m.tap_buttons[id] as Rect2).get_center() + Vector2(m._ox(), 0.0)
	_touch(true, at)
	_touch(false, at)
