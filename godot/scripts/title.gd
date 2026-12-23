class_name Title extends Control
# Two screens: the main menu, then a box for each player to join. Devices: KEYS is mouse and keyboard, 0 and up are controllers.
signal picked(what: String) # "new", "continue", "settings", "quit"; "start" once players have joined
signal levelled(level: String)
signal sound(what: String)

const NOBODY := -9
const KEYS := -1
const LEVELS := ["easy", "medium", "hard"]
const SIDES := ["blue", "red"]
var slots := [NOBODY, NOBODY] # Player 1 (Blue), Player 2 (Red)
var aims := {} # device not joined yet -> the box it points at: -1 none, 0, 1
var pads: Array = [] # connected controllers, in the order they turned up
var level := "easy"
var can_continue := false
var joining := false # which of the two screens is up
var fresh := true # joining for a new game, or to go on with the old one
var shade := ColorRect.new()
var logo := TextureRect.new()
var main := VBoxContainer.new()
var gather_ := VBoxContainer.new()
var lock := 0 # no button presses count until then, so the press that joins does not also start
var boxes := []
var middle := VBoxContainer.new()
var waiting := UI.label("") # controllers still in the middle
var items: Array[Button] = [] # main menu
var starts: Array[Button] = [] # start and back on the joining screen
var at := 0

func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT); theme = UI.make_theme()
	shade.set_anchors_preset(PRESET_FULL_RECT); add_child(shade)
	var all := VBoxContainer.new(); all.set_anchors_preset(PRESET_FULL_RECT); all.alignment = BoxContainer.ALIGNMENT_CENTER; all.add_theme_constant_override("separation", 5); all.mouse_filter = MOUSE_FILTER_IGNORE; add_child(all)
	logo.texture = load("res://assets/logo.png"); logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; logo.mouse_filter = MOUSE_FILTER_IGNORE; all.add_child(logo)
	main.size_flags_horizontal = SIZE_SHRINK_CENTER; main.add_theme_constant_override("separation", 2); main.mouse_filter = MOUSE_FILTER_IGNORE; all.add_child(main)
	for m in [["Continue", "continue"], ["New game", "new"], ["Settings", "settings"], ["Quit", "quit"]]: items.append(button(m[0], m[1], main, items.size()))
	gather_.add_theme_constant_override("separation", 3); gather_.mouse_filter = MOUSE_FILTER_IGNORE; all.add_child(gather_)
	var line := HBoxContainer.new(); line.alignment = BoxContainer.ALIGNMENT_CENTER; line.add_theme_constant_override("separation", 0); line.mouse_filter = MOUSE_FILTER_IGNORE; gather_.add_child(line)
	for i in 2:
		var b := PanelContainer.new()
		b.custom_minimum_size = Vector2(140, 118); b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: click(i))
		var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 3); v.mouse_filter = MOUSE_FILTER_IGNORE; b.add_child(v)
		boxes.append(b); line.add_child(b)
		if i == 0: line.add_child(middle)
	middle.custom_minimum_size.x = 36; middle.alignment = BoxContainer.ALIGNMENT_CENTER; middle.mouse_filter = MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 4); row.mouse_filter = MOUSE_FILTER_IGNORE; gather_.add_child(row)
	for m in [["Start game", "start"], ["Back", "menu"]]: starts.append(button(m[0], m[1], row, starts.size()))
	gather_.add_child(waiting)
	gather_.add_child(UI.guide(["A", "to join ", "B", "to back out"]))
func button(text: String, value: String, into: Container, i: int) -> Button:
	var b := Button.new(); b.text = text.to_upper(); b.focus_mode = FOCUS_NONE; b.set_meta("value", value); b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	if into == main: b.custom_minimum_size.x = 100
	b.pressed.connect(func(): choose(value)); b.mouse_entered.connect(func(): light(i)); into.add_child(b)
	return b
func open(resumable: bool) -> void: # the main menu
	can_continue = resumable; visible = true; joining = false; show_screen()
	at = 0 if resumable else 1
	draw_all()
func gather(new_one: bool) -> void: # the joining screen
	fresh = new_one; joining = true; aims = {}; at = 0; show_screen(); draw_all()
func show_screen() -> void:
	lock = Time.get_ticks_msec() + 600
	main.visible = not joining; gather_.visible = joining
	logo.custom_minimum_size.y = 56 if joining else 116
	shade.color = Color(0.04, 0.07, 0.27, 0.62 if joining else 0.2)
func choose(value: String) -> void:
	if value == "menu": sound.emit("step"); open(can_continue)
	else: picked.emit(value)
func buttons() -> Array[Button]: return starts if joining else items

# ---------------- joining and backing out ----------------
func joined() -> int: return slots.filter(func(s): return s != NOBODY).size()
func plug(dev: int) -> void:
	if not dev in pads: pads.append(dev)
	draw_all()
func unplug(dev: int) -> void: pads.erase(dev); aims.erase(dev); draw_all()
func join(dev: int, i: int) -> void:
	if slots[i] != NOBODY: sound.emit("bonk"); return
	var was := slots.find(dev)
	if was >= 0: slots[was] = NOBODY
	slots[i] = dev; aims.erase(dev); lock = Time.get_ticks_msec() + 600; at = 0
	sound.emit("twinkle"); draw_all()
