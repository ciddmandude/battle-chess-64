# Every screen, with the longest lines the game can show, in windows of several shapes. At 240 lines each letter must be on the picture exactly
# as the font draws it, dot for dot, and stand out from what is behind it. Pictures of the bare 240 lines go to the folder.
# godot --path . --script res://tests/text_test.gd -- folder [width height]
extends SceneTree
var g: Game
var bad := 0
var seen := 0
var faint := [99.0, ""]
var dots := {} # letter -> its 64 dots
var shape := ""
func _initialize() -> void: run()
func check(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("ok   " if ok else "FAIL ", what)
func all(n: Node) -> Array:
	var list := [n]
	for c in n.get_children(): list += all(c)
	return list
func learn() -> void:
	var v := SubViewport.new(); v.size = Vector2i(95 * 8, 8); v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var l := UI.label("", 8, Color.WHITE); l.uppercase = false; l.theme = UI.make_theme()
	for i in 95: l.text += char(32 + i)
	v.add_child(l)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var im := v.get_texture().get_image()
	for i in 95:
		var d := []
		for k in 64: d.append(im.get_pixel(i * 8 + k % 8, k / 8).r > 0.5)
		dots[char(32 + i)] = d
	v.queue_free()
static func light(c: Color) -> float: return c.srgb_to_linear().get_luminance() + 0.05
func apart(a: Color, b: Color) -> float: return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
func contrast(im: Image, box: Rect2i, text: String, big: int, ink: Color) -> float: # -1 if the text is not there, else how well it stands out
	for y in range(box.position.y, box.end.y - 8 * big + 1):
		for x in range(box.position.x, box.end.x - (8 * text.length() - 1) * big + 1):
			var ok := true
			var back := 0.0
			var n := 0
			for i in text.length():
				var d: Array = dots[text[i]]
				for k in 64:
					var p := Vector2i(x + (i * 8 + k % 8) * big, y + k / 8 * big)
					if not Rect2i(Vector2i.ZERO, im.get_size()).has_point(p): continue
					var c := im.get_pixelv(p)
					if d[k] != (apart(c, ink) < 0.06): ok = false; break
					if not d[k]: back += light(c); n += 1
				if not ok: break
			if ok:
				var b := back / n
				var t := light(ink)
				return maxf(b, t) / minf(b, t)
	return -1
func look(what: String) -> void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var im := g.screen.get_texture().get_image()
	if g.lines == 240: im.save_png("%s/%s_%s.png" % [OS.get_cmdline_user_args()[0], shape, what])
	var room := g.ui.get_global_rect()
	var out := []
	for n in all(g.ui):
		if not ((n is Label or n is Button) and n.is_visible_in_tree()) or n.text == "": continue
		var box: Rect2 = n.get_global_rect()
		if not room.encloses(box): out.append("outside: " + n.text)
		if g.lines != 240 or (g.ui.page != "" and g.ui.veil.color.a > 0 and not g.ui.panel.is_ancestor_of(n)): continue # dimmed on purpose behind a menu
		var size_: int = n.get_theme_font_size("font_size")
		var ink: Color = n.get_theme_color("font_disabled_color" if n is Button and n.disabled else "font_color")
		for l in (n.text.to_upper() if n is Label and n.uppercase else n.text).split("\n"):
			var t: String = l.strip_edges()
			if t == "": continue
			var c := contrast(im, Rect2i(box).grow(1), t, size_ / 8, ink)
			seen += t.length()
			if size_ % 8 != 0 or c < 0: out.append("not clear: " + t)
			elif not (n is Button and n.disabled) and c < faint[0]: faint = [c, t]
	if g.ui.page != "" and not room.encloses(g.ui.panel.get_global_rect()): out.append("panel outside")
	if not out.is_empty() or g.screen.size.y < 240: check("%s %s, %s: %s" % [shape, what, g.screen.size, out], false)
func run() -> void:
	var a := OS.get_cmdline_user_args()
	g = load("res://main.tscn").instantiate()
	g.persist = false; root.add_child(g)
	root.mouse_passthrough = true
	await process_frame
	if a.size() > 2: root.size = Vector2i(int(a[1]), int(a[2]))
	for i in 5: await process_frame
	if a.size() > 2: check("window is %s" % root.size, root.size == Vector2i(int(a[1]), int(a[2])))
	await learn()
	g.battle.fx.sound_on = false; g.folder = "user://saves_text_%d" % OS.get_process_id()
	for n in [240, 480, 0]:
		g.set_option("lines", n); shape = "%dx%d_%d" % [root.size.x, root.size.y, n]
		await tour()
		print("ok   " if g.screen.size.y >= mini(n, 240) else "FAIL ", shape, " drawn ", g.screen.size)
	for n in range(1, 9): DirAccess.remove_absolute(g.slot_file(n))
	DirAccess.remove_absolute(g.folder)
	check("%d letters compared at 240 lines; faintest %.1f to 1: %s" % [seen, faint[0], faint[1]], faint[0] >= 4.5)
	print("%d problems" % bad)
	quit(1 if bad else 0)
func tour() -> void:
	var t := g.title
	t.pads = []; t.slots = [-9, -9]; g.to_title(); await look("title")
	t.gather(true); await look("join_empty")
	t.pads = [20, 21, 22, 23]; t.draw_all(); await look("join_waiting")
	t.aims = {20: 0, 21: 1}; t.draw_all(); await look("join_pointing")
	t.slots = [-9, 20]; t.aims = {21: 0, 22: 0}; t.draw_all(); await look("join_computer_two")
	t.slots = [-1, -9]; t.aims = {21: 1, 22: 1}; t.draw_all(); await look("join_mouse")
	t.slots = [20, -9]; t.aims = {-1: 1}; t.fresh = false; t.draw_all(); await look("join_keys")
	t.slots = [-1, -9]; t.aims = {}; t.draw_all(); await look("join_one"); g.on_title("start"); await look("cpu"); g.ui.close()
	t.pads = []; t.aims = {}; t.slots = [-1, -1]; g.new_game(); g.skip(); await look("play"); g.commit(g.find_move(8, 16)); await look("busy"); check("Skip is showing", g.ui.skip.is_visible_in_tree() and g.ui.skip.size.y < 16); g.skip(); g.new_game(); g.skip()
	var many := []
	for i in 398: many.append([0, 0, ""])
	for n in range(1, 9): g.write_slot(n, many, "medium", "blue")
	g.save_menu("Could not save. Is the disk full?"); await look("save"); g.ui.close()
	g.load_menu("Save 8 is damaged and cannot be opened."); await look("load"); g.ui.close()
	g.on_answer("ask 8"); await look("delete"); g.ui.close()
	g.slot = 1; g.save_to(8); await look("replace"); g.ui.close()
	var kept := [g.moves, g.texts]
	g.moves = []; g.texts = []
	for c in ["red", "blue"]:
		for k in ["queen", "rook", "rook", "bishop", "bishop", "knight", "knight"]: g.moves.append({"captured": {"color": c, "type": k}})
		for i in 8: g.moves.append({"captured": {"color": c, "type": "pawn"}})
	for i in 200: g.texts.append("Qa1xb8+" if i % 2 else "bxa8=Q+")
	g.pause_menu("Saved in slot 8"); await look("pause"); g.ui.close()
	g.moves = kept[0]; g.texts = kept[1]
	g.foe = "medium"; g.settings_menu(); await look("settings"); g.ui.close(); g.foe = ""
	g.record(g.find_move(12, 28))
	for s in [0, 1]: g.slot = s; g.leave("title"); await look("leave%d" % s); g.ui.close()
	t.slots = [40, -1]; g.lost_check(); await look("lost"); g.ui.close(); t.slots = [-1, -1]
	for note in ["Can't castle: king or rook has moved", "Can't castle: pieces in between", "Can't castle out of check", "Can't castle through or into check", "Blue marks: castle"]:
		g.note = note; g.report(); await look("note%d" % note.length())
	g.note = ""
	g.new_game(Rules.from_fen("8/P6k/8/8/8/8/8/K7 w - - 0 1")); g.choose(48); g.choose(56); await look("promote"); g.ui.close()
	g.new_game(Rules.from_fen("4k3/8/8/8/8/8/8/K6q w - - 0 1")); await look("check")
	g.new_game(Rules.from_fen("7k/6Q1/6K1/8/8/8/8/8 b - - 0 1")); await look("won"); g.ui.close()
	for why in ["Not enough pieces left to win", "Fifty moves without a capture or pawn move", "The same position three times", "Stalemate"]:
		g.over = {"over": why}; g.ui.close(); g.report(); await look("draw%d" % why.length())
	g.ui.close()
