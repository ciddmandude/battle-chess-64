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
			cost += Time.get_ticks_usec() - t; steps += i
			if i >= 1800: bad += 1; print("FAIL stuck: ", what); g.skip()
			if not matches(g, seen): bad += 1; print("FAIL wrong places after: ", what)
		before(g)
		if not matches(g, seen): bad += 1; print("FAIL board differs from rules after: ", what)
		n += 1
	print("%d moves, %d kinds, %d faults, %.2f ms a frame, ends %s" % [n, kinds.size(), bad, cost / 1000.0 / steps, ends])
	quit(bad)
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