func leave(dev: int) -> void:
	var i := slots.find(dev)
	if i < 0: return
	slots[i] = NOBODY; aims[dev] = i; sound.emit("poof"); draw_all()
func click(i: int) -> void: # the mouse: join, move to the other box, or click your own box to back out
	if slots[i] == KEYS: leave(KEYS); aims.erase(KEYS); draw_all()
	else: join(KEYS, i)
func press() -> void:
	if Time.get_ticks_msec() >= lock and not buttons()[at].disabled: choose(buttons()[at].get_meta("value"))
func act(dev: int, what: String) -> void:
	if not joining: # anyone may work the main menu
		if what == "up" or what == "down": step(-1 if what == "up" else 1)
		elif what == "ok" or what == "start": press()
		return
	if dev in slots:
		match what:
			"left", "right": step(-1 if what == "left" else 1)
			"up", "down":
				if joined() == 1: set_level(LEVELS[clampi(LEVELS.find(level) + (1 if what == "up" else -1), 0, 2)])
			"back": leave(dev)
			"ok", "start": press()
		return
	var a: int = aims.get(dev, -1)
	match what:
		"left", "right": # each press goes one step: left box, middle, right box
			var x := clampi([0, -1, 1][a + 1] + (-1 if what == "left" else 1), -1, 1)
			aims[dev] = [0, -1, 1][x + 1]; sound.emit("step"); draw_all()
		"ok":
			if a >= 0: join(dev, a)
		"back": choose("menu")
func step(by: int) -> void:
	var list := buttons()
	for k in list.size():
		at = posmod(at + by, list.size())
		if not list[at].disabled: break
	sound.emit("step"); draw_menu()
func light(i: int) -> void:
	if not buttons()[i].disabled: at = i; draw_menu()
func set_level(l: String) -> void:
	if l != level: level = l; levelled.emit(l); sound.emit("step"); draw_all()

# ---------------- drawing ----------------
func name_of(dev: int) -> String: return "Mouse + keyboard" if dev == KEYS else "Controller %d" % (pads.find(dev) + 1)
func token(dev: int) -> PanelContainer: # a controller that has not joined yet
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(UI.CREAM, 2, 0, Vector2(4, 2))); p.size_flags_horizontal = SIZE_SHRINK_CENTER; p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(UI.label(name_of(dev), 8, UI.NAVY))
	return p
func clear(c: Container) -> void:
	for x in c.get_children(): c.remove_child(x); x.queue_free()
func draw_all() -> void:
	for i in 2:
		var dev: int = slots[i]
		var team: Color = UI.TEAM[SIDES[i]]
		var pointed := aims.keys().filter(func(d): return aims[d] == i)
		var edge := UI.GOLD if dev != NOBODY else (Color.WHITE if pointed.size() else Color(UI.CREAM, 0.45))
		boxes[i].add_theme_stylebox_override("panel", UI.box(Color(team.darkened(0.25), 0.93) if dev != NOBODY else Color(team.darkened(0.62), 0.86), 4, 2 if dev != NOBODY or pointed.size() else 1, Vector2(6, 5), edge))
		var v: Container = boxes[i].get_child(0)
		clear(v)
		v.add_child(UI.label("PLAYER %d" % (i + 1), 16)); v.add_child(UI.label("Blue, goes first" if i == 0 else "Red"))
		if dev != NOBODY:
			v.add_child(UI.label(name_of(dev), 8, UI.GOLD))
			v.add_child(UI.label("Click or Esc\nto back out") if dev == KEYS else UI.guide(["B", "to back out"]))
			continue
		if joined() == 1:
			v.add_child(UI.label("Computer plays\nif nobody joins", 8, UI.GOLD))
			var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 2); h.mouse_filter = MOUSE_FILTER_IGNORE; v.add_child(h)
			for l in LEVELS:
				var b := Button.new(); b.text = l.to_upper(); b.focus_mode = FOCUS_NONE; UI.paint_button(b, l == level, 2); b.pressed.connect(set_level.bind(l)); h.add_child(b)
			v.add_child(UI.label("Up/down: level"))
		if pointed.is_empty():
			if joined() == 0 or not KEYS in slots: v.add_child(UI.label("Click to join"))
		for d in pointed: v.add_child(token(d) if d != KEYS else UI.label("Enter to join"))
		if pointed.any(func(d): return d >= 0): v.add_child(UI.guide(["A", "to join"]))
	clear(middle)
	middle.add_child(UI.label("VS", 16, UI.GOLD))
	var idle := pads.filter(func(d): return not d in slots and aims.get(d, -1) < 0).map(func(d): return str(pads.find(d) + 1))
	waiting.text = "Controller: left or right" if idle.is_empty() else "Controller %s: left or right" % ", ".join(idle)
	waiting.add_theme_color_override("font_color", UI.CREAM if idle.is_empty() else UI.GOLD)
	draw_menu()
func draw_menu() -> void:
	items[0].disabled = not can_continue
	starts[0].text = "START GAME" if fresh else "CONTINUE GAME"; starts[0].disabled = joined() == 0
	var list := buttons()
	for i in list.size():
		if not list[i].disabled: UI.paint_button(list[i], i == at)
