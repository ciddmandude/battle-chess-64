# Title screen, joining, controllers and menus with made-up controllers 20-22. godot --path . --script res://tests/title_test.gd -- out_folder
extends SceneTree
var g: Game
var bad := 0
func _initialize() -> void: run()
func check(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("ok   " if ok else "FAIL ", what)
func tap(dev: int, b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = dev; e.button_index = b; e.pressed = down; root.push_input(e, true)
	await process_frame
func stick(dev: int, axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = dev; e.axis = axis; e.axis_value = v; root.push_input(e, true)
	await process_frame
func key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k; e.pressed = down; root.push_input(e, true)
	await process_frame
func click(p: Vector2) -> void: # a place on the screen
	p = g.frame.to_window(p)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = p; e.global_position = p; root.push_input(e, true)
	await process_frame
func click_box(i: int) -> void: await click(g.title.boxes[i].get_global_rect().position + Vector2(12, 9))
func settle() -> void: g.title.lock = 0 # skip the short wait after joining
func snap(name_: String) -> void:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + name_ + ".png")
func goto(dev: int, s: String) -> void: # walk the marker to a square with the arrows, from Blue's or Red's side
	for n in 20:
		var d := Vector2i((Rules.square(s) & 7) - (g.cursor & 7), (Rules.square(s) >> 3) - (g.cursor >> 3)) * (1 if g.seat_now == "blue" else -1)
		if d == Vector2i.ZERO: return
		await tap(dev, (JOY_BUTTON_DPAD_RIGHT if d.x > 0 else JOY_BUTTON_DPAD_LEFT) if d.x != 0 else (JOY_BUTTON_DPAD_UP if d.y > 0 else JOY_BUTTON_DPAD_DOWN))
func run() -> void:
	g = load("res://main.tscn").instantiate()
	g.persist = false
	root.add_child(g)
	root.mouse_passthrough = true # keeps the real mouse out of the test
	await process_frame
	g.battle.fx.sound_on = false
	g.title.pads = []; g.begin(); g.to_title(); g.title.level = "easy" # leave real controllers and saves out of it
	var t := g.title
	for i in 5: await process_frame
	check("starts on the title", t.visible and not g.playing and not t.joining and t.items[0].disabled and t.at == 1)
	check("in the order asked for", t.items.map(func(b): return b.text) == ["CONTINUE", "NEW GAME", "NETWORK GAME", "SETTINGS", "QUIT"])
	await snap("t0")
	settle(); await tap(22, JOY_BUTTON_DPAD_DOWN); check("a controller moves down", t.at == 2)
	await tap(22, JOY_BUTTON_A); check("Network game opens", g.ui.page == "net"); await tap(22, JOY_BUTTON_B); check("B closes it", g.ui.page == "" and not t.joining)
	settle(); await tap(22, JOY_BUTTON_DPAD_DOWN)
	await tap(22, JOY_BUTTON_A); check("and opens Settings", g.ui.page == "settings")
	await tap(22, JOY_BUTTON_DPAD_RIGHT); check("changes a setting", not g.fights)
	await tap(22, JOY_BUTTON_A); await tap(22, JOY_BUTTON_B); check("and backs out", g.fights and g.ui.page == "" and not t.joining)
	settle(); await tap(22, JOY_BUTTON_DPAD_UP); await tap(22, JOY_BUTTON_DPAD_UP); await tap(22, JOY_BUTTON_A); check("New game opens the joining screen", t.joining and not g.playing and t.starts[0].disabled)
	settle(); await tap(22, JOY_BUTTON_B); check("B with nobody joined goes back", not t.joining)
	settle(); await key(KEY_ENTER); check("Enter opens it too", t.joining)
	settle(); await key(KEY_ENTER); check("cannot start with nobody", not g.playing)
	t.pads = []
	await click_box(0); check("click joins Player 1", t.slots == [-1, -9])
	await snap("t1")
	await click_box(1); check("one box for the mouse: it moves", t.slots == [-9, -1])
	await click_box(1); check("click again backs out", t.slots == [-9, -9])
	await click_box(0); await key(KEY_ESCAPE); check("Esc backs out", t.slots == [-9, -9])
	await key(KEY_ESCAPE); check("Esc again goes back to the menu", not t.joining)
	t.gather(true)
	await tap(20, JOY_BUTTON_A); check("A in the middle does not join", t.slots == [-9, -9] and 20 in t.pads)
	await tap(20, JOY_BUTTON_DPAD_RIGHT); check("right points at Player 2", t.aims[20] == 1)
	await tap(21, JOY_BUTTON_X); await stick(21, JOY_AXIS_LEFT_X, -0.9); await stick(21, JOY_AXIS_LEFT_X, 0.0); check("stick left points at Player 1", t.aims[21] == 0)
	await tap(22, JOY_BUTTON_X); await snap("t2")
	await tap(20, JOY_BUTTON_A); check("A joins Player 2", t.slots == [-9, 20])
	await tap(20, JOY_BUTTON_A); check("pressing A again at once does not start", not g.playing)
	await snap("t3")
	await tap(20, JOY_BUTTON_B); check("B backs out", t.slots == [-9, -9])
	await tap(20, JOY_BUTTON_A); check("and A joins again", t.slots == [-9, 20])
	await click_box(1); check("a taken box refuses the mouse", t.slots == [-9, 20])
	await tap(21, JOY_BUTTON_A); check("second controller joins Player 1", t.slots == [21, 20])
	await tap(22, JOY_BUTTON_DPAD_LEFT); await tap(22, JOY_BUTTON_A); check("a third cannot join", t.slots == [21, 20])
	await snap("t4")
	settle(); await tap(21, JOY_BUTTON_START); check("Start begins a two player game", g.playing and not t.visible and g.foe == "")
	while g.busy: await process_frame
	check("the marker waits on the king", g.cursor == Rules.square("e1"))
	await tap(20, JOY_BUTTON_DPAD_UP); await key(KEY_UP); check("only the player to move steers", g.cursor == Rules.square("e1"))
	await goto(21, "e2"); await tap(21, JOY_BUTTON_A); check("A picks up a pawn", g.chosen == Rules.square("e2"))
	await tap(21, JOY_BUTTON_B); check("B puts it down", g.chosen == -1)
	await tap(21, JOY_BUTTON_A); await goto(21, "e4"); await tap(21, JOY_BUTTON_A); check("A moves it", g.texts == ["e4"])
	await tap(21, JOY_BUTTON_X); await key(KEY_SPACE); check("X and Space do not skip", g.busy)
	g.skip(); await process_frame; check("marker to Red's king", not g.busy and g.cursor == Rules.square("e8"))
	await goto(20, "d7"); await tap(20, JOY_BUTTON_A); await goto(20, "d5"); await tap(20, JOY_BUTTON_A); g.skip(); await process_frame
	check("Red plays from the turned board", g.texts == ["e4", "d5"])
	check("marker returns to where Blue left it", g.cursor == Rules.square("e4"))
	await stick(21, JOY_AXIS_LEFT_Y, -0.9)
	for i in 45: await process_frame
	await stick(21, JOY_AXIS_LEFT_Y, 0.0); check("holding the stick keeps moving", g.cursor >> 3 > 5)
	await goto(21, "e4")
	var o := g.orbit
	await stick(21, JOY_AXIS_RIGHT_X, 0.9)
	for i in 10: await process_frame
	await stick(21, JOY_AXIS_RIGHT_X, 0.0); check("right stick looks around", g.orbit.z != o.z)
	g.sit()
	await tap(20, JOY_BUTTON_START); check("Start pauses, also for the waiting player", g.ui.page == "pause")
	await snap("t5")
	for i in 3: await tap(21, JOY_BUTTON_DPAD_DOWN)
	await tap(21, JOY_BUTTON_A); check("settings open", g.ui.page == "settings")
	await tap(21, JOY_BUTTON_A); check("fights off", not g.fights and g.ui.at == 0)
	await tap(21, JOY_BUTTON_DPAD_RIGHT); check("and on again", g.fights)
	await snap("t6")
	await tap(21, JOY_BUTTON_B); check("B goes up a menu", g.ui.page == "pause")
	await tap(21, JOY_BUTTON_B); check("and back to the game", g.ui.page == "")
	await goto(21, "e4"); await tap(21, JOY_BUTTON_A); await goto(21, "d5"); await tap(21, JOY_BUTTON_A)
	for i in 20: await process_frame
	await key(KEY_ESCAPE)
	var place: Vector3 = g.cast[g.moves[-1].piece.id].position
	for i in 20: await process_frame
	check("pausing freezes a scene", g.busy and g.ui.page == "pause" and g.cast[g.moves[-1].piece.id].position == place)
	await key(KEY_ESCAPE); check("Esc resumes", g.ui.page == "")
	g.plugged(21, false); check("a lost controller stops the game", g.ui.page == "lost")
	await snap("t7")
	g.plugged(21, true); check("and it goes on when it returns", g.ui.page == "")
	g.plugged(21, false); await tap(22, JOY_BUTTON_A); check("another controller can take over", g.ui.page == "" and t.slots == [22, 20])
	g.skip(); await process_frame; await tap(22, JOY_BUTTON_START); g.ui.light(5); await tap(22, JOY_BUTTON_A); check("leaving an unsaved game warns", g.ui.page == "leave" and g.playing)
	await tap(22, JOY_BUTTON_A); check("Save game shows the slots", g.ui.page == "save" and g.ui.at == 0)
	await tap(22, JOY_BUTTON_A)
	check("return to title", not g.playing and t.visible and not t.joining and t.at == 0 and not t.items[0].disabled)
	await snap("t8")
	settle(); await tap(22, JOY_BUTTON_A); check("Continue lists the saves", g.ui.page == "load" and g.ui.lines.size() == 2)
	await tap(22, JOY_BUTTON_A); check("a save goes to joining", g.texts.size() == 3 and t.joining and not t.fresh and not g.playing)
	await tap(20, JOY_BUTTON_B); await snap("t10"); settle(); await tap(22, JOY_BUTTON_A); check("alone: asks the difficulty first", g.ui.page == "cpu" and not g.playing and g.ui.at == 0); await snap("t12")
	await tap(22, JOY_BUTTON_B); check("B returns to joining, still joined", g.ui.page == "" and t.joining and t.joined() == 1)
	settle(); await tap(22, JOY_BUTTON_A); await tap(22, JOY_BUTTON_DPAD_DOWN); await tap(22, JOY_BUTTON_A); check("continue alone against the computer", g.playing and g.foe == "medium" and g.you == "blue" and g.texts.size() == 3)
	var from := Time.get_ticks_msec()
	while g.moves.size() < 4 and Time.get_ticks_msec() - from < 9000: await process_frame
	check("the computer answers", g.moves.size() == 4)
	g.skip(); await tap(22, JOY_BUTTON_START); await tap(22, JOY_BUTTON_DPAD_DOWN); await tap(22, JOY_BUTTON_DPAD_DOWN); await tap(22, JOY_BUTTON_A); check("take back from the pause menu", g.moves.size() == 2 and g.ui.page == "")
	g.new_game(Rules.from_fen("8/P6k/8/8/8/8/8/K7 w - - 0 1"))
	await goto(22, "a7"); await tap(22, JOY_BUTTON_A); await goto(22, "a8"); await tap(22, JOY_BUTTON_A); check("promotion asks", g.ui.page == "promote")
	await snap("t9")
	await tap(22, JOY_BUTTON_DPAD_RIGHT); await tap(22, JOY_BUTTON_A); check("promotes with the controller", g.texts == ["a8=R"])
	g.skip(); await process_frame; g.to_title(); settle(); await tap(22, JOY_BUTTON_A); check("load list opens", g.ui.page == "load"); await snap("t11")
	await tap(22, JOY_BUTTON_DPAD_RIGHT); check("right goes to Delete", g.ui.aside)
	await tap(22, JOY_BUTTON_A); check("Delete asks", g.ui.page == "delete")
	await tap(22, JOY_BUTTON_A); check("Keep it goes back", g.ui.page == "load" and g.has_saves())
	await tap(22, JOY_BUTTON_DPAD_RIGHT); await tap(22, JOY_BUTTON_A); await tap(22, JOY_BUTTON_DPAD_RIGHT); await tap(22, JOY_BUTTON_A); check("deleted; Continue is off again", not g.has_saves() and g.ui.page == "" and t.items[0].disabled and t.at == 1)
	settle(); await tap(22, JOY_BUTTON_A); await tap(22, JOY_BUTTON_B); await process_frame; await click_box(1); settle(); await click(t.starts[0].get_global_rect().get_center()); check("last difficulty is ready", g.ui.page == "cpu" and g.ui.at == 1); await click(g.ui.lines[2].get_global_rect().get_center()); check("and Hard can be picked", g.foe == "hard"); check("mouse as Player 2 plays Red", g.playing and g.you == "red" and g.moves.is_empty())
	DirAccess.remove_absolute(g.folder)
	quit(bad)
