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
	m.save.data["levels"] = "3323210"
	m._pick_level(3)
	await snap(m, "1_title")
	m._pick_level(0)
	m.state = m.State.MAP
	await snap(m, "2_map")
	m._start_run(5)
	run_for(m, 4.0)
	await snap(m, "3_race")
	m._pause()
	await snap(m, "4_pause")
	m._pick_level(4)
	m._start_run(8)
	run_for(m, 9.0)
	await snap(m, "5_rain")
	m._pick_level(5)
	m._start_run(6)
	m.distance = m.stage_len * m.boss_at
	run_for(m, 0.5)
	await snap(m, "6_boss_card")
	run_for(m, 4.5)
	await snap(m, "7_boss")
	m.boss_defeated = true
	m.hearts = 4.2
	m.distance = m.stage_len - 0.1
	run_for(m, 6.0)
	await snap(m, "8_win")
	m._pick_level(3)
	m._start_run(9)
	run_for(m, 6.0)
	m._take_damage(9.0)
	run_for(m, 6.0)
	await snap(m, "9_out")
	m._go_home()
	m.duel.open_lobby()
	await snap(m, "10_lobby")
	quit()
