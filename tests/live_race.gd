extends "res://tests/run_tests.gd"
# Whole races in real time through the live relay: two copies of the game, each in its own socket.
# Not part of run_all.sh, because it needs the internet and two minutes:
#   MEET=code|any HOME=$(mktemp -d) godot --headless --path . -s tests/live_race.gd

func _initialize() -> void:
	call_deferred("_race")

func _race() -> void:
	OS.set_environment("RR_NO_WIFI", "1")
	var g: Array = []
	for i in 2:
		var m := Main.instantiate()
		root.add_child(m)
		m.set_process(false)
		m.sfx.enabled = false
		m.duel.my_id = 2000 + i + randi() % 80
		m.duel.open_lobby()
		g.append(m)
	var a: Node = g[0]
	var b: Node = g[1]
	var any: bool = OS.get_environment("MEET") == "any"
	if any:
		a.duel.tap("vs_any")
		b.duel.tap("vs_any")
	else:
		a.duel.tap("vs_new")
		ok(await wait_for(func(): return a.duel.share_url() != "", 8.0, g), "a link to share")
		print("LIVE ", a.duel.share_url())
		ok(b.duel.join_link(a.duel.share_url().get_slice("#", 1).left(4)), "the friend opens it")
	ok(await wait_for(func(): return a.duel.versus and b.duel.versus, 15.0, g), "the race starts")
	var gaps: Array[float] = []
	var clocks: Array[float] = []
	var lost := false
	var start := Time.get_ticks_msec()
	var last := start
	while Time.get_ticks_msec() - start < 200000 and (a.duel.verdict == "" or b.duel.verdict == ""):
		var now := Time.get_ticks_msec()
		var dt := minf(0.05, float(now - last) / 1000.0)
		last = now
		for m in g:
			if m.state == m.State.PLAYING:
				drive(m)
			m._process(dt)
			if not sane(m):
				ok(false, "impossible state")
		if a.duel.link == null or b.duel.link == null:
			lost = lost or a.duel.verdict == "" or b.duel.verdict == ""
		elif a.state == a.State.PLAYING and b.state == b.State.PLAYING and not a.duel.rival.is_empty():
			gaps.append(absf(a.duel.rival_at() - b.distance))
			clocks.append(absf(a.duel.clock - b.duel.clock))
		await create_timer(0.012).timeout
	gaps.sort()
	clocks.sort()
	ok(not lost, "the connection holds")
	ok(a.duel.verdict != "" and b.duel.verdict != "", "both hear how it ended")
	ok([a.duel.verdict, b.duel.verdict] in [["WIN", "LOSE"], ["LOSE", "WIN"]], "one story: %s / %s" % [a.duel.verdict, b.duel.verdict])
	if gaps.size() > 10:
		ok(gaps[gaps.size() / 2] < 10.0, "the rival is where they should be")
		print("LIVE %s seconds %d verdicts %s/%s rival off by m middle %.1f worst %.1f clock middle %.3f repairs %d/%d" % ["any" if any else "code", (Time.get_ticks_msec() - start) / 1000, a.duel.verdict, b.duel.verdict, gaps[gaps.size() / 2], gaps[-1], clocks[clocks.size() / 2], a.repairs, b.repairs])
	for m in g:
		m._go_home()
		done(m)
	print("RESULT live failures ", fails)
	quit(1 if fails > 0 else 0)
