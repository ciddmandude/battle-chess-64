class_name Demo extends Control
# Move tester: any piece against any other with any attack, reaction or victory pose. A separate program (see export_presets.cfg).
const KINDS := ["pawn", "knight", "bishop", "rook", "queen", "king"]
const OLD_DEATHS := {"knock": "Knocked out", "flat": "Flattened", "zap": "Zapped", "launch": "Launched", "nail": "Hammered in", "stagger": "Staggers"}
const TARGET := Vector3(0.85, 0, 0.85)
const SIDE := 372 # width of the panel
const NAVY := Color("14257e")
const CREAM := Color("fff6dc")
const GOLD := Color("ffc21f")
const RED := Color("e3202b")
var battle := Battle.new()
var frame := Tv.new()
var port := SubViewport.new()
var pad := Control.new() # the picture: drag to look around
var caption := Label.new()
var side := ScrollContainer.new()
var list := VBoxContainer.new()
var cast := {}
var pick := {"a": "knight", "v": "pawn", "attack": "kick", "win": "salute", "red": false}
var opt := {"speed": 1.0, "whole": true, "again": false, "film": true, "sound": true, "lines": 240, "crt": 0}
var last := Callable() # what Play again repeats
var tour: Array = [] # attacks still to show
var yaw := 0.0
var tilt := 0.3
var far := 5.4
var bank := 0.0

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	get_window().title = "Battle Chess 64: move tester"; get_window().min_size = Vector2i(900, 600)
	if DisplayServer.screen_get_usable_rect(get_window().current_screen).size.y < 1000: get_window().size = Vector2i(1100, 720); get_window().move_to_center()
	var back := ColorRect.new(); back.color = NAVY; back.set_anchors_preset(PRESET_FULL_RECT); add_child(back)
	add_child(frame); frame.add_child(port)
	port.own_world_3d = true; port.msaa_3d = Viewport.MSAA_4X; port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	port.add_child(load("res://stage.tscn").instantiate()); port.add_child(battle)
	battle.camera.make_current()
	add_child(pad); pad.gui_input.connect(drag)
	caption.add_theme_font_size_override("font_size", 22); caption.add_theme_color_override("font_color", CREAM); caption.add_theme_color_override("font_outline_color", NAVY); caption.add_theme_constant_override("outline_size", 10)
	caption.position = Vector2(16, 12); caption.mouse_filter = MOUSE_FILTER_IGNORE; add_child(caption)
	side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; add_child(side); side.add_child(list)
	list.size_flags_horizontal = SIZE_EXPAND_FILL; list.add_theme_constant_override("separation", 5)
	panel(); reset(); fit(); say("Choose an attack to see it")

# ---------------- the panel ----------------
func box(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(6); s.content_margin_left = 6; s.content_margin_right = 6; s.content_margin_top = 5; s.content_margin_bottom = 5
	return s
func button(text: String, on: bool, go: Callable, tint := CREAM) -> Button:
	var b := Button.new(); b.text = text; b.size_flags_horizontal = SIZE_EXPAND_FILL; b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	var ink := CREAM if tint == RED else NAVY
	for s in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(s, ink)
	b.add_theme_stylebox_override("normal", box(GOLD if on else tint)); b.add_theme_stylebox_override("hover", box((GOLD if on else tint).lerp(Color.WHITE, 0.35))); b.add_theme_stylebox_override("pressed", box(GOLD))
	b.pressed.connect(func(): go.call())
	return b
func head(text: String) -> void:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", 14); l.add_theme_color_override("font_color", GOLD); list.add_child(l)
func grid(cols: int, items: Array) -> void: # items: [text, chosen, what to do]
	var g := GridContainer.new(); g.columns = cols; g.size_flags_horizontal = SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 5); g.add_theme_constant_override("v_separation", 5)
	for i in items: g.add_child(button(i[0], i[1], i[2]))
	list.add_child(g)
