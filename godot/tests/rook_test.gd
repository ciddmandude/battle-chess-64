# The rook's head must never turn on its body, in any move or blend, also while walking and stopping. Pictures: idle, walk, victory, alert.
extends SceneTree
func _initialize() -> void: run()
func run() -> void:
	var g: Game = load("res://main.tscn").instantiate()
	g.persist = false
	root.add_child(g)
	await process_frame
	g.set_process(false); g.battle.fx.sound_on = false; g.new_game(Rules.from_fen("4k3/8/8/8/8/8/8/R3K3 w - - 0 1"))
	var a: Actor = g.cast[g.now().board[0].id]
	var worst := 0.0
	var n := 0
	for c in a.clips:
		a.play(c)
		for i in 90:
			a.position.z += 0.06 if i < 45 else 0.0 # moves off and stops, so the body tips
			a.update(1 / 30.0); worst = maxf(worst, a.head.rotation.length()); n += 1
		a.position = Game.where(0)
	print("%s   rook's head: %d frames, %d moves, largest turn %.5f" % ["ok" if worst == 0 else "FAIL", n, a.clips.size(), worst])
	for i in 90: g.battle.step(1 / 30.0, []) # let the dust settle
	g.battle.fresh(a); g.battle.reveal(a, true)
	var sheet := Image.create(1600, 1000, false, Image.FORMAT_RGBA8)
	var k := 0
	for s in [["idle", 0.25], ["idle", 0.75], ["walk", 0.25], ["victory", 0.3]]:
		a.play(s[0], 0); a.t = a.clip.dur * s[1]; a.update(0.0001)
		a.position = Game.where(0); a.rotation.y = 0
		g.fit(); g.battle.camera.position = a.position + Vector3(1.2, 1.7, 3.6); g.battle.camera.look_at(a.position + Vector3(0, 0.8, 0))
		for i in 2: g.port.render_target_update_mode = SubViewport.UPDATE_ONCE; await RenderingServer.frame_post_draw
		var im := g.port.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8); im.resize(800, 500)
		sheet.blit_rect(im, Rect2i(0, 0, 800, 500), Vector2i(k % 2 * 800, k / 2 * 500)); k += 1
	sheet.save_png(OS.get_cmdline_user_args()[0])
	quit(0 if worst == 0 else 1)
