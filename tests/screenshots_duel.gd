extends SceneTree
# OUT=/some/folder godot --path . --resolution 432x960 -s tests/screenshots_duel.gd
const FakeLink := preload("res://tests/fake_link.gd")
var out := OS.get_environment("OUT")

func snap(m: Node, id: String) -> void:
	m.queue_redraw()
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, id])

func run_both(g: Array, seconds: float) -> void:
	for i in int(seconds * 60.0):
		for m in g:
			m.energy = maxf(m.energy, 50.0)
			if m.state == m.State.PAUSED: # another window took focus
				m.state = m.State.PLAYING
			m._process(1.0 / 60.0)

func _initialize() -> void:
	await process_frame
	load("res://scripts/duel.gd").lan_targets.assign(["127.0.0.1:9"])
	OS.set_environment("RR_RELAY", "ws://127.0.0.1:9")
	seed(5)
	var g: Array = []
	for i in 2:
		var m: Node = load("res://scenes/Main.tscn").instantiate()
		root.add_child(m)
		m.set_process(false)
		m.sfx.enabled = false
		m.car_id = ["volt_hatch", "pony_gt"][i]
		g.append(m)
	g[1].visible = false
	var m: Node = g[0]
	await snap(m, "d1_title")
	m.duel.open_lobby()
	await snap(m, "d2_choose")
	m.duel.tap("vs_wifi")
	await snap(m, "d3_wifi_empty")
	m.duel.link.found = {34: {"ip": "", "port": 1, "udp": 1, "car": 1, "age": 0.0}, 77: {"ip": "", "port": 1, "udp": 1, "car": 0, "age": 0.0}}
	await snap(m, "d4_wifi_found")
	m.duel.leave()
	m.duel.phase = m.duel.Phase.TYPE
	m.duel.typed = "KR"
	await snap(m, "d5_type")
	var relay = m.duel.NetRelay.new()
	relay.code = "KRTX"
	relay.is_host = true
	m.duel.link = relay
	m.duel.phase = m.duel.Phase.CODE
	await snap(m, "d6_code")
	m.duel.link = null
	var links := FakeLink.pair(3, 0.02, 0.01, 0.0)
	for i in 2:
		g[i].state = g[i].State.LOBBY
		g[i].duel.meet(links[i])
	run_both(g, 0.7)
	await snap(m, "d7_meet")
	run_both(g, 1.3)
	await snap(m, "d8_countdown")
	run_both(g, 4.0)
	g[1].distance = m.distance + 5.0
	g[1].player_x = 300.0
	m.player_x = 210.0
	run_both(g, 0.4)
	await snap(m, "d9_race")
	g[1].distance += 160.0
	run_both(g, 0.6)
	await snap(m, "d10_gap")
	g[1].distance = 7000.0
	m.distance = 7499.5
	m.hearts = 4.0
	run_both(g, 1.8)
	await snap(m, "d11_win")
	links[1].close()
	run_both([m], 0.5)
	await snap(m, "d12_left")
	quit()
