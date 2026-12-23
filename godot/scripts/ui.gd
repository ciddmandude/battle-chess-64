class_name UI extends Control
# Everything drawn over the board: whose turn it is, Skip, and the menus. Knows nothing about chess.
# All sizes are for a picture of 240 lines, at least 320 across (Game.fit). The font needs 8 of those lines, or 16.
# Menus are lists of buttons steered by Game, so mouse, keyboard and controllers all work them the same way.
signal chose(value: String) # a menu line was picked
signal turned(value: String, by: int) # left or right on a menu line
signal menu # the turn marker was clicked
signal skipped

const NAVY := Color("14257e")
const CREAM := Color("fff6dc")
const GOLD := Color("ffc21f")
const TEAM := {"blue": Color("1c49ff"), "red": Color("f01c24"), "": Color("8f93a8")}
const PAD := {"A": Color("1f7f14"), "B": Color("cf1822"), "X": Color("2f6fe0")}
var board := TextureRect.new() # the 3D picture, stretched softly
var marker := PanelContainer.new()
var chip := Panel.new()
var say := Label.new()
var hint := Label.new()
var skip := Button.new()
var veil := ColorRect.new() # dims the game behind a menu
var panel := PanelContainer.new()
var heading := Label.new()
var words := Label.new()
var rows := BoxContainer.new()
var foot := Label.new() # more about the highlighted line
var about: Array = [] # the words for it, by line
const WIDE := 288 # of the words in a menu: 36 letters
var page := "" # which menu is open
var lines: Array[Button] = []
var extras: Array = [] # a second button on the line, or null
var at := -1 # the highlighted line
var aside := false # the second button is highlighted instead

static func box(color: Color, radius := 2, border := 0, pad := Vector2(5, 3), edge := GOLD) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color; s.set_corner_radius_all(radius); s.set_border_width_all(border); s.border_color = edge
	s.anti_aliasing_size = 0.3
	s.content_margin_left = pad.x; s.content_margin_right = pad.x; s.content_margin_top = pad.y; s.content_margin_bottom = pad.y
	return s
static func label(text: String, size_ := 8, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text; l.uppercase = true; l.add_theme_font_size_override("font_size", size_); l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.mouse_filter = MOUSE_FILTER_IGNORE
	return l
static func badge(letter: String) -> PanelContainer: # a controller button
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(PAD[letter], 5, 1, Vector2(2, 2), CREAM)); p.mouse_filter = MOUSE_FILTER_IGNORE; p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.add_child(label(letter, 8, Color.WHITE))
	return p
static func guide(parts: Array) -> HBoxContainer: # words with controller buttons between them
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 4); h.mouse_filter = MOUSE_FILTER_IGNORE
	for p in parts: h.add_child(badge(p) if PAD.has(p) else label(p))
	return h
static func paint_button(b: Button, lit: bool) -> void:
	for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, box(GOLD if lit else CREAM, 2, 1, Vector2(5, 3), Color.WHITE if lit else CREAM))
static func pointing(b: Button, then: Callable) -> void: # only a mouse that really moves: a menu may open under one lying still
	b.gui_input.connect(func(e): if e is InputEventMouseMotion and e.relative != Vector2.ZERO: then.call())
static func make_theme() -> Theme:
	var font: FontFile = load("res://assets/fonts/PressStart2P-Regular.ttf")
	var th := Theme.new()
	th.default_font = font; th.default_font_size = 8
	th.set_stylebox("normal", "Button", box(CREAM)); th.set_stylebox("hover", "Button", box(GOLD)); th.set_stylebox("pressed", "Button", box(GOLD)); th.set_stylebox("disabled", "Button", box(Color(CREAM, 0.35), 2, 1, Vector2(5, 3), Color.TRANSPARENT))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_hover_pressed_color"]: th.set_color(c, "Button", NAVY)
	th.set_color("font_color", "Label", CREAM)
	th.set_stylebox("panel", "PanelContainer", box(NAVY, 4, 1, Vector2(8, 7)))
	return th
func _init() -> void:
	theme = make_theme()
	set_anchors_preset(PRESET_FULL_RECT)
	board.set_anchors_preset(PRESET_FULL_RECT); board.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	board.stretch_mode = TextureRect.STRETCH_SCALE; board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; board.mouse_filter = MOUSE_FILTER_STOP
	add_child(board)

	marker.add_theme_stylebox_override("panel", box(Color(NAVY, 0.88), 3, 1, Vector2(5, 3))); add_child(marker)
	marker.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, 2); marker.grow_horizontal = GROW_DIRECTION_BOTH
	marker.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	marker.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: menu.emit())
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); h.mouse_filter = MOUSE_FILTER_IGNORE; marker.add_child(h)
	chip.custom_minimum_size = Vector2(8, 8); chip.size_flags_vertical = SIZE_SHRINK_CENTER; chip.mouse_filter = MOUSE_FILTER_IGNORE; h.add_child(chip)
	h.add_child(say); h.add_child(hint); hint.uppercase = true; hint.add_theme_color_override("font_color", GOLD); say.uppercase = true

	skip.text = "SKIP (SPACE OR X)"; skip.focus_mode = FOCUS_NONE; skip.pressed.connect(func(): skipped.emit()); add_child(skip)
	skip.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 4); skip.grow_horizontal = GROW_DIRECTION_BEGIN; skip.grow_vertical = GROW_DIRECTION_BEGIN

	veil.set_anchors_preset(PRESET_FULL_RECT); veil.visible = false; add_child(veil)
	veil.add_child(panel); panel.grow_horizontal = GROW_DIRECTION_BOTH
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 4); panel.add_child(v)
	heading.uppercase = true; heading.add_theme_color_override("font_color", GOLD)
	for l in [heading, words]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	words.add_theme_constant_override("line_spacing", 2)
	rows.add_theme_constant_override("separation", 2); rows.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(rows)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; foot.uppercase = true; v.add_child(foot)

