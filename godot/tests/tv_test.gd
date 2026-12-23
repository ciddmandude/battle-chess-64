# Aspect ratio and CRT filter: the picture has the right shape between black bars, everything is seen where the mouse says it is, and the rooks fit.
# godot --path . --script res://tests/tv_test.gd -- folder [width height]
extends SceneTree
var g: Game
var bad := 0
func _initialize() -> void: run()
func check(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("ok   " if ok else "FAIL ", what)
func picture() -> Image:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func run() -> void:
	var a := OS.get_cmdline_user_args()
	g = load("res://main.tscn").instantiate()
	g.persist = false; root.add_child(g)
	root.mouse_passthrough = true
	await process_frame
	check("starts as 4:3 with the full filter", g.shape == "4:3" and g.frame.crt == 2)
	if a.size() > 2: root.size = Vector2i(int(a[1]), int(a[2]))
	for i in 5: await process_frame
	var win := Vector2(root.size)
	g.battle.fx.sound_on = false; g.title.slots = [-1, -1]; g.new_game(); g.skip()
	var spot := ColorRect.new(); spot.color = Color(1, 0, 1); spot.size = Vector2(6, 6); spot.mouse_filter = Control.MOUSE_FILTER_IGNORE; spot.visible = false; g.ui.add_child(spot)
	for shape in ["fill", "4:3", "16:9"]:
		for crt in 3:
			for lines in [240, 0]:
				g.set_option("shape", shape); g.set_option("crt", crt); g.set_option("lines", lines)
				var name_ := "%dx%d %s crt %d lines %d" % [win.x, win.y, shape, crt, lines]
				var im := await picture()
				if a.size() > 0 and lines == 240: im.save_png("%s/tv_%s.png" % [a[0], name_.replace(" ", "_").replace(":", "x")])
				var r: Rect2 = g.frame.get_global_transform() * Rect2(Vector2.ZERO, g.frame.size)
				var want: float = {"4:3": 4 / 3.0, "16:9": 16 / 9.0}.get(shape, win.x / win.y)
				var full := absf(r.size.x - win.x) < 1.5 or absf(r.size.y - win.y) < 1.5
				var out := []
				if absf(r.size.x / r.size.y - want) > 0.01 or not full or (r.get_center() - win / 2).length() > 1.5: out.append("shape %s" % r)
				for p in [Vector2(r.position.x / 2, win.y / 2), Vector2(win.x / 2, r.position.y / 2)]:
					if (r.position.x > 4 and p.x < r.position.x) or (r.position.y > 4 and p.y < r.position.y):
						if im.get_pixelv(p).get_luminance() > 0.01: out.append("bar not black")
				var room := Vector2(g.screen.size_2d_override)
				var k := Vector2(g.screen.size) / room
				spot.visible = true
				for u in [Vector2(0.06, 0.08), Vector2(0.94, 0.08), Vector2(0.5, 0.5), Vector2(0.06, 0.92), Vector2(0.94, 0.92), Vector2(0.03, 0.5), Vector2(0.5, 0.96)]:
					spot.position = (u * room).round() - Vector2(3, 3)
					var at: Vector2 = g.frame.to_window((u * room).round() * k)
					var pic := await picture()
					var sum := Vector2.ZERO
					var n := 0
					for y in range(maxi(0, int(at.y) - 40), mini(pic.get_height(), int(at.y) + 40)):
						for x in range(maxi(0, int(at.x) - 40), mini(pic.get_width(), int(at.x) + 40)):
							var c := pic.get_pixel(x, y)
							if c.r > 0.3 and c.b > 0.3 and c.g < minf(c.r, c.b) * 0.5: sum += Vector2(x, y) + Vector2(0.5, 0.5); n += 1
					if n == 0 or (sum / n - at).length() > 2.5: out.append("seen %s, mouse %s" % [sum / maxi(n, 1), at])
				spot.visible = false
				for s in ["a1", "h1", "a8", "h8", "e2", "d5"]:
					var dot := g.battle.camera.unproject_position(Game.where(Rules.square(s)))
					var m := InputEventMouseMotion.new()
					m.position = g.frame.to_window(dot); m.global_position = m.position; m.relative = Vector2.ONE; g.cursor = -1; g.pointed = -2; root.push_input(m, true)
					if g.pointed != Rules.square(s): out.append("mouse on %s finds %d" % [s, g.pointed])
				for f in [0, 7]:
					for side in [-0.62, 0.62]:
						for h in [0.0, 1.2]:
							var p := g.battle.camera.unproject_position(Game.where(f) + Vector3(side, h, 0)) / Vector2(g.port.size)
							if p.x < 0 or p.x > 1: out.append("rook cut off at %.3f" % p.x)
				check("%s %s" % [name_, out], out.is_empty())
	quit(1 if bad else 0)
