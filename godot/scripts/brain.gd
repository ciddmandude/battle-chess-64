class_name Brain extends RefCounted
# The computer player: alpha-beta search on its own compact board, run on a separate thread.
# Rules stays the referee; the game only plays a move from here if Rules lists it as legal.
# Squares are rank * 16 + file, so (square & 0x88) != 0 means off the board. Pieces: 1..6 = PNBRQK, negative for Red.
# A move is one number: from | to << 7 | promotion << 14 | kind << 17 (1 en passant, 2 double step, 3 castling).

const LEVELS := {
	"easy": {"depth": 1, "ms": 1000, "noise": 170.0}, # looks one move ahead and misjudges
	"medium": {"depth": 3, "ms": 1500, "noise": 0.0},
	"hard": {"depth": 30, "ms": 3000, "noise": 0.0}}
const MATE := 30000
const TYPES := ["", "pawn", "knight", "bishop", "rook", "queen", "king"]
const VALUE := [0, 100, 320, 330, 500, 900, 0]
const PHASE := [0, 0, 1, 1, 2, 4, 0]
const KNIGHT := [33, 31, 18, 14, -33, -31, -18, -14]
const KING := [17, 16, 15, 1, -1, -15, -16, -17]
# where pieces like to stand, seen from Blue, eighth rank first
const PLACE := {
	1: [0,0,0,0,0,0,0,0, 50,50,50,50,50,50,50,50, 10,10,20,30,30,20,10,10, 5,5,10,25,25,10,5,5, 0,0,0,20,20,0,0,0, 5,-5,-10,0,0,-10,-5,5, 5,10,10,-20,-20,10,10,5, 0,0,0,0,0,0,0,0],
	2: [-50,-40,-30,-30,-30,-30,-40,-50, -40,-20,0,0,0,0,-20,-40, -30,0,10,15,15,10,0,-30, -30,5,15,20,20,15,5,-30, -30,0,15,20,20,15,0,-30, -30,5,10,15,15,10,5,-30, -40,-20,0,5,5,0,-20,-40, -50,-40,-30,-30,-30,-30,-40,-50],
	3: [-20,-10,-10,-10,-10,-10,-10,-20, -10,0,0,0,0,0,0,-10, -10,0,5,10,10,5,0,-10, -10,5,5,10,10,5,5,-10, -10,0,10,10,10,10,0,-10, -10,10,10,10,10,10,10,-10, -10,5,0,0,0,0,5,-10, -20,-10,-10,-10,-10,-10,-10,-20],
	4: [0,0,0,0,0,0,0,0, 5,10,10,10,10,10,10,5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, 0,0,0,5,5,0,0,0],
	5: [-20,-10,-10,-5,-5,-10,-10,-20, -10,0,0,0,0,0,0,-10, -10,0,5,5,5,5,0,-10, -5,0,5,5,5,5,0,-5, 0,0,5,5,5,5,0,-5, -10,5,5,5,5,5,0,-10, -10,0,5,0,0,0,0,-10, -20,-10,-10,-5,-5,-10,-10,-20],
	6: [-30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30, -20,-30,-30,-40,-40,-30,-30,-20, -10,-20,-20,-20,-20,-20,-20,-10, 20,20,0,0,0,0,20,20, 20,30,10,0,0,10,30,20]}
const KING_LATE := [-50,-40,-30,-20,-20,-30,-40,-50, -30,-20,-10,0,0,-10,-20,-30, -30,-10,20,30,30,20,-10,-30, -30,-10,30,40,40,30,-10,-30, -30,-10,30,40,40,30,-10,-30, -30,-10,20,30,30,20,-10,-30, -30,-30,0,0,0,0,-30,-30, -50,-30,-30,-30,-30,-30,-30,-50]
const PAWN_LATE := [0, 0, 5, 15, 35, 70, 120, 0] # by rank: passed the middle, run

