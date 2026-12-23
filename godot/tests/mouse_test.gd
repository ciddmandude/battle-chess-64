# Every menu worked with the mouse alone. godot --path . --script res://tests/mouse_test.gd
extends SceneTree
var g: Game
var bad := 0
func _initialize() -> void: run()
func check(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("ok   " if ok else "FAIL ", what)
func click(p: Vector2) -> void: # a place on the screen
	p = g.frame.get_global_transform() * p
	var m := InputEventMouseMotion.new()
	m.position = p; m.global_position = p; root.push_input(m, true)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = p; e.global_position = p; root.push_input(e, true)
	for i in 2: await process_frame
func rest(p: Vector2, by := Vector2.ZERO) -> void:
	var m := InputEventMouseMotion.new()
	m.position = g.frame.get_global_transform() * p; m.global_position = m.position; m.relative = by; root.push_input(m, true)
	for i in 2: await process_frame
func line(i: int) -> void: await click(g.ui.lines[i].get_global_rect().get_center())
func item(i: int) -> void: await click(g.title.items[i].get_global_rect().get_center())
func second(i: int) -> void: await click(g.ui.extras[i].get_global_rect().get_center())
func start(i: int) -> void: await click(g.title.starts[i].get_global_rect().get_center())
func snap(name_: String) -> void:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + name_ + ".png")
func move(a: String, b: String) -> void:
	g.commit(g.find_move(Rules.square(a), Rules.square(b))); g.skip()
	for i in 2: await process_frame
func menu() -> void: await click(g.ui.marker.get_global_rect().get_center())
func run() -> void:
	g = load("res://main.tscn").instantiate()
	g.persist = false
	root.add_child(g)
	root.mouse_passthrough = true # keeps the real mouse out of the test
	await process_frame
	g.battle.fx.sound_on = false; g.title.pads = []
	for i in 3: await process_frame
	check("nothing saved: Continue is off", g.title.items[0].disabled)
	await item(2); check("title: Settings opens", g.ui.page == "settings")
	var was := g.fights
	await line(0); check("title settings: a line changes", g.fights != was)
	g.fights = was
	await item(3); check("the buttons behind are out of reach", g.ui.page == "settings")
	await line(g.ui.lines.size() - 1); check("title settings: Back", g.ui.page == "")
	await item(1); check("New game goes to joining", g.title.joining)
	await start(1); check("joining: Back", not g.title.joining)
	await item(1); await click(g.title.boxes[0].get_global_rect().position + Vector2(12, 9)); check("joining: click a box", g.title.slots == [-1, -9])
	await start(0); check("one player: asks the difficulty", g.ui.page == "cpu" and not g.playing)
	await line(3); check("difficulty: Back", g.ui.page == "" and g.title.joining)
	await start(0); await line(1); check("joining: Start game", g.playing and g.foe == "medium"); g.skip(); g.opponent("", "blue"); await process_frame
	await menu(); check("turn marker opens the menu; nothing to save yet", g.ui.page == "pause" and g.ui.lines[1].disabled)
	await line(3); check("pause: Settings", g.ui.page == "settings")
	await line(g.ui.lines.size() - 1); check("settings: Back to pause", g.ui.page == "pause")
	await line(0); check("Resume", g.ui.page == "")
	await move("e2", "e4"); await move("e7", "e5")
	await menu(); await line(1); check("pause: Save game shows 8 slots", g.ui.page == "save" and g.ui.lines.size() == 9 and g.ui.at == 0)
	await line(2); check("saved in the slot I picked", g.ui.page == "pause" and g.slot == 3 and not g.read_slot(3).is_empty() and g.ui.words.text.contains("slot 3"))
	await line(5); check("saved: Return to title asks nothing", g.title.visible and not g.title.items[0].disabled)
	await item(0); await line(0); check("load it", g.title.joining and g.texts == ["e4", "e5"])
	await start(0); await line(0); g.skip(); g.opponent("", "blue"); await process_frame; await move("g1", "f3")
	await menu(); await line(5); check("unsaved: Return to title warns", g.ui.page == "leave" and g.playing)
	await snap("leave")
	await line(2); check("Keep playing", g.ui.page == "pause"); await line(0)
	await menu(); await line(1); check("own slot is ready", g.ui.at == 2)
	await line(0); check("saved in another slot too", g.slot == 1 and g.read_slot(3).moves.size() == 2 and g.read_slot(1).moves.size() == 3)
	await line(1); await line(2); check("someone else's slot asks first", g.ui.page == "replace")
	await line(0); check("Keep it", g.ui.page == "save" and g.read_slot(3).moves.size() == 2)
	await snap("save")
	await line(2); await line(1); check("Replace", g.ui.page == "pause" and g.read_slot(3).moves.size() == 3); await line(0)
	await move("b8", "c6"); await menu(); await line(4); check("unsaved: New game warns", g.ui.page == "leave")
	await line(0); await line(4); check("save, then the new game starts by itself", g.read_slot(5).moves.size() == 4 and g.playing and g.moves.is_empty() and g.ui.page == "")
	await move("d2", "d4"); g.leave("quit"); check("closing the window warns", g.ui.page == "leave" and g.playing); await line(2); await line(0)
	await menu(); await line(2); check("Take back move", g.moves.is_empty())
	await move("d2", "d4"); await menu(); await line(5); await line(1); check("Leave without saving", g.title.visible)
	await item(0); check("three saves listed", g.ui.page == "load" and g.ui.lines.size() == 4)
	await snap("load")
	await second(1); check("Delete asks", g.ui.page == "delete")
	await line(0); check("Keep it", g.ui.page == "load" and g.ui.lines.size() == 4)
	await second(1); await line(1); check("Delete removes only that one", g.ui.lines.size() == 3 and g.read_slot(3).is_empty() and not g.read_slot(1).is_empty() and not g.read_slot(5).is_empty())
	var f := FileAccess.open(g.slot_file(1), FileAccess.WRITE); f.store_string('{"moves": [[0, 63, ""]], "foe": ""}'); f.close()
	await line(0); check("a damaged save says so", g.ui.page == "load" and g.ui.words.text.contains("damaged"))
	await second(0); await line(1); await second(0); await line(1); check("all deleted: Continue is off", g.ui.page == "" and g.title.items[0].disabled)
	g.new_game(Rules.from_fen("6k1/8/6KQ/8/8/8/8/8 w - - 0 1")); await move("h6", "g7")
	check("win screen shows", g.ui.page == "over")
	await line(1); check("win screen: Return to title", g.title.visible and not g.playing)
	g.new_game(); g.title.slots = [40, -9]; g.lost_check(); await process_frame
	await line(0); check("controller off: Return to title", g.title.visible and not g.playing)
	g.new_game(); g.skip(); g.pause_menu(); await process_frame # a pointer lying still must not move the highlight of a menu that opens under it
	var spots := range(6).map(func(i): return g.ui.lines[i].get_global_rect().get_center())
	var jumps := 0
	for p in spots:
		g.ui.close(); await rest(p); g.pause_menu(); await process_frame
		await rest(p) # Godot itself sends such a move of nothing now and then
		if g.ui.at != 0: jumps += 1
	check("a resting pointer leaves the highlight alone (%d jumps)" % jumps, jumps == 0)
	await rest(spots[3] + Vector2(3, 0), Vector2(3, 0)); check("moving it picks the line", g.ui.at == 3)
	DirAccess.remove_absolute(g.folder)
	quit(bad)
