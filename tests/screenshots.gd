extends SceneTree
# OUT=/some/folder godot --path . --resolution 432x960 -s tests/screenshots.gd
var out := OS.get_environment("OUT")

func snap(m: Node, id: String) -> void:
	m.queue_redraw()
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, id])

func run_for(m: Node, seconds: float) -> void:
	for i in int(seconds * 60.0):
		m.energy = maxf(m.energy, 45.0)
		if m.state == m.State.PAUSED: # another window took focus
			m.state = m.prev_play_state
		m._process(1.0 / 60.0)

func _initialize() -> void:
	await process_frame
	seed(5)
	var m: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.sfx.enabled = false
	m.fx_rng.seed = 5
	m._seed_roadside()
	await snap(m, "1_title")
	m._start_run(5)
	run_for(m, 1.6)
	await snap(m, "2_hint_drag")
	run_for(m, 3.6)
	await snap(m, "3_hint_boost")
	run_for(m, 8.0)
	m._pause()
	m._resume()
	m._process(0.05)
	await snap(m, "4_countdown")
	m.style_mode = "SYNTH"
	m._start_run(8)
	m.long_view_timer = 9.0
	run_for(m, 6.0)
	await snap(m, "5_night_drone")
	m.style_mode = "VECTOR"
	m._start_run(6)
	m.distance = 6000.0
	run_for(m, 0.5)
	await snap(m, "6_boss_card")
	run_for(m, 4.5)
	await snap(m, "7_boss")
	m.boss_defeated = true
	m.hearts = 4.2
	m.distance = 7499.9
	run_for(m, 2.0)
	await snap(m, "8_win")
	quit()