static var zobrist := PackedInt64Array()
var board := PackedInt32Array()
var side := 1
var castle := 0 # 1 K, 2 Q, 4 k, 8 q
var ep := -1
var half := 0
var key := 0
var early := 0 # material and placing, middle game, from Blue's view
var late := 0 # the same for endings
var phase := 0 # 24 = all pieces on, 0 = kings and pawns
var kings := PackedInt32Array([0, 0]) # Blue's, Red's
var worth_early := PackedInt32Array()
var worth_late := PackedInt32Array()
var rights := PackedInt32Array()
var past := PackedInt64Array() # what make() needs to be taken back
var seen := {} # positions already on the board: coming back counts as a draw
var table := {}
var killers := PackedInt32Array()
var history := PackedInt32Array()
var nodes := 0
var reached := 0
var until := 0
var halted := false # set from outside to stop thinking
var out_of_time := false
var best := 0
var answer := {} # {from, to, promo} when done

func _init() -> void:
	if zobrist.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = 64
		for i in 13 * 128 + 16 + 128 + 1: zobrist.append((r.randi() << 32) | r.randi())
	board.resize(128); worth_early.resize(13 * 128); worth_late.resize(13 * 128); rights.resize(128); rights.fill(15)
	killers.resize(256); history.resize(13 * 128)
	for e in [[0, 13], [4, 12], [7, 14], [112, 7], [116, 3], [119, 11]]: rights[e[0]] = e[1]
	for p in range(1, 7):
		for s in 64:
			var q := (s >> 3) * 16 + (s & 7)
			var jitter := randi_range(-3, 3) if p < 6 else 0 # so it does not play the same game every time
			var a: int = VALUE[p] + PLACE[p][(7 - (s >> 3)) * 8 + (s & 7)] + jitter
			var b := a
			if p == 6: b = KING_LATE[(7 - (s >> 3)) * 8 + (s & 7)]
			elif p == 1: b = VALUE[1] + PAWN_LATE[s >> 3]
			worth_early[(p + 6) * 128 + q] = a; worth_late[(p + 6) * 128 + q] = b
			worth_early[(6 - p) * 128 + (q ^ 112)] = -a; worth_late[(6 - p) * 128 + (q ^ 112)] = -b

# ---------------- talking to the rest of the game ----------------
static func to_64(q: int) -> int: return (q >> 4) * 8 + (q & 7)
static func to_88(s: int) -> int: return (s >> 3) * 16 + (s & 7)
func setup(st: Dictionary) -> void:
	board.fill(0); early = 0; late = 0; phase = 0; key = 0
	for s in 64:
		var p = st.board[s]
		if p != null: put(to_88(s), TYPES.find(p.type) * (1 if p.color == "blue" else -1))
	side = 1 if st.turn == "blue" else -1
	castle = (1 if st.castle.contains("K") else 0) | (2 if st.castle.contains("Q") else 0) | (4 if st.castle.contains("k") else 0) | (8 if st.castle.contains("q") else 0)
	ep = to_88(st.ep) if st.ep >= 0 else -1
	half = st.half
	key ^= zobrist[1664 + castle]
	if ep >= 0: key ^= zobrist[1680 + ep]
	if side < 0: key ^= zobrist[1808]
	past.clear()
func put(q: int, p: int) -> void:
	board[q] = p
	var i := (p + 6) * 128 + q
	key ^= zobrist[i]; early += worth_early[i]; late += worth_late[i]; phase += PHASE[absi(p)]
	if p == 6: kings[0] = q
	elif p == -6: kings[1] = q
# states: every position of the game so far, the current one last. Fills in answer.
func think(states: Array, level: String, ms := 0) -> void:
	var l: Dictionary = LEVELS[level]
	until = Time.get_ticks_msec() + (ms if ms > 0 else int(l.ms))
	for st in states:
		setup(st); seen[key] = seen.get(key, 0) + 1
	var m := guess(l.noise) if l.noise > 0 else deepen(l.depth)
	if m != 0: answer = {"from": to_64(m & 127), "to": to_64((m >> 7) & 127), "promo": TYPES[(m >> 14) & 7]}

