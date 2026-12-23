# The computer player on its own. godot --headless --path . --script res://tests/brain_test.gd -- [counts|tactics|endings|same|speed]
extends SceneTree
var bad := 0
func check(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("ok   " if ok else "FAIL ", what)
func ask(st: Dictionary, level := "hard", states := []) -> Brain:
	var b := Brain.new()
	b.think(states if states.size() else [st], level)
	return b
func to_move(st: Dictionary, a: Dictionary) -> Dictionary:
	for m in Rules.legal(st):
		if m.from == a.get("from") and m.to == a.get("to") and m.get("promo", "") == a.get("promo"): return m
	return {}
func _initialize() -> void:
	match OS.get_cmdline_user_args()[0]:
		"counts":
			for c in [["rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", 4, 197281], ["r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 3, 97862],
				["8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 4, 43238], ["r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 3, 9467], ["rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 3, 62379]]:
				var b := Brain.new()
				b.setup(Rules.from_fen(c[0]))
				var was := [b.key, b.early, b.late, b.phase, b.board.duplicate(), b.kings.duplicate()]
				var n := b.perft(c[1])
				check("move count %d of %d, board restored" % [n, c[2]], n == c[2] and was == [b.key, b.early, b.late, b.phase, b.board, b.kings])
		"tactics": # [what, position, level, accepted moves]
			for c in [["mate in one", "6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1", "easy", ["a1a8"]], ["mate in one", "6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1", "medium", ["a1a8"]],
				["mate in two", "7k/8/8/8/8/8/R7/1R5K w - - 0 1", "medium", ["a2a7", "b1b7", "a2g2", "b1g1"]],
				["takes a free queen", "4k3/8/8/3q4/4P3/8/8/4K3 w - - 0 1", "medium", ["e4d5"]], ["leaves a guarded pawn", "4k3/8/2p5/3p4/8/8/3Q4/4K3 w - - 0 1", "medium", ["!d2d5"]],
				["knight fork", "r3k3/8/8/3N4/8/8/8/4K3 w - - 0 1", "medium", ["d5c7"]], ["promotes", "8/P6k/8/8/8/8/8/K7 w - - 0 1", "medium", ["a7a8"]],
				["does not stalemate", "7k/8/6K1/8/8/8/8/5Q2 w - - 0 1", "hard", ["f1f8", "f1a1", "f1f7!"]], ["black sees mate too", "r5k1/5ppp/8/8/8/8/5PPP/6K1 b - - 0 1", "hard", ["a8a1"]]]:
				var st := Rules.from_fen(c[1])
				var a := ask(st, c[2]).answer
				var t := Rules.square_name(a.from) + Rules.square_name(a.to)
				var ok: bool = t in c[3]
				if c[3][0][0] == "!": ok = "!" + t != c[3][0]
				if c[0] == "does not stalemate": ok = Rules.result(Rules.play(st, to_move(st, a))).get("over", "") != "Stalemate"
				check("%s (%s): %s" % [c[0], c[2], t], ok)
		"endings": # must actually win won games
			for c in [["queen", "8/8/8/3k4/8/8/8/Q3K3 w - - 0 1"], ["rook", "8/8/8/3k4/8/8/8/R3K3 w - - 0 1"]]:
				var states := [Rules.from_fen(c[1])]
				var keys := [Rules.key(states[0])]
				while Rules.result(states.back(), keys).is_empty():
					var st: Dictionary = states.back()
					var b := Brain.new()
					b.until = Time.get_ticks_msec() + 350
					for s in states: b.setup(s); b.seen[b.key] = b.seen.get(b.key, 0) + 1
					var m := b.deepen(30)
					states.append(Rules.play(st, to_move(st, {"from": Brain.to_64(m & 127), "to": Brain.to_64((m >> 7) & 127), "promo": Brain.TYPES[(m >> 14) & 7]}))); keys.append(Rules.key(states.back()))
				check("king and %s mate in %d moves: %s" % [c[0], states.size() / 2, Rules.result(states.back(), keys)], Rules.result(states.back(), keys).has("winner"))
		"same": # its move list and Rules must agree everywhere, not just in counts
			var n := 0
			for g in 60:
				var st := Rules.start()
				for i in 120:
					var l := Rules.legal(st)
					if l.is_empty(): break
					var b := Brain.new()
					b.setup(st)
					var mine := []
					for x in b.generate(false):
						var m := x & 0xFFFFF
						if b.make(m): mine.append("%d %d %s" % [Brain.to_64(m & 127), Brain.to_64((m >> 7) & 127), Brain.TYPES[(m >> 14) & 7]]); b.take_back(m)
					var theirs := l.map(func(m): return "%d %d %s" % [m.from, m.to, m.get("promo", "")])
					mine.sort(); theirs.sort(); n += 1
					if mine != theirs: check("same moves", false); quit(1); return
					st = Rules.play(st, l.pick_random())
			check("same legal moves as Rules in %d positions" % n, true)
		"speed":
			for f in ["rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", "r1bq1rk1/ppp2ppp/2np1n2/2b1p3/2B1P3/2NP1N2/PPP2PPP/R1BQ1RK1 w - - 0 7", "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", "8/5pk1/4p1p1/3pP2p/3P3P/4KPP1/8/8 w - - 0 1"]:
				for l in ["easy", "medium", "hard"]:
					var t := Time.get_ticks_msec()
					var b := ask(Rules.from_fen(f), l)
					print("%s: %d ms, %d positions, %d deep, %s" % [l, Time.get_ticks_msec() - t, b.nodes, b.reached, Rules.square_name(b.answer.from) + Rules.square_name(b.answer.to)])
	quit(bad)
