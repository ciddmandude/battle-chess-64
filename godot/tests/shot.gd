# Pictures for checking by eye: godot --path . --script res://tests/shot.gd -- out.png "fen" e2e4 0.5,1.0,2.0
# Lays the frames of one move side by side. Without a move, shows the starting screen.
extends SceneTree
var g: Game
func _initialize() -> void: run()
func run() -> void:
	var a := OS.get_cmdline_user_args()
	g = load("res://main.tscn").instantiate()
	g.persist = false
	root.add_child(g)
	g.battle.fx.sound_on = false
	g.set_process(false)
	await process_frame
	g.fights = true; g.flip = true
	g.new_game(Rules.from_fen(a[1]) if a.size() > 1 and a[1] != "" else Rules.start())
	if a.size() < 4:
		if a.size() > 2: g.choose(Rules.square(a[2]))
		await snap(); await snap()
		(await snap()).save_png(a[0]); quit(); return
	var m := g.find_move(Rules.square(a[2].substr(0, 2)), Rules.square(a[2].substr(2, 2)), {"q": "queen", "r": "rook", "b": "bishop", "n": "knight"}.get(a[2].substr(4, 1), ""))
	g.commit(m)
	var times := a[3].split(",")
	var t := 0.0
	var sheet: Image = null
	var i := 0
	for x in times:
		while t < float(x) - 1e-4: g.advance(1 / 30.0); t += 1 / 30.0
		await snap()
		var im := await snap()
		im.resize(400, 250, Image.INTERPOLATE_BILINEAR)
		if sheet == null: sheet = Image.create(1200, 250 * ceili(times.size() / 3.0), false, im.get_format())
		sheet.blit_rect(im, Rect2i(0, 0, 400, 250), Vector2i((i % 3) * 400, (i / 3) * 250)); i += 1
	sheet.save_png(a[0]); quit()
func snap() -> Image:
	g.fit(); g.port.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await process_frame
	return root.get_texture().get_image()
