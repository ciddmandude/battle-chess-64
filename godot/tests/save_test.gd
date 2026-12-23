# Saves survive closing; settings are remembered; the old automatic save is brought along. godot --headless --path . --script res://tests/save_test.gd
extends SceneTree
var ran := false
var bad := 0
func _process(_d: float) -> bool:
	if not ran: ran = true; go()
	return false
func check(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("ok   " if ok else "FAIL ", what)
func open_game() -> Game:
	var g: Game = load("res://main.tscn").instantiate()
	g.folder = "user://saves_test_%d" % OS.get_process_id() # never the player's own
	root.add_child(g)
	await process_frame
	return g
func go() -> void:
	var had_options := FileAccess.get_file_as_string(Game.OPTIONS) if FileAccess.file_exists(Game.OPTIONS) else ""
	var had_old := FileAccess.get_file_as_string(Game.OLD_SAVE) if FileAccess.file_exists(Game.OLD_SAVE) else ""
	FileAccess.open(Game.OLD_SAVE, FileAccess.WRITE).store_string("[[12,28,\"\"],[52,36,\"\"]]")
	var g := await open_game()
	check("the old automatic save moves to slot 1", g.read_slot(1).moves.size() == 2 and not FileAccess.file_exists(Game.OLD_SAVE))
	g.new_game()
	for m in [["e2", "e4"], ["d7", "d5"], ["e4", "d5"]]: g.commit(g.find_move(Rules.square(m[0]), Rules.square(m[1]))); g.skip()
	check("nothing is saved by itself", g.read_slot(2).is_empty() and g.unsaved())
	var want := g.texts.duplicate()
	g.save_to(2); check("saving marks it saved", not g.unsaved())
	g.set_option("level", "hard"); g.set_option("fights", false); g.set_option("shape", "16:9"); g.set_option("crt", 1)
	g.queue_free()
	await process_frame
	g = await open_game()
	check("settings are remembered", g.title.level == "hard" and not g.fights and g.shape == "16:9" and g.frame.crt == 1)
	g.load_from(2); check("a closed game comes back", g.texts == want and g.now().turn == "red" and g.title.joining)
	for n in [1, 2]: DirAccess.remove_absolute(g.slot_file(n))
	DirAccess.remove_absolute(g.folder)
	if had_options != "": FileAccess.open(Game.OPTIONS, FileAccess.WRITE).store_string(had_options)
	else: DirAccess.remove_absolute(Game.OPTIONS)
	if had_old != "": FileAccess.open(Game.OLD_SAVE, FileAccess.WRITE).store_string(had_old)
	quit(bad)