func fresh_mark(name: String, new: bool) -> String: return name + ("  NEW" if new else "")
func panel() -> void:
	for c in list.get_children(): list.remove_child(c); c.queue_free()
	var a: Dictionary = Actor.load_kind(pick.a)
	list.add_child(button("Show all 12 new attacks", false, start_tour, RED))
	list.add_child(button("Play again (Space)", false, again))
	head("ATTACKER")
	grid(3, KINDS.map(func(k): return [k.capitalize(), k == pick.a, func(): pick.a = k; pick.attack = Moves.ATTACKS[k].keys()[0]; pick.win = Moves.WINS[k][0]; stand()]))
	head("DEFENDER")
	grid(3, KINDS.map(func(k): return [k.capitalize(), k == pick.v, func(): pick.v = k; stand()]))
	head("ATTACKS (click to play)")
	grid(2, a.attacks.keys().map(func(n): return [fresh_mark(a.attacks[n].label, Moves.ATTACKS[pick.a].has(n)), n == pick.attack, func(): pick.attack = n; play_attack()]))
	head("VICTORY POSES")
	grid(2, [["Original", pick.win == "victory", func(): pick.win = "victory"; play_move("a", "victory", "Original victory")], [fresh_mark(Moves.WINS[pick.a][1], true), pick.win != "victory", func(): pick.win = Moves.WINS[pick.a][0]; play_move("a", pick.win, Moves.WINS[pick.a][1])]])
	head("DEFENDER'S REACTIONS")
	var d := []
	for n in Moves.DEATHS: d.append([fresh_mark(Moves.DEATHS[n], true), false, func(): play_move("v", n, Moves.DEATHS[n])])
	for n in OLD_DEATHS: d.append([OLD_DEATHS[n], false, func(): play_move("v", n, OLD_DEATHS[n])])
	grid(2, d)
	head("PLAYBACK")
	grid(4, [[0.1, "10%"], [0.25, "25%"], [0.5, "50%"], [1.0, "100%"]].map(func(s): return [s[1], opt.speed == s[0], set_opt.bind("speed", s[0])]))
	grid(2, [["Whole fight", opt.whole, set_opt.bind("whole", true)], ["Just the blow", not opt.whole, set_opt.bind("whole", false)],
		[on_off("Fight camera", opt.film), opt.film, set_opt.bind("film", not opt.film)], [on_off("Repeat", opt.again), opt.again, set_opt.bind("again", not opt.again)],
		[on_off("Sound", opt.sound), opt.sound, set_opt.bind("sound", not opt.sound)], ["Swap colours", pick.red, func(): pick.red = not pick.red; stand()],
		["Lines: " + ("240" if opt.lines else "full"), false, set_opt.bind("lines", 0 if opt.lines else 240)], ["CRT: " + ["off", "light", "full"][opt.crt], false, set_opt.bind("crt", (opt.crt + 1) % 3)]])
func on_off(name: String, on: bool) -> String: return name + (": on" if on else ": off")
func set_opt(k: String, v) -> void:
	opt[k] = v
	battle.fx.sound_on = opt.sound; frame.tune(opt.crt); RenderingServer.global_shader_parameter_set("n64_dither", 1.0 if opt.lines else 0.0)
	panel()
func say(t: String) -> void: caption.text = t

# ---------------- playing moves ----------------
func reset() -> void:
	battle.stop()
	for a in cast.values(): battle.reveal(a, false)
	var got := []
	for q in [["a", pick.a, pick.red], ["v", pick.v, not pick.red]]:
		var key: String = q[0] + q[1] + str(q[2])
		if not cast.has(key): cast[key] = battle.make(q[1], "red" if q[2] else "blue")
		got.append(cast[key])
	battle.choice = pick.attack; battle.win = pick.win
	battle.stage(got[0], got[1], TARGET, Vector3.RIGHT)
	for a in got: battle.fresh(a)
	at_blows()
func at_blows() -> void: # both in place for the blow
	battle.A.position = battle.rel(-battle.reach_of(), 0, 0); battle.A.rotation.y = PI / 2
	battle.B.position = TARGET; battle.B.rotation.y = -PI / 2
func stand() -> void: tour.clear(); last = Callable(); panel(); reset(); say("%s against %s" % [pick.a.capitalize(), pick.v.capitalize()])
func start(f: Callable) -> void: last = f; f.call()
func again() -> void:
	tour.clear()
	if last.is_valid(): last.call()
	else: play_attack()