# Text is in capitals, except on the pause page: the list of moves needs its small letters.
# items: [label, value, disabled, label and value of a second button]. low: at the bottom without dimming, so the board stays in view and in use.
func open(name_: String, title: String, text: String, items: Array, upright := true, low := false, start := 0, about_ := []) -> void:
	page = name_; heading.text = title; heading.add_theme_font_size_override("font_size", 16 if title.length() * 16 <= WIDE else 8)
	about = about_; foot.visible = not about.is_empty(); foot.custom_minimum_size.x = WIDE if foot.visible else 0
	words.text = wrap_words(text); words.uppercase = name_ != "pause"; words.visible = text != ""; rows.vertical = upright
	for b in rows.get_children(): rows.remove_child(b); b.queue_free()
	lines = []; extras = []
	for i in items.size():
		var b := Button.new()
		b.text = items[i][0].to_upper(); b.focus_mode = FOCUS_NONE; b.disabled = items[i].size() > 2 and items[i][2]; b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.set_meta("value", items[i][1])
		b.pressed.connect(func(): chose.emit(items[i][1])); pointing(b, func(): light(i))
		lines.append(b); extras.append(null)
		if items[i].size() < 4: rows.add_child(b); continue
		var x := Button.new()
		x.text = items[i][3][0].to_upper(); x.focus_mode = FOCUS_NONE; x.mouse_default_cursor_shape = CURSOR_POINTING_HAND; x.set_meta("value", items[i][3][1])
		x.pressed.connect(func(): chose.emit(items[i][3][1])); pointing(x, func(): light(i, true))
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 2); h.add_child(b); h.add_child(x); b.size_flags_horizontal = SIZE_EXPAND_FILL
		rows.add_child(h); extras[i] = x
	at = -1
	light(start)
	veil.color = Color(0.04, 0.07, 0.27, 0.0 if low else 0.55); veil.mouse_filter = MOUSE_FILTER_IGNORE if low else MOUSE_FILTER_STOP; veil.visible = true
	panel.reset_size()
	panel.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM if low else PRESET_CENTER, PRESET_MODE_MINSIZE, 5)
	panel.grow_vertical = GROW_DIRECTION_BEGIN if low else GROW_DIRECTION_BOTH
func _ready() -> void: # its size is only known once the font is in place
	skip.reset_size(); skip.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 4)
static func wrap_words(text: String) -> String: # lines of about the same length, so no word is left on its own
	var out := []
	for l in text.split("\n"):
		var room := ceili(l.length() / ceilf(l.length() * 8.0 / WIDE)) if l != "" else 0
		var best := []
		while true: # the narrowest width that needs no extra line
			best = [""]
			for w in l.split(" "):
				if best[-1] != "" and best[-1].length() + 1 + w.length() > room: best.append("")
				best[-1] += ("" if best[-1] == "" else " ") + w
			if best.size() * WIDE < l.length() * 8 + WIDE or room * 8 >= WIDE: break
			room += 1
		out += best
	return "\n".join(out)
func close() -> void: page = ""; veil.visible = false
func asking() -> bool: return page != "" and page != "over"
func light(i: int, second := false) -> void:
	if i >= 0 and i < lines.size() and lines[i].disabled: return
	foot.text = about[i] if i >= 0 and i < about.size() else ""
	at = i; aside = second and i >= 0 and extras[i] != null
	for k in lines.size():
		paint_button(lines[k], k == at and not aside)
		if extras[k] != null: paint_button(extras[k], k == at and aside)
func steer(what: String) -> bool: # true if it did something
	var step: int = {"up": -1, "down": 1}.get(what, 0) if rows.vertical else {"left": -1, "right": 1}.get(what, 0)
	if step != 0:
		var i := at if at >= 0 else (-1 if step > 0 else 0)
		for k in lines.size():
			i = posmod(i + step, lines.size())
			if not lines[i].disabled: break
		light(i, aside)
		return true
	if at < 0: return false
	if what == "ok" or what == "start": chose.emit((extras[at] if aside else lines[at]).get_meta("value"))
	elif extras[at] != null and (what == "left" or what == "right"): light(at, what == "right")
	elif what == "left": turned.emit(lines[at].get_meta("value"), -1)
	elif what == "right": turned.emit(lines[at].get_meta("value"), 1)
	else: return false
	return true
func set_chip(side: String) -> void: chip.add_theme_stylebox_override("panel", box(TEAM[side], 4, 1, Vector2.ZERO, CREAM))
