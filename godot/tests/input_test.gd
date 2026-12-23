# Plays with real mouse and keyboard events. godot --path . --script res://tests/input_test.gd
extends SceneTree
var g: Game
var bad := 0
func _initialize() -> void: run()
func check(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("ok   " if ok else "FAIL ", what)
func at(s: String, height := 0.0) -> Vector2: # a square's place on screen
	var p := g.battle.camera.unproject_position(Game.where(Rules.square(s)) + Vector3(0, height, 0))
	return p / Vector2(g.port.size) * g.size
func click(p: Vector2, to := Vector2.INF) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = p if down or to == Vector2.INF else to; e.global_position = e.position
		root.push_input(e, true)
		if down and to != Vector2.INF:
			var m := InputEventMouseMotion.new()
			m.position = to; m.global_position = to; m.relative = to - p; root.push_input(m, true)
	await process_frame
func nudge() -> void: # a resting hand on the mouse must not disturb the keyboard marker
	var m := InputEventMouseMotion.new()
	jitter = -jitter; m.position = at("h6") + Vector2(jitter, 0); m.global_position = m.position; m.relative = Vector2(jitter, 0); root.push_input(m, true)
var jitter := 1.0
func key(k: Key) -> void:
	nudge()
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k; e.pressed = down; root.push_input(e, true)
	await process_frame
func skip() -> void:
	g.skip(); await process_frame
func move(a: String, b: String) -> void:
	await click(at(a, 0.6)); await click(at(b)); await skip()
func find_button(n: Node, text: String) -> Button:
	if n is Button and n.text == text.to_upper() and n.is_visible_in_tree(): return n
	for c in n.get_children():
		var f := find_button(c, text)
		if f: return f
	return null
func press(text: String) -> void:
	var b := find_button(g, text)
	if b == null: check("button " + text, false); return
	await click(g.frame.get_global_transform() * b.get_global_rect().get_center())
func run() -> void:
	g = load("res://main.tscn").instantiate()
	g.persist = false
	root.add_child(g)
	root.mouse_passthrough = true # keeps the real mouse out of the test
	for i in 5: await process_frame
	g.battle.fx.sound_on = false; g.fights = true; g.flip = true; g.title.slots = [-1, -1]; g.new_game()
	for i in 5: await process_frame
	await click(at("e2", 0.6)); check("click picks up a pawn", g.chosen == Rules.square("e2"))
	await click(at("e5")); check("illegal square is refused", g.moves.is_empty() and g.chosen == -1)
	await click(at("e2", 0.6)); await click(at("e4")); check("click moves it", g.texts == ["e4"] and g.busy)
	await skip(); check("the board turns to Red", not g.busy and g.seat_now == "red")
	await move("d7", "d5"); check("Red's reply from the turned board", g.texts == ["e4", "d5"])
	await click(at("e4", 0.6)); await click(at("d5", 0.6)); check("clicking a piece's body captures it", g.texts.size() == 3 and g.texts[-1] == "exd5")
	await key(KEY_SPACE); check("Space does not skip a fight", g.busy); await skip()
	await key(KEY_ESCAPE); await press("Take back move"); check("Undo brings the pawn back", g.texts.size() == 2 and g.now().board[Rules.square("d5")] != null and g.now().turn == "blue")
	var o := g.orbit
	await click(at("e5"), at("e5") + Vector2(150, 40)); check("dragging turns the view and plays nothing", g.orbit != o and g.texts.size() == 2)
	g.sit(); await key(KEY_UP); check("arrow keys show a marker on the king", g.cursor == Rules.square("e1"))
	for k in [KEY_UP, KEY_LEFT, KEY_ENTER]: await key(k)
	check("Enter picks up d2", g.chosen == Rules.square("d2"))
	for k in [KEY_UP, KEY_UP, KEY_ENTER]:
		if k == KEY_ENTER and "stray" in OS.get_cmdline_user_args(): # someone moves the real mouse just now
			var m := InputEventMouseMotion.new()
			m.position = at("b5"); m.global_position = m.position; root.push_input(m, true)
			g.board_input(m)
		await key(k)
	await skip()
	if g.texts[-1] != "d4": print("     marker %d, picked %d, mouse over %d" % [g.cursor, g.chosen, g.pointed])
	check("Enter places it on d4", g.texts[-1] == "d4")
	await key(KEY_ESCAPE); await press("New game"); check("New game asks first", g.ui.page == "leave")
	await press("Keep playing"); await press("Resume"); check("Keep it keeps the game", g.texts.size() == 3 and g.ui.page == "")
	g.new_game(Rules.from_fen("8/P6k/8/8/8/8/8/K7 w - - 0 1")); await process_frame
	await click(at("a7", 0.6)); await click(at("a8")); check("promotion asks", g.ui.asking())
	await press("Knight"); check("promotes to a knight", g.texts == ["a8=N"])
	await skip()
	g.new_game(Rules.from_fen("7k/8/5KQ1/8/8/8/8/8 w - - 0 1")); await process_frame
	await click(at("g6", 0.6)); await click(at("g7")); check("the bar does not give the ending away", g.busy and not g.over.is_empty() and not g.ui.marker.visible)
	await skip(); check("then it tells the result", g.ui.marker.visible and g.ui.say.text == "Checkmate! Player 1 wins"); check("checkmate shows the result", g.ui.page == "over" and g.ui.heading.text == "Player 1 wins!")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	root.size = Vector2i(700, 560)
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].replace(".png", "_small.png"))
	quit(bad)
