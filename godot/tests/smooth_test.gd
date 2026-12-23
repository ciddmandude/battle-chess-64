# Does the picture stay smooth while it thinks? godot --path . --script res://tests/smooth_test.gd -- out.png
extends SceneTree
func _initialize() -> void: run()
func run() -> void:
	var g: Game = load("res://main.tscn").instantiate()
	g.persist = false
	root.add_child(g)
	await process_frame
	g.battle.fx.sound_on = false
	g.opponent("hard", "blue")
	g.new_game(Rules.from_fen("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"))
	for i in 60: await process_frame
	g.commit(g.find_move(Rules.square("a2"), Rules.square("a3"))); g.skip()
	var gaps := []
	var t0 := Time.get_ticks_usec()
	var last := t0
	while g.brain != null:
		await process_frame
		var t := Time.get_ticks_usec()
		gaps.append((t - last) / 1000.0); last = t
	gaps.sort()
	print("ok   answered in %.1f s; %d frames, usual gap %.1f ms, worst %.1f ms" % [(last - t0) / 1e6, gaps.size(), gaps[gaps.size() / 2], gaps[-1]])
	print("     slowest: ", gaps.slice(-4))
	while g.busy: await process_frame
	g.opponent("hard", "red")
	g.new_game(Rules.from_fen("k7/8/1K6/8/8/8/8/7R w - - 0 1"))
	while g.over.is_empty() or g.busy: await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
