# Castling as a player does it. godot --path . --script res://tests/castle_test.gd -- out.png
extends SceneTree
var g: Game
var bad := 0
const OPEN := "r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R %s KQkq - 0 1"
func _initialize() -> void: run()
func check(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("ok   " if ok else "FAIL ", what)
func click(s: String, height: float) -> void:
	var p := g.ui.board.global_position + g.battle.camera.unproject_position(Game.where(Rules.square(s)) + Vector3(0, height, 0)) / Vector2(g.port.size) * g.ui.board.size
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = p; e.global_position = p; root.push_input(e, true)
	for i in 2: await process_frame
func deal(fen: String) -> void:
	g.new_game(Rules.from_fen(fen))
	for i in 3: await process_frame
func run() -> void:
	g = load("res://main.tscn").instantiate()
	g.persist = false
	root.add_child(g)
	root.mouse_passthrough = true
	await process_frame
	g.battle.fx.sound_on = false; g.title.slots = [-1, -1]
	for c in [["w", "e1", "g1", "h1", "O-O", 0.6], ["w", "e1", "c1", "a1", "O-O-O", 0.6], ["b", "e8", "g8", "h8", "O-O", 0.6], ["b", "e8", "c8", "a8", "O-O-O", 0.6]]:
		await deal(OPEN % c[0]); g.seat_now = g.now().turn; g.sit(); await process_frame
		await click(c[1], 0.6)
		if c[2] == "g1":
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
		await click(c[2], 0.0); check("%s: king, then its square %s" % [c[4], c[2]], g.texts == [c[4]])
		g.skip()
		await deal(OPEN % c[0]); g.seat_now = g.now().turn; g.sit(); await process_frame
		await click(c[1], 0.6); await click(c[3], 0.6); check("%s: king, then the rook on %s" % [c[4], c[3]], g.texts == [c[4]])
		g.skip()
	for c in [["the king or that rook has moved", "4k3/8/8/8/8/8/8/R3K2R w Q - 0 1"], ["pieces are in between", "4k3/8/8/8/8/8/8/4K1NR w K - 0 1"],
		["out of check", "4k3/8/8/8/4r3/8/8/4K2R w K - 0 1"], ["the king would cross or enter check", "4kr2/8/8/8/8/8/8/4K2R w K - 0 1"]]:
		await deal(c[1]); await click("e1", 0.6); await click("h1", 0.6)
		check("told why: " + c[0], g.moves.is_empty() and g.ui.hint.visible and g.ui.hint.text.contains(c[0]) and g.chosen == 7)
	await deal(OPEN % "w"); g.title.slots = [20, -9]; g.title.pads = [20]; g.show_cursor() # and with a controller
	for w in ["ok", "right", "right", "right", "ok"]: g.act(20, w)
	check("controller: A on the king, A on the rook", g.texts == ["O-O"])
	g.skip(); check("rook and king stand right, note gone", g.now().board[5].type == "rook" and g.now().board[6].type == "king" and g.note == "")
	await deal("r3k2r/8/8/8/8/8/8/4K2R w K - 0 1"); g.title.slots = [-1, -9]; g.opponent("easy", "blue"); await click("e1", 0.6); await click("h1", 0.6); check("against the computer too", g.texts.size() > 0 and g.texts[0].begins_with("O-O"))
	quit(bad)