# ---------------- moves ----------------
func attacked(q: int, by: int) -> bool:
	for d in [15, 17]:
		var s: int = q - d * by
		if not s & 0x88 and board[s] == by: return true
	for d in KNIGHT:
		if not (q + d) & 0x88 and board[q + d] == 2 * by: return true
	for i in 8:
		var d: int = KING[i]
		var s := q + d
		if s & 0x88: continue
		if board[s] == 6 * by: return true
		while board[s] == 0:
			s += d
			if s & 0x88: break
		if s & 0x88: continue
		var p := board[s] * by
		if p == 5 or p == (4 if absi(d) == 1 or absi(d) == 16 else 3): return true
	return false
func in_check() -> bool: return attacked(kings[0] if side > 0 else kings[1], -side)
# moves with an ordering score above bit 20, best last once sorted
func generate(captures: bool, first := 0, ply := 0) -> PackedInt64Array:
	var out := PackedInt64Array()
	for r in range(0, 128, 16):
		for q in range(r, r + 8):
			var p := board[q] * side
			if p <= 0: continue
			if p == 1:
				var up := 16 * side
				var t := q + up
				var last := (t >> 4) == (7 if side > 0 else 0)
				if board[t] == 0:
					if last:
						for k in ([5] if captures else [5, 4, 3, 2]): add(out, q | t << 7 | k << 14, 1, 0, first, ply, k)
					elif not captures:
						add(out, q | t << 7, 1, 0, first, ply)
						if (q >> 4) == (1 if side > 0 else 6) and board[t + up] == 0: add(out, q | (t + up) << 7 | 2 << 17, 1, 0, first, ply)
				for d in [-1, 1]:
					var c: int = t + d
					if c & 0x88: continue
					if board[c] * side < 0:
						if last:
							for k in [5, 4, 3, 2]: add(out, q | c << 7 | k << 14, 1, absi(board[c]), first, ply, k)
						else: add(out, q | c << 7, 1, absi(board[c]), first, ply)
					elif c == ep: add(out, q | c << 7 | 1 << 17, 1, 1, first, ply)
			elif p == 2 or p == 6:
				for d in (KNIGHT if p == 2 else KING):
					var t: int = q + d
					if t & 0x88: continue
					var v := board[t] * side
					if v < 0 or (v == 0 and not captures): add(out, q | t << 7, p, -v, first, ply)
			else:
				for i in 8:
					var d: int = KING[i]
					var straight := absi(d) == 1 or absi(d) == 16
					if (p == 3 and straight) or (p == 4 and not straight): continue
					var t := q + d
					while not t & 0x88:
						var v := board[t] * side
						if v == 0:
							if not captures: add(out, q | t << 7, p, 0, first, ply)
						else:
							if v < 0: add(out, q | t << 7, p, -v, first, ply)
							break
						t += d
	if not captures:
		var h := 0 if side > 0 else 112
		var mine := castle if side > 0 else castle >> 2
		if mine & 1 and board[h + 5] == 0 and board[h + 6] == 0 and not attacked(h + 4, -side) and not attacked(h + 5, -side): add(out, (h + 4) | (h + 6) << 7 | 3 << 17, 6, 0, first, ply)
		if mine & 2 and board[h + 1] == 0 and board[h + 2] == 0 and board[h + 3] == 0 and not attacked(h + 4, -side) and not attacked(h + 3, -side): add(out, (h + 4) | (h + 2) << 7 | 3 << 17, 6, 0, first, ply)
	out.sort()
	return out
func add(out: PackedInt64Array, m: int, p: int, victim: int, first: int, ply: int, promo := 0) -> void:
	var s := 0
	if m == first: s = 1 << 24
	elif victim > 0 or promo > 0: s = (1 << 21) + victim * 16 - p + promo * 8
	elif m == killers[ply * 2] or m == killers[ply * 2 + 1]: s = 1 << 20
	else: s = history[(p * side + 6) * 128 + ((m >> 7) & 127)]
	out.append(s << 20 | m)
