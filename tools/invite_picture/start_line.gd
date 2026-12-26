extends "res://scripts/main.gd"
var show_cars := true
func _draw() -> void:
	_set_world_transform()
	_draw_environment(_pal())
	_off_bend()
	var y := 470.0
	for i in 26: # the start line
		for k in 2:
			var w := (ROAD_RIGHT - ROAD_LEFT - 16.0) / 26.0
			draw_rect(Rect2(ROAD_LEFT + 8.0 + w * i, y + 9.0 * k, w, 9.0), INK if (i + k) % 2 == 0 else CREAM)
	Duel.LobbyUI.car(self, 208.0, 540.0, 0, GameData.CARS["volt_hatch"]["body_color"], 0.0)
	Duel.LobbyUI.car(self, 332.0, 540.0, 1, GameData.CARS["pony_gt"]["body_color"], 0.0)
