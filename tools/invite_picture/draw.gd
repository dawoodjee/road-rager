extends SceneTree
func _initialize() -> void:
	await process_frame
	var vp := SubViewport.new()
	vp.size = Vector2i(1200, 2133)
	vp.size_2d_override = Vector2i(540, 960)
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var m = load("res://scenes/Main.tscn").instantiate()
	m.set_script(load(OS.get_environment("SCR")))
	vp.add_child(m)
	m.set_process(false)
	m.sfx.enabled = false
	m.intro = 0.0
	for k in [0, 3, 6]:
		m.level = k
		m._show_title_look()
		m.wave_time = 1.3
		for f in 4:
			m.queue_redraw()
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/i%d.png" % [OS.get_environment("OUT"), k])
	quit()