func make(m: int) -> bool: # false (and nothing changed) if it leaves the king in check
	var a := m & 127
	var b := (m >> 7) & 127
	var promo := (m >> 14) & 7
	var kind := (m >> 17) & 3
	var p := board[a]
	var at := b if kind != 1 else b - 16 * side
	var v := board[at]
	past.append_array([v, ep, castle, half, key, early, late, phase])
	lift(a, p)
	if v != 0: lift(at, v)
	put(b, promo * side if promo else p)
	if kind == 3:
		var from := b + 1 if b > a else b - 2
		lift(from, 4 * side); put(b - 1 if b > a else b + 1, 4 * side)
	key ^= zobrist[1664 + castle]
	castle &= rights[a] & rights[b]
	key ^= zobrist[1664 + castle] ^ zobrist[1808]
	if ep >= 0: key ^= zobrist[1680 + ep]
	ep = (a + b) >> 1 if kind == 2 else -1
	if ep >= 0: key ^= zobrist[1680 + ep]
	half = 0 if v != 0 or absi(p) == 1 else half + 1
	side = -side
	if attacked(kings[0] if side < 0 else kings[1], side):
		take_back(m)
		return false
	return true
func lift(q: int, p: int) -> void:
	board[q] = 0
	var i := (p + 6) * 128 + q
	key ^= zobrist[i]; early -= worth_early[i]; late -= worth_late[i]; phase -= PHASE[absi(p)]
func take_back(m: int) -> void:
	var a := m & 127
	var b := (m >> 7) & 127
	var kind := (m >> 17) & 3
	var n := past.size() - 8
	side = -side
	var p := side if (m >> 14) & 7 else board[b]
	board[b] = 0; board[a] = p
	if absi(p) == 6: kings[0 if side > 0 else 1] = a
	board[b if kind != 1 else b - 16 * side] = past[n]
	if kind == 3:
		board[b - 1 if b > a else b + 1] = 0; board[b + 1 if b > a else b - 2] = 4 * side
	ep = past[n + 1]; castle = past[n + 2]; half = past[n + 3]; key = past[n + 4]; early = past[n + 5]; late = past[n + 6]; phase = past[n + 7]
	past.resize(n)

# ---------------- judging and searching ----------------
func judge() -> int: # from the view of the side to move
	var f := mini(phase, 24)
	var s := (early * f + late * (24 - f)) / 24
	if phase <= 10 and absi(late) > 250: # winning an ending: drive the king to the edge and walk ours up
		var w := 1 if late > 0 else -1
		var k := kings[1] if w > 0 else kings[0]
		var o := kings[0] if w > 0 else kings[1]
		var edge := maxi(3 - (k & 7), (k & 7) - 4) + maxi(3 - (k >> 4), (k >> 4) - 4)
		s += w * (edge * 12 + (14 - absi((k & 7) - (o & 7)) - absi((k >> 4) - (o >> 4))) * 5)
	return s * side + 8
func time_up() -> bool:
	if nodes & 255 == 0 and (halted or Time.get_ticks_msec() > until): out_of_time = true
	return out_of_time
func quiet(alpha: int, beta: int, left := 12) -> int: # play out captures, so nothing is judged mid-exchange
	nodes += 1
	if time_up(): return 0
	var s := judge()
	if s >= beta or left == 0: return s
	alpha = maxi(alpha, s)
	var list := generate(true)
	for i in range(list.size() - 1, -1, -1):
		var m := list[i] & 0xFFFFF
		if s + VALUE[absi(board[(m >> 7) & 127])] + 200 < alpha and not (m >> 14) & 7: continue # cannot catch up
		if not make(m): continue
		var v := -quiet(-beta, -alpha, left - 1)
		take_back(m)
		if out_of_time: return 0
		if v > s:
			s = v
			if v > alpha: alpha = v
			if v >= beta: break
	return s
