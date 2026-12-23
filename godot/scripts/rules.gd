class_name Rules
# Chess rules. States are never modified; play() returns a new one.
# Squares are 0..63 = rank * 8 + file (a1 = 0). "blue" moves first (white), "red" second.
# state: {board, turn, castle, ep, half, full}   piece: {id, color, type}
# move: {from, to, piece, captured, cap_sq, [double, promo, en_passant, castle_from, castle_to]}

const FILES := "abcdefgh"
const BACK := ["rook", "knight", "bishop", "queen", "king", "bishop", "knight", "rook"]
const LETTER := {"pawn": "", "knight": "N", "bishop": "B", "rook": "R", "queen": "Q", "king": "K"}
const DIAG := [[1, 1], [1, -1], [-1, 1], [-1, -1]]
const LINE := [[1, 0], [-1, 0], [0, 1], [0, -1]]
const ALL := [[1, 1], [1, -1], [-1, 1], [-1, -1], [1, 0], [-1, 0], [0, 1], [0, -1]]
const HOP := [[1, 2], [2, 1], [-1, 2], [-2, 1], [1, -2], [2, -1], [-1, -2], [-2, -1]]
const SLIDE := {"bishop": DIAG, "rook": LINE, "queen": ALL}
const PROMOTIONS := ["queen", "rook", "bishop", "knight"]
const RIGHTS := {0: "Q", 4: "KQ", 7: "K", 56: "q", 60: "kq", 63: "k"}
static var next_id := 1

static func other(c: String) -> String: return "red" if c == "blue" else "blue"
static func square_name(s: int) -> String: return FILES[s & 7] + str((s >> 3) + 1)
static func square(n: String) -> int: return FILES.find(n[0]) + (int(n[1]) - 1) * 8
static func shift(s: int, df: int, dr: int) -> int:
	var f := (s & 7) + df
	var r := (s >> 3) + dr
	return -1 if f < 0 or f > 7 or r < 0 or r > 7 else r * 8 + f
static func piece(color: String, type: String) -> Dictionary:
	next_id += 1
	return {"id": next_id, "color": color, "type": type}

