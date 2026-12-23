# Random games with every scene played in full: godot --headless --path . --script res://tests/soak_test.gd -- seed
extends SceneTree
var ran := false
func _process(_d: float) -> bool:
	if ran: return true
	ran = true
	go()
	return false
func go() -> void:
	seed(int(OS.get_cmdline_user_args()[0]))
	var g: Game = load("res://main.tscn").instantiate()
	g.persist = false
	root.add_child(g)
	await process_frame
	g.set_process(false); g.battle.fx.sound_on = false; g.fights = true; g.flip = true; g.new_game()
	var t0 := Time.get_ticks_msec()
	var n := 0
	var bad := 0
	var ends := {}
	var kinds := {}
	var cost := 0
	var steps := 0
	var used := {}
	var bumps := {}
	while Time.get_ticks_msec() - t0 < 40000:
		if not g.over.is_empty() or g.texts.size() > 160:
			var e: String = g.over.get("over", "long game"); ends[e] = ends.get(e, 0) + 1; g.new_game(); continue
		var special := g.options.filter(func(m): return m.captured != null or m.has("castle_from") or m.has("promo"))
		var m: Dictionary = (special if special.size() and randf() < 0.6 else g.options).pick_random()
		var what: String = m.piece.type + (" x " + m.captured.type if m.captured != null else "") + (" en passant" if m.has("en_passant") else "") + (" castles" if m.has("castle_from") else "") + (" = " + m.promo if m.has("promo") else "")
		kinds[what] = true
		g.fights = randf() > 0.1
		g.commit(m)
		var act := randf()
		if act < 0.12: # skip part way through
			for i in randi() % 300:
				if g.busy: g.advance(1 / 30.0)
			g.skip()
		elif act < 0.16: # undo part way through
			for i in randi() % 200:
				if g.busy: g.advance(1 / 30.0)
			g.undo()
		else:
			var i := 0
			var t := Time.get_ticks_usec()
			while g.battle.running() and i < 1800:
				# just before the scene ends, note where the animation itself left everyone
				if g.battle.script_now: before(g)
				g.advance(1 / 30.0); i += 1
				# nobody still standing on the board may be in the loser's way, and nothing stays hanging in the air beyond it
				var b: Actor = g.battle.B
				if b and g.battle.A: used[g.battle.A.kind + " " + g.battle.attack_name()] = true
				if b == null or not b.visible or not b.clip_name in LOSING: continue
				var at: Vector3 = g.battle.middle(b)
				if b.position.y < Battle.GRASS + 0.001: off[n] = true
				if maxf(absf(at.x), absf(at.z)) > 7.9 and at.y < 3 and b.done and b.position.y > Battle.GRASS + 0.001: bumps["left in the air: " + b.clip_name] = true
				for o in g.cast.values():
					if o != b and o != g.battle.A and o.visible and at.y < 2 and Vector2(o.position.x - at.x, o.position.z - at.z).length() < 0.7: bumps["%s through %s" % [b.clip_name, o.kind]] = true
			cost += Time.get_ticks_usec() - t; steps += i
			if i >= 1800: bad += 1; print("FAIL stuck: ", what); g.skip()
			if not matches(g, seen): bad += 1; print("FAIL wrong places after: ", what)
		before(g)
		if not matches(g, seen): bad += 1; print("FAIL board differs from rules after: ", what)
		n += 1
	for x in bumps: bad += 1; print("FAIL ", x)
	var all := 0
	for k in Moves.ATTACKS: all += 3
	print("ok   %d of %d attacks seen, %d losers fell off the board" % [used.size(), all, off.size()])
	print("%d moves, %d kinds, %d faults, %.2f ms a frame, ends %s" % [n, kinds.size(), bad, cost / 1000.0 / steps, ends])
	quit(bad)
const LOSING := ["knock", "flat", "zap", "nail", "skid", "trip", "cannon", "shrink", "squeeze", "dizzy", "swoon"]
var off := {}
var seen := {}
func before(g: Game) -> void:
	seen = {}
	for id in g.cast:
		if g.cast[id].visible: seen[id] = g.cast[id].position
func matches(g: Game, at: Dictionary) -> bool:
	var b: Array = g.now().board
	var count := 0
	for s in 64:
		if b[s] == null: continue
		count += 1
		if not at.has(b[s].id) or at[b[s].id].distance_to(Game.where(s)) > 0.02: return false
	return at.size() == count