func search(depth: int, alpha: int, beta: int, ply: int, pass_ok := true) -> int:
	if ply > 0 and (half >= 100 or seen.get(key, 0) > 0): return 0
	var check := in_check()
	if check: depth += 1
	if depth <= 0 or ply > 60: return quiet(alpha, beta)
	nodes += 1
	if time_up(): return 0
	var start := alpha
	var first := 0
	var known: int = table.get(key, -1)
	if known >= 0:
		first = known & 0xFFFFF
		var v := (known >> 28) - 40000
		if ply > 0 and (known >> 22) & 63 >= depth and absi(v) < 29000:
			match (known >> 20) & 3:
				0: return v
				1: if v >= beta: return v
				2: if v <= alpha: return v
	if pass_ok and not check and depth >= 3 and phase > 4 and beta < 29000 and judge() >= beta: # good even after passing: stop here
		var old_ep := ep
		var old_key := key
		if ep >= 0: key ^= zobrist[1680 + ep]
		key ^= zobrist[1808]; ep = -1; side = -side
		var v := -search(depth - 3, -beta, 1 - beta, ply + 1, false)
		side = -side; ep = old_ep; key = old_key
		if out_of_time: return 0
		if v >= beta: return beta
	var here := key
	seen[here] = seen.get(here, 0) + 1
	var top := -MATE * 2
	var top_move := 0
	var list := generate(false, first, ply)
	for i in range(list.size() - 1, -1, -1):
		var m := list[i] & 0xFFFFF
		if not make(m): continue
		var v := 0
		if ply == 0 and (m >> 14) & 7: # a pawn that can promote now should not dawdle
			v = -search(depth - 1, -beta, 60 - alpha, ply + 1)
			if absi(v) < 29000: v += 60
		elif top_move == 0: v = -search(depth - 1, -beta, -alpha, ply + 1)
		else:
			v = -search(depth - 1, -alpha - 1, -alpha, ply + 1)
			if v > alpha and v < beta and not out_of_time: v = -search(depth - 1, -beta, -alpha, ply + 1)
		take_back(m)
		if out_of_time: break
		if v > top:
			top = v; top_move = m
			if ply == 0: best = m
			alpha = maxi(alpha, v)
			if v >= beta:
				var to := (m >> 7) & 127
				if board[to] == 0 and not (m >> 14) & 7:
					if killers[ply * 2] != m:
						killers[ply * 2 + 1] = killers[ply * 2]; killers[ply * 2] = m
					var h := (board[m & 127] + 6) * 128 + to
					history[h] = mini(history[h] + depth * depth, 1 << 19)
				break
	if seen[here] == 1: seen.erase(here)
	else: seen[here] -= 1
	if out_of_time: return 0
	if top_move == 0: return ply - MATE if check else 0
	if table.size() > 400000: table.clear()
	table[key] = top_move | (1 if top >= beta else (2 if top <= start else 0)) << 20 | mini(depth, 63) << 22 | (top + 40000) << 28
	return top
func deepen(limit: int) -> int: # a little deeper each round, until time runs out
	var settled := 0
	var begun := Time.get_ticks_msec()
	for d in range(1, limit + 1):
		best = settled
		var v := search(d, -MATE * 2, MATE * 2, 0)
		if out_of_time: # the best so far is searched first, so a half finished round can only improve on it
			if best != 0: settled = best
			break
		settled = best; reached = d
		if absi(v) > 29000: break
		if Time.get_ticks_msec() - begun > (until - begun) / 2: break # no time for another round
	return settled
func guess(noise: float) -> int: # the easy player: one look ahead, plus a wobble
	var top := -INF
	var pick := 0
	for x in generate(false):
		var m := x & 0xFFFFF
		if not make(m): continue
		var v := -quiet(-MATE * 2, MATE * 2, 2) + randf() * noise
		if generate(false).size() < 12 and stuck(): v = float(MATE) if in_check() else 0.0
		take_back(m)
		if v > top: top = v; pick = m
	return pick
func stuck() -> bool:
	for x in generate(false):
		if make(x & 0xFFFFF):
			take_back(x & 0xFFFFF)
			return false
	return true
func perft(d: int) -> int: # counts positions, to prove the moves are right
	var n := 0
	for x in generate(false):
		if make(x & 0xFFFFF):
			n += 1 if d == 1 else perft(d - 1)
			take_back(x & 0xFFFFF)
	return n