static func start() -> Dictionary:
	return from_fen("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
static func from_fen(fen: String) -> Dictionary:
	var part := fen.split(" ")
	var board := []
	board.resize(64)
	var types := {"p": "pawn", "n": "knight", "b": "bishop", "r": "rook", "q": "queen", "k": "king"}
	var rows := part[0].split("/")
	for i in 8:
		var f := 0
		for ch in rows[i]:
			if ch.is_valid_int():
				f += int(ch)
			else:
				board[(7 - i) * 8 + f] = piece("blue" if ch == ch.to_upper() else "red", types[ch.to_lower()])
				f += 1
	return {"board": board, "turn": "blue" if part[1] == "w" else "red", "castle": "" if part[2] == "-" else part[2], "ep": -1 if part[3] == "-" else square(part[3]),
		"half": int(part[4]) if part.size() > 4 else 0, "full": int(part[5]) if part.size() > 5 else 1}

static func _is(board: Array, q: int, by: String, a: String, b := "") -> bool:
	if q < 0 or board[q] == null or board[q].color != by: return false
	return board[q].type == a or board[q].type == b
static func attacked(board: Array, s: int, by: String) -> bool:
	var dr := -1 if by == "blue" else 1
	if _is(board, shift(s, 1, dr), by, "pawn") or _is(board, shift(s, -1, dr), by, "pawn"): return true
	for h in HOP:
		if _is(board, shift(s, h[0], h[1]), by, "knight"): return true
	for i in 8:
		var d: Array = ALL[i]
		var q := shift(s, d[0], d[1])
		if _is(board, q, by, "king"): return true
		while q >= 0 and board[q] == null: q = shift(q, d[0], d[1])
		if _is(board, q, by, "bishop" if i < 4 else "rook", "queen"): return true
	return false
static func king_at(st: Dictionary, c: String) -> int:
	for s in 64:
		var p = st.board[s]
		if p != null and p.type == "king" and p.color == c: return s
	return -1
static func in_check(st: Dictionary, c := "") -> bool:
	if c == "": c = st.turn
	return attacked(st.board, king_at(st, c), other(c))

static func _add(out: Array, board: Array, from: int, to: int, more := {}) -> void:
	var m := {"from": from, "to": to, "piece": board[from], "captured": board[to], "cap_sq": to if board[to] != null else -1}
	m.merge(more, true)
	out.append(m)
static func _push(out: Array, board: Array, from: int, to: int) -> void:
	if to >> 3 == 7 or to >> 3 == 0:
		for k in PROMOTIONS: _add(out, board, from, to, {"promo": k})
	else: _add(out, board, from, to)
static func pseudo(st: Dictionary) -> Array:
	var board: Array = st.board
	var turn: String = st.turn
	var out := []
	var up := 1 if turn == "blue" else -1
	for s in 64:
		var p = board[s]
		if p == null or p.color != turn: continue
		if p.type == "pawn":
			var one := shift(s, 0, up)
			if board[one] == null:
				_push(out, board, s, one)
				if s >> 3 == (1 if turn == "blue" else 6):
					var two := shift(s, 0, 2 * up)
					if board[two] == null: _add(out, board, s, two, {"double": true})
			for d in [-1, 1]:
				var q := shift(s, d, up)
				if q < 0: continue
				if board[q] != null:
					if board[q].color != turn: _push(out, board, s, q)
				elif q == st.ep:
					var c := shift(s, d, 0)
					_add(out, board, s, q, {"captured": board[c], "cap_sq": c, "en_passant": true})
		elif SLIDE.has(p.type):
			for d in SLIDE[p.type]:
				var q := shift(s, d[0], d[1])
				while q >= 0 and board[q] == null:
					_add(out, board, s, q)
					q = shift(q, d[0], d[1])
				if q >= 0 and board[q].color != turn: _add(out, board, s, q)
		else:
			for d in (HOP if p.type == "knight" else ALL):
				var q := shift(s, d[0], d[1])
				if q >= 0 and (board[q] == null or board[q].color != turn): _add(out, board, s, q)
	var home := 0 if turn == "blue" else 56
	var foe := other(turn)
	if st.castle.contains("K" if turn == "blue" else "k") and board[home + 5] == null and board[home + 6] == null \
			and not (attacked(board, home + 4, foe) or attacked(board, home + 5, foe) or attacked(board, home + 6, foe)):
		_add(out, board, home + 4, home + 6, {"castle_from": home + 7, "castle_to": home + 5})
	if st.castle.contains("Q" if turn == "blue" else "q") and board[home + 1] == null and board[home + 2] == null and board[home + 3] == null \
			and not (attacked(board, home + 4, foe) or attacked(board, home + 3, foe) or attacked(board, home + 2, foe)):
		_add(out, board, home + 4, home + 2, {"castle_from": home, "castle_to": home + 3})
	return out

static func play(st: Dictionary, m: Dictionary) -> Dictionary:
	var board: Array = st.board.duplicate()
	if m.cap_sq >= 0: board[m.cap_sq] = null
	board[m.from] = null
	board[m.to] = piece(m.piece.color, m.promo) if m.has("promo") else m.piece
	if m.has("castle_from"):
		board[m.castle_to] = board[m.castle_from]
		board[m.castle_from] = null
	var castle: String = st.castle
	for s in [m.from, m.to]:
		for r in RIGHTS.get(s, ""): castle = castle.replace(r, "")
	return {"board": board, "castle": castle, "turn": other(st.turn), "ep": (m.from + m.to) / 2 if m.has("double") else -1,
		"half": 0 if m.piece.type == "pawn" or m.captured != null else st.half + 1, "full": st.full + (1 if st.turn == "red" else 0)}
static func legal(st: Dictionary) -> Array:
	return pseudo(st).filter(func(m): return not in_check(play(st, m), st.turn))

static func key(st: Dictionary) -> String:
	var k := ""
	for p in st.board: k += "." if p == null else p.color[0] + (LETTER[p.type] if p.type != "pawn" else "P")
	k += st.turn + st.castle
	if st.ep >= 0 and legal(st).any(func(m): return m.has("en_passant")): k += str(st.ep)
	return k
static func bare(st: Dictionary) -> bool: # neither side can possibly mate
	var rest := []
	for s in 64:
		var p = st.board[s]
		if p != null and p.type != "king": rest.append([p.type, ((s & 7) + (s >> 3)) % 2])
	if rest.is_empty(): return true
	if rest.size() == 1 and rest[0][0] in ["bishop", "knight"]: return true
	return rest.all(func(r): return r[0] == "bishop" and r[1] == rest[0][1])
# history: every position's key so far, including this one. Returns {} while the game goes on.
static func result(st: Dictionary, history := []) -> Dictionary:
	if legal(st).is_empty(): return {"over": "Checkmate", "winner": other(st.turn)} if in_check(st) else {"over": "Stalemate"}
	if bare(st): return {"over": "Not enough pieces left to win"}
	if st.half >= 100: return {"over": "Fifty moves without a capture or pawn move"}
	if not history.is_empty() and history.count(history.back()) >= 3: return {"over": "The same position three times"}
	return {}
static func san(st: Dictionary, m: Dictionary) -> String:
	var s := ""
	if m.has("castle_from"): s = "O-O" if m.to > m.from else "O-O-O"
	else:
		var from := ""
		var n := square_name(m.from)
		if m.piece.type == "pawn": from = n[0] if m.captured != null else ""
		else:
			var rivals := legal(st).filter(func(o): return o.to == m.to and o.from != m.from and o.piece.type == m.piece.type)
			if not rivals.is_empty():
				if not rivals.any(func(o): return (o.from & 7) == (m.from & 7)): from = n[0]
				elif not rivals.any(func(o): return o.from >> 3 == m.from >> 3): from = n[1]
				else: from = n
		s = LETTER[m.piece.type] + from + ("x" if m.captured != null else "") + square_name(m.to) + ("=" + LETTER[m.promo] if m.has("promo") else "")
	var after := play(st, m)
	return s + (("#" if legal(after).is_empty() else "+") if in_check(after) else "")