func play_attack() -> void: tour.clear(); start(run_attack)
func run_attack() -> void:
	panel(); reset()
	var att: Dictionary = battle.A.attacks[pick.attack]
	say("%s: %s\n%s: %s" % [pick.a.capitalize(), att.label, pick.v.capitalize(), Moves.DEATHS.get(att.death, OLD_DEATHS.get(att.death, ""))])
	if opt.whole and att.death != "stagger": # a stagger beats nobody, so there is no whole fight to show
		battle.A.position = battle.rel(-2 * Battle.TILE, 0, 0); battle.B.rotation.y = 0
		battle.run(func(r): await battle.duel(r, TARGET); await finish(r))
	else: battle.run(func(r): await blow(r); await finish(r))
func blow(r: Runner) -> void:
	var A := battle.A
	var B := battle.B
	A.mood = A.attacks[pick.attack].get("mood", "angry")
	await battle.wait(r, 0.3)
	battle.hit = battle.land.bind(pick.attack); A.play(pick.attack, 0.1)
	await battle.wait(r, 0.2)
	B.mood = "scared"; B.play("cower", 0.1)
	await battle.until(r, func(): return A.clip_name == "idle" and (B.done or B.clip_name == "idle"))
	A.mood = "open"
func play_move(who: String, clip: String, label: String) -> void:
	tour.clear()
	start(func():
		panel(); reset()
		var a: Actor = battle.A if who == "a" else battle.B
		say("%s: %s" % [a.kind.capitalize(), label])
		if who == "v": a.mood = "closed" if clip == "swoon" else "scared"
		else: battle.fx.sfx("win"); battle.reveal(battle.B, false); a.rotation.y = 0.65; a.position = battle.rel(-battle.reach_of() / 2, 0, 0) # as after a fight: alone, turned to the viewer
		battle.run(func(r):
			await battle.wait(r, 0.3)
			a.play(clip, 0.1 if who == "a" else 0.0)
			await battle.until(r, func(): return a.done or a.clip_name == "idle")
			await finish(r)))
func finish(r: Runner) -> void:
	await battle.wait(r, 0.7)
	(func(): # once this scene has ended
		if not tour.is_empty(): next_stop()
		elif opt.again and last.is_valid(): last.call()
		else: reset()).call_deferred()
func start_tour() -> void:
	tour.clear()
	for k in KINDS:
		for n in Moves.ATTACKS[k]: tour.append([k, n])
	next_stop()
func next_stop() -> void:
	var t: Array = tour.pop_front()
	pick.a = t[0]; pick.attack = t[1]; pick.win = Moves.WINS[t[0]][0]
	pick.v = KINDS[(KINDS.find(t[0]) + (2 if tour.size() % 2 else 3)) % 6]
	last = run_attack; run_attack()

# ---------------- picture and mouse ----------------
func fit() -> void:
	var room := Vector2(maxf(size.x - SIDE, 100), maxf(size.y, 100))
	var fine := minf(1, opt.lines / room.y) if opt.lines else 1.0
	var dots := Vector2i((room * fine).round()).clampi(2, 4096)
	if port.size != dots: port.size = dots
	if frame.size != Vector2(dots): frame.size = dots
	frame.scale = room / Vector2(dots); pad.size = room
	frame.material.set_shader_parameter("rows", 240.0)
	side.position = Vector2(room.x + 10, 8); side.size = Vector2(SIDE - 16, size.y - 16)
	battle.camera.fov = rad_to_deg(2 * atan(tan(0.3665) * maxf(1, 1.5 * room.y / room.x)))
func drag(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask != 0: yaw -= e.relative.x * 0.008; tilt = clampf(tilt + e.relative.y * 0.006, 0.02, 1.45); film_off()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: far = clampf(far * (0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 2, 14); film_off()
func film_off() -> void: # looking around by hand turns the fight camera off
	if opt.film and battle.running(): set_opt("film", false)
func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not e.echo and e.keycode == KEY_SPACE: again()
func _process(dt: float) -> void:
	bank += minf(dt, 0.1)
	while bank >= 1 / 30.0: bank -= 1 / 30.0; advance(1 / 30.0)
	fit()
func advance(dt: float) -> void:
	battle.step(dt * opt.speed, [battle.A, battle.B])
	if battle.shot != null and opt.film: return
	var mid := battle.rel(-battle.reach_of() / 2, 0.42 * battle.tall(), 0)
	var out := battle.rel(sin(yaw - 0.18) * cos(tilt), sin(tilt), cos(yaw - 0.18) * cos(tilt)) - TARGET
	battle.view(mid + out * far * (1.0 if battle.B.visible or battle.A.clip_name != pick.win else 0.65), mid)
