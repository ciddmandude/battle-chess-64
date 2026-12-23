# The words at the top name the player who is moving until the scene is over, in games for two and against the computer.
# godot --headless --path . --script res://tests/turn_test.gd
extends SceneTree
func _initialize() -> void: run()
func run() -> void:
	var g: Game = load("res://main.tscn").instantiate(); g.persist = false; root.add_child(g); g.set_process(false)
	await process_frame
	g.battle.fx.sound_on = false; g.link.net.here = "127.0.0.1"
	var bad := 0
	for foe in ["", "easy"]:
		g.foe = foe; g.you = "blue"; g.fights = true; g.new_game(Rules.from_fen("4k3/8/8/3p4/4P3/8/8/4K2R w K - 0 1")); seed(2)
		for turn in 6: # the first is a capture with a fight
			if not g.over.is_empty(): break
			var side: String = g.now().turn
			var before: String = g.ui.say.text
			if g.yours(): g.commit(g.find_move(28, 35) if turn == 0 else g.options.pick_random())
			else:
				for i in 3000:
					if g.busy: break
					g.advance(1 / 30.0); OS.delay_msec(1)
				before = before.replace("Computer thinking", "Computer's move")
			var frames := 0
			while g.busy:
				if g.over.is_empty() and g.ui.say.text != before: bad += 1; print("FAIL '%s' became '%s' during the move" % [before, g.ui.say.text]); break
				g.advance(1 / 30.0); frames += 1
			while g.busy: g.advance(1 / 30.0)
			if g.over.is_empty() and (g.ui.say.text == before or g.now().turn == side): bad += 1; print("FAIL still '%s' after it" % before)
			print("ok   %s for %d frames, then %s" % [before, frames, g.ui.say.text])
	g.queue_free(); await process_frame; print("%d problems" % bad); quit(1 if bad else 0)
