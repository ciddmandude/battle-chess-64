# Two separate copies of the program play a game over this PC's own network. Run it twice at the same time:
# godot --headless --path . --script res://tests/pair_test.gd -- host   and   -- guest
extends SceneTree
var g: Game
var me := ""
var at := 0
func _initialize() -> void: run()
func run() -> void:
	me = OS.get_cmdline_user_args()[0]; seed(3)
	g = load("res://main.tscn").instantiate(); g.persist = false; root.add_child(g)
	await process_frame
	g.battle.fx.sound_on = false; g.fights = false; g.link.net.here = "127.0.0.1"; g.link.use_router = false; g.to_title()
	if me == "host": g.on_answer("net host"); g.on_answer("net open")
	else: g.on_answer("net join")
	var end := Time.get_ticks_msec() + 75000
	var cut := false
	while Time.get_ticks_msec() < end and g.moves.size() < 24:
		await process_frame
		if not g.link.on:
			if g.ui.page == "join" and g.ui.lines.size() > 2 and not g.ui.lines[0].disabled: g.on_answer(g.ui.lines[0].get_meta("value"))
			continue
		if me == "guest" and not cut and g.moves.size() == 11: cut = true; g.link.net.mate = null; g.link.net.conn = null; print("guest cuts the line")
		if g.over.is_empty() and not g.busy and g.yours() and g.ui.page == "" and g.link.net.linked(): g.commit(g.options.pick_random())
	for i in 60: await process_frame
	print("%s ok   %d moves, board %s" % [me, g.moves.size(), Rules.key(g.now()).md5_text().substr(0, 8)])
	if me == "host": OS.delay_msec(300)
	g.queue_free(); await process_frame; quit()
