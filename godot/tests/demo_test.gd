# Clicks every button of the move tester and plays its tour. godot --path . --script res://tests/demo_test.gd
extends SceneTree
var bad := 0
func _initialize() -> void: run()
func check(what: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: bad += 1
func click(d: Demo, text: String) -> bool:
	for i in 2: await process_frame
	for b in d.list.find_children("*", "Button", true, false):
		if b.text != text: continue
		d.side.ensure_control_visible(b)
		for i in 2: await process_frame
		var at: Vector2 = b.get_global_rect().get_center()
		if not d.side.get_global_rect().has_point(at): return false
		for down in [true, false]:
			var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = at; e.global_position = at; root.push_input(e)
		await process_frame
		return true
	return false
func play(d: Demo) -> int: # to the end, without waiting
	var i := 0
	while d.battle.running() and i < 1200: d.advance(1 / 30.0); i += 1
	return i
func run() -> void:
	var d: Demo = load("res://demo.tscn").instantiate(); root.add_child(d); root.mouse_passthrough = true
	for size in [Vector2i(1280, 960), Vector2i(1100, 720)]:
		root.size = size
		for i in 4: await process_frame
		d.set_process(false); d.fit(); d.set_opt("sound", false)
		var wrong := []
		var count := 0
		for k in Demo.KINDS:
			if not await click(d, k.capitalize()): wrong.append(k)
			if d.pick.a != k: wrong.append(k + " not chosen")
			for n in d.battle.A.attacks:
				if not await click(d, d.fresh_mark(d.battle.A.attacks[n].label, Moves.ATTACKS[k].has(n))) or d.battle.attack_name() != n or not d.battle.running(): wrong.append(k + " " + n)
				if play(d) >= 1200: wrong.append(k + " " + n + " never ends")
				await process_frame; count += 1
			for w in ["Original", Moves.WINS[k][1] + "  NEW"]:
				if not await click(d, w) or not d.battle.running(): wrong.append(k + " " + w)
				play(d); await process_frame; count += 1
		for n in Moves.DEATHS.values().map(func(t): return t + "  NEW") + Demo.OLD_DEATHS.values():
			if not await click(d, n) or not d.battle.running(): wrong.append(n)
			play(d); await process_frame; count += 1
		check("%d moves play from their buttons at %s %s" % [count, size, wrong], wrong.is_empty())
	await click(d, "Just the blow"); check("just the blow", not d.opt.whole)
	await click(d, "25%"); check("slower", d.opt.speed == 0.25)
	await click(d, "100%"); await click(d, "Swap colours"); check("colours swapped", d.battle.A.side == "red" and d.battle.B.side == "blue")
	await click(d, "Repeat: off"); await click(d, "Play again (Space)"); play(d); await process_frame; check("repeats", d.battle.running())
	await click(d, "Repeat: on"); await click(d, "Whole fight"); await click(d, "Lines: 240"); await click(d, "CRT: off"); await click(d, "Fight camera: on")
	check("picture settings", d.opt.lines == 0 and d.opt.crt == 1 and not d.opt.film)
	await click(d, "Show all 12 new attacks")
	var seen := {}
	while d.battle.running() and seen.size() < 20: seen[d.pick.a + d.pick.attack] = 1; play(d); await process_frame
	check("the tour shows all 12", seen.size() == 12 and d.tour.is_empty())
	quit(bad)
