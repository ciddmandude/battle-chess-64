# Whole games against the computer with rude interruptions: godot --headless --path . --script res://tests/foe_test.gd -- seed
extends SceneTree
var ran := false
func _process(_d: float) -> bool:
	if not ran: ran = true; go()
	return false
func go() -> void:
	seed(int(OS.get_cmdline_user_args()[0]))
	var g: Game = load("res://main.tscn").instantiate()
	g.persist = false
	root.add_child(g)
	await process_frame
	g.set_process(false); g.battle.fx.sound_on = false
	g.opponent("easy", "blue"); g.new_game()
	var t0 := Time.get_ticks_msec()
	var n := {"replies": 0, "undo": 0, "switch": 0, "games": 0, "faults": 0}
	while Time.get_ticks_msec() - t0 < 45000:
		if not g.over.is_empty() or g.texts.size() > 100: g.new_game(); n.games += 1
		if g.yours(): g.commit(g.options.pick_random())
		var had := g.moves.size()
		var act := randf()
		for i in randi() % 60: g.advance(1 / 30.0)
		if act < 0.1: g.undo(); n.undo += 1; if g.moves.size() and not g.yours(): n.faults += 1; print("FAIL undo left it on the computer's turn")
		elif act < 0.2: g.opponent(["easy", "medium", "hard"].pick_random(), g.you); n.switch += 1
		elif act < 0.25: g.opponent(g.foe, "red" if g.you == "blue" else "blue"); n.switch += 1
		elif act < 0.27: g.opponent("", "blue"); g.skip(); g.opponent("easy", g.you); n.switch += 1
		elif act < 0.29: g.new_game(); n.games += 1
		if randf() < 0.7: g.skip()
		var from := Time.get_ticks_msec()
		while g.over.is_empty() and (g.busy or not g.yours()): # let the scenes and its answer finish
			g.advance(1 / 30.0)
			if g.brain != null and not g.busy: OS.delay_msec(1)
			if Time.get_ticks_msec() - from > 12000: n.faults += 1; print("FAIL stuck"); quit(1); return
		if g.moves.size() > had: n.replies += 1
		if g.over.is_empty() and g.seat_now != g.you: n.faults += 1; print("FAIL board faces the wrong way")
	n.faults += g.strays
	print("%s" % n)
	quit(n.faults)
