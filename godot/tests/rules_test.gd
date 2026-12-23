# godot --headless --path . --script res://tests/rules_test.gd -- [case number]
extends SceneTree
var bad := 0
func check(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("ok   " if ok else "FAIL ", what)
func perft(st: Dictionary, d: int) -> int:
	var l := Rules.legal(st)
	if d == 1: return l.size()
	var n := 0
	for m in l: n += perft(Rules.play(st, m), d - 1)
	return n
func go(moves: String, st := Rules.start()) -> Dictionary:
	var keys := [Rules.key(st)]
	var text := []
	for t in moves.split(" "):
		for m in Rules.legal(st):
			if Rules.square_name(m.from) + Rules.square_name(m.to) == t:
				text.append(Rules.san(st, m)); st = Rules.play(st, m); keys.append(Rules.key(st)); break
	return {"st": st, "keys": keys, "text": text}
func _initialize() -> void:
	var cases := [["start", "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", [3, 8902]], ["castling and pins", "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", [3, 97862]],
		["en passant pins", "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", [4, 43238]], ["promotions", "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", [3, 9467]],
		["mixed", "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", [3, 62379]]]
	var args := OS.get_cmdline_user_args()
	if args.size():
		var c: Array = cases[int(args[0])]
		var n := perft(Rules.from_fen(c[1]), c[2][0])
		check("move count, %s: %d" % [c[0], n], n == c[2][1])
	else:
		var g := go("f2f3 e7e5 g2g4 d8h4")
		check("checkmate", Rules.result(g.st, g.keys) == {"over": "Checkmate", "winner": "red"} and g.text[-1] == "Qh4#")
		check("stalemate", Rules.result(Rules.from_fen("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")).over == "Stalemate")
		g = go("g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8")
		check("threefold repetition", Rules.result(g.st, g.keys).get("over", "").contains("three") and Rules.result(g.st, g.keys.slice(4)).is_empty())
		check("fifty moves", Rules.result(Rules.from_fen("7k/8/8/8/8/8/R7/K7 w - - 100 80")).over.contains("Fifty"))
		check("too few pieces", Rules.result(Rules.from_fen("7k/8/8/8/8/8/N7/K7 w - - 0 1")).has("over") and Rules.result(Rules.from_fen("7k/8/8/8/8/8/P7/K7 w - - 0 1")).is_empty())
		check("notation", go("e2e4 d7d5 e4d5 d8d5 b1c3 d5a5 g1f3 g8f6 f1e2 b8c6 e1g1").text.slice(2) == ["exd5", "Qxd5", "Nc3", "Qa5", "Nf3", "Nf6", "Be2", "Nc6", "O-O"])
		check("rooks told apart", go("a1d1", Rules.from_fen("k7/8/8/8/8/8/K7/R6R w - - 0 1")).text == ["Rad1"])
	quit(bad)
