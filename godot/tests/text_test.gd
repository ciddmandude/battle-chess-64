# The longest lines the game can show must fit the window, in letters the font has. godot --path . --script res://tests/text_test.gd -- folder
extends SceneTree
var g: Game
var bad := 0
func _initialize() -> void: run()
func check(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("ok   " if ok else "FAIL ", what)
func all(n: Node) -> Array:
	var list := [n]
	for c in n.get_children(): list += all(c)
	return list
func look(what: String) -> void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/long_%s.png" % [OS.get_cmdline_user_args()[0], what])
	var room := g.ui.get_global_rect()
	var font: Font = g.ui.theme.default_font
	var out := []
	for n in all(g.ui):
		if not ((n is Label or n is Button) and n.is_visible_in_tree()): continue
		if not room.encloses(n.get_global_rect()): out.append(n.text)
		for c in n.text.to_upper() + n.text:
			if c != "\n" and not font.has_char(c.unicode_at(0)): out.append("no letter " + c)
	check("%s fits %s" % [what, out], out.is_empty() and (g.ui.page == "" or room.encloses(g.ui.panel.get_global_rect())))
func run() -> void:
	g = load("res://main.tscn").instantiate()
	g.persist = false; g.folder = OS.get_cmdline_user_args()[0] + "/long_saves"
	root.add_child(g)
	root.mouse_passthrough = true
	await process_frame
	g.battle.fx.sound_on = false; g.title.slots = [-1, -1]; g.new_game(); g.skip()
	var many := []
	for i in 398: many.append([0, 0, ""])
	for n in range(1, 9):
		var f := func(): return g.write_slot(n, many, "medium", "blue")
		check("slot %d written" % n, f.call())
	g.save_menu(); await look("save"); g.ui.close()
	g.load_menu(); await look("load"); g.ui.close()
	g.on_answer("ask 8"); await look("delete"); g.ui.close()
	g.moves = []; g.texts = []
	for c in ["red", "blue"]:
		for k in ["queen", "rook", "rook", "bishop", "bishop", "knight", "knight"]: g.moves.append({"captured": {"color": c, "type": k}})
		for i in 8: g.moves.append({"captured": {"color": c, "type": "pawn"}})
	for i in 200: g.texts.append("Qa1xb8+" if i % 2 else "bxa8=Q+")
	g.pause_menu("Saved in slot 8."); await look("pause"); g.ui.close()
	g.settings_menu(); await look("settings"); g.ui.close()
	g.moves = []; g.texts = []
	for note in ["Can't castle: the king or that rook has moved", "Can't castle: the king would cross or enter check"]:
		g.note = note; g.report(); await look("note_%d" % note.length())
	print("%d problems" % bad)
	quit(1 if bad else 0)
