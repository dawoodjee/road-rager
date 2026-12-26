extends SceneTree
# Draws the gift for the website: box and lid apart, three wrappings, see-through behind.
# OUT=<folder> godot --path games/01-road-rager -s tools/gift_pictures/draw.gd
const Gift := preload("res://scripts/gift.gd")
const PX := 10.0
class Easel extends Node2D:
	var lid := false
	var which := 0
	func _draw() -> void:
		if lid:
			Gift.draw_lid(self, Vector2(12.0, 11.0) * PX, PX, which)
		else:
			Gift.draw_base(self, Vector2(12.0, 16.0) * PX, PX, which)

func _initialize() -> void:
	await process_frame
	for i in 3:
		for lid: bool in [false, true]:
			var vp := SubViewport.new()
			vp.transparent_bg = true
			vp.size = Vector2i(240, 110 if lid else 160)
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(vp)
			var easel := Easel.new()
			easel.lid = lid
			easel.which = i
			vp.add_child(easel)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s%d.png" % [OS.get_environment("OUT"), "lid" if lid else "box", i + 1])
			vp.queue_free()
	quit()
