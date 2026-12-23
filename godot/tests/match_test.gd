# Levels against each other: godot --headless --path . --script res://tests/match_test.gd -- easy medium seed
# The stronger one's clock is cut to 250 ms a move so this ends soon, which makes the gap look smaller than it is.
extends SceneTree
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[2]))
	var t0 := Time.get_ticks_msec()
	var score := {a[0]: 0.0, a[1]: 0.0}
	var games := 0
	var mates := 0
	while Time.get_ticks_msec() - t0 < 40000 and games < 12:
		var who := {"blue": a[games % 2], "red": a[1 - games % 2]}
		var states := [Rules.start()]
		var keys := [Rules.key(states[0])]
		var over := {}
		while over.is_empty() and states.size() < 160:
			var st: Dictionary = states.back()
			var b := Brain.new()
			if who[st.turn] == "random": # a level of its own: any legal move
				var r: Dictionary = Rules.legal(st).pick_random()
				b.answer = {"from": r.from, "to": r.to, "promo": r.get("promo", "")}
			else: b.think(states, who[st.turn], 250)
			var m := {}
			for x in Rules.legal(st):
				if x.from == b.answer.from and x.to == b.answer.to and x.get("promo", "") == b.answer.promo: m = x
			if m.is_empty(): print("FAIL illegal move ", b.answer); quit(1); return
			states.append(Rules.play(st, m)); keys.append(Rules.key(states.back())); over = Rules.result(states.back(), keys)
		games += 1
		if over.has("winner"): score[who[over.winner]] += 1; mates += 1
		elif over.is_empty(): # too long: whoever has three pawns more
			var b := Brain.new()
			b.setup(states.back())
			var v := (b.early + b.late) / 2
			if absi(v) < 300: score[a[0]] += 0.5; score[a[1]] += 0.5
			else: score[who["blue" if v > 0 else "red"]] += 1
		else: score[a[0]] += 0.5; score[a[1]] += 0.5
	print("%d games, %d checkmates, points %s" % [games, mates, score])
	quit()
