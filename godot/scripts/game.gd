class_name Game extends Control
# Chess on the battle board. Rules decides what is legal; Battle plays the scenes; Title says who plays; UI shows the words and menus.

const TILE := Battle.TILE
const STEP := 1.0 / 30 # the picture runs at a fixed 30 frames a second, like the originals
const SLOTS := 8
const OLD_SAVE := "user://game.json" # the single automatic save of earlier versions
const OPTIONS := "user://options.cfg"
const FOCUS := Vector3(0, -0.9, 0)
const HOME_RADIUS := 17.4
const HOME_PHI := 0.7
const LOST := ["queen", "rook", "bishop", "knight", "pawn"] # the order captured pieces are listed in
const LOOK := {"last": [null, "ffd84a", 0.34], "chosen": [null, "ffd21f", 0.75], "check": [null, "ff2a1a", 0.62], "move": ["mark_move", "2fe06a", 0.95], "take": ["mark_take", "ff3020", 0.95], "castle": ["mark_move", "35d8ff", 0.95], "castle_rook": ["mark_take", "35d8ff", 0.95], "hover": ["mark_hover", "ffffff", 0.85]}

const SETTINGS := [["fights", "Fights", [["on", true], ["off", false]]], ["flip", "Turn board to each player", [["on", true], ["off", false]]], ["sound", "Sound", [["on", true], ["off", false]]],
	["lines", "Picture", [["240 lines (N64)", 240], ["480 lines", 480], ["full", 0]]], ["shape", "Aspect ratio", [["fill", "fill"], ["4:3", "4:3"], ["16:9", "16:9"]]], ["crt", "CRT filter", [["off", 0], ["light", 1], ["full", 2]]], ["full", "Full screen (F11)", [["on", true], ["off", false]]], ["level", "Computer", [["easy", "easy"], ["medium", "medium"], ["hard", "hard"]]]]
const BUTTONS := {JOY_BUTTON_A: "ok", JOY_BUTTON_B: "back", JOY_BUTTON_START: "start", JOY_BUTTON_Y: "talk", JOY_BUTTON_X: "erase"}
const ARROWS := {JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT}

var ui := UI.new()
var title := Title.new()
var link := Online.new(self) # a game against another PC
var by_pad := false # the last button pressed was on a controller
var playing := false # false on the title screen
var sticks := {} # controller -> what it is holding down
var last_spot := {} # side -> where its marker was last
var frame := Tv.new() # enlarges the screen to the window and passes the mouse on
var screen := SubViewport.new() # everything you see, drawn with as many lines as the Picture setting says
var port := SubViewport.new() # the 3D part of it
var battle := Battle.new()
var trees: Array[Node3D] = []
var packs := {} # attacks and victory poses still to come, by piece
var dealt := {} # the last one of each
var lines := 240
var shape := "4:3" # of the picture; the rest of the window is black
var fights := true
var flip := true
var bank := 0.0
var persist := true # tests switch this off
var folder := "user://saves"
var slot := 0 # where this game was last saved or loaded, 0 for nowhere
var saved := "" # its moves as they are in that slot
var leaving := "" # where to go once an unsaved game is dealt with: "title", "again" or "quit"
var foe := "" # the computer's level, or "" for two players
var you := "blue" # your side against the computer
var brain: Brain = null # thinking, or done and waiting for the scene to end
var thread: Thread = null
var pause := 0.0 # a breath between your scene and its move
var strays := 0 # answers Rules refused; should stay 0

# the game so far
var states: Array = []
var moves: Array = []
var keys: Array = []
var texts: Array = []
var over := {}
var options: Array = [] # legal moves right now
var cast := {} # rules piece id -> animated piece
var spare: Array[Actor] = []
var busy := false
var moving := false # busy with a move, not just with the camera
var chosen := -1
var note := "" # a word about castling, beside whose turn it is
var cursor := -1
var hover := -1
var pointed := -1 # the square under the mouse
var press = null
var dragging := false
var orbit := Vector3(HOME_RADIUS, HOME_PHI, PI) # distance, height angle, turn
var seat_now := "blue" # whose side the camera sits on
var marks: Array[MeshInstance3D] = []
var looks := {}

func _ready() -> void:
	var bars := ColorRect.new(); bars.color = Color.BLACK; bars.set_anchors_preset(PRESET_FULL_RECT); bars.mouse_filter = MOUSE_FILTER_IGNORE; add_child(bars)
	add_child(frame); frame.add_child(screen); screen.add_child(ui)
	screen.size_2d_override_stretch = true; screen.snap_2d_transforms_to_pixel = true; screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_window().min_size = Vector2i(640, 480)
	port.own_world_3d = true; port.msaa_3d = Viewport.MSAA_4X; port.render_target_update_mode = SubViewport.UPDATE_ONCE; port.audio_listener_enable_3d = false
	screen.add_child(port)
	var st: Node3D = load("res://stage.tscn").instantiate()
	port.add_child(st); port.add_child(battle)
	battle.camera.make_current()
	for c in st.get_children():
		if String(c.name).begins_with("Tree"): trees.append(c)
	ui.board.texture = port.get_texture()
	for k in LOOK:
		looks[k] = Effects.material("clear", Color(LOOK[k][1]), LOOK[k][2], LOOK[k][0])
		looks[k].set_shader_parameter("unlit", 1.0); looks[k].set_shader_parameter("pull", 0.998)
		looks[k].render_priority = 2 if k == "hover" else 1
	ui.board.gui_input.connect(board_input)
	ui.board.mouse_exited.connect(func(): hover = -1; paint())
	ui.chose.connect(on_answer); ui.turned.connect(turn_setting); ui.menu.connect(pause_menu)
	ui.add_child(title); ui.move_child(title, ui.veil.get_index()) # below the menus: clicks follow this order, not what is drawn in front
	title.picked.connect(on_title); title.sound.connect(func(s): battle.fx.sfx(s));
	for d in Input.get_connected_joypads():
		if Input.is_joy_known(d): title.plug(d)
	Input.joy_connection_changed.connect(plugged)
	if persist and DisplayServer.screen_get_usable_rect(get_window().current_screen).size.y < 1000: get_window().size = Vector2i(960, 720); get_window().move_to_center()
	load_options(); fit()
	if not persist: folder = "user://saves_test_%d" % OS.get_process_id()
	else: bring_old_save()
	get_tree().auto_accept_quit = false
	to_title()

# ---------------- positions ----------------
# Seen from Blue the files run left to right, a to h, with a1 a dark square.
static func pos(f: float, r: float) -> Vector3: return Vector3((3.5 - f) * TILE, 0, (r - 3.5) * TILE)
static func where(s: int) -> Vector3: return pos(s & 7, s >> 3)
static func facing(side: String) -> float: return 0.0 if side == "blue" else PI
func now() -> Dictionary: return states.back()

# ---------------- keeping the game ----------------
func begin(st := Rules.start()) -> void:
	states = [st]; moves = []; keys = [Rules.key(st)]; texts = []; refresh()
func refresh() -> void:
	over = Rules.result(now(), keys); options = Rules.legal(now()) if over.is_empty() else []
func record(m: Dictionary) -> void:
	texts.append(Rules.san(now(), m)); moves.append(m); states.append(Rules.play(now(), m)); keys.append(Rules.key(now())); refresh()
func find_move(from: int, to: int, promo := "") -> Dictionary:
	for m in options:
		if m.from == from and m.to == to and m.get("promo", "") == promo: return m
	return {}
func move_list() -> Array: return moves.map(func(m): return [m.from, m.to, m.get("promo", "")])
func slot_file(n: int) -> String: return "%s/slot_%d.json" % [folder, n]
func read_slot(n: int) -> Dictionary: # {} if empty
	if not FileAccess.file_exists(slot_file(n)): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(slot_file(n)))
	return d if d is Dictionary and d.get("moves") is Array and d.moves.size() > 0 else {}
func has_saves() -> bool: return range(1, SLOTS + 1).any(func(n): return not read_slot(n).is_empty())
func write_slot(n: int, list: Array, level: String, side: String) -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	var f := FileAccess.open(slot_file(n), FileAccess.WRITE)
	if f == null: return false
	return f.store_string(JSON.stringify({"moves": list, "foe": level, "you": side, "when": Time.get_datetime_string_from_system()}))
func describe(d: Dictionary) -> String:
	var t := Time.get_datetime_dict_from_datetime_string(str(d.get("when", "")), false)
	var month: String = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][clampi(int(t.get("month", 1)) - 1, 0, 11)]
	return "Move %d - %d %s %02d:%02d" % [d.moves.size() / 2 + 1, t.get("day", 1), month, t.get("hour", 0), t.get("minute", 0)]
func players(d: Dictionary) -> String:
	var level := str(d.get("foe", ""))
	return "%s, %s next" % ["Two players" if level == "" else "%s v computer (%s)" % ["Red" if d.get("you", "") == "red" else "Blue", level], "Red" if d.moves.size() % 2 else "Blue"]
func replay(list: Array) -> bool:
	begin()
	for e in list:
		if not (e is Array and e.size() == 3): return false
		var m := find_move(int(e[0]), int(e[1]), str(e[2]))
		if m.is_empty(): return false
		record(m)
	return true
func bring_old_save() -> void: # an unfinished game from before there were slots moves into the first free one
	if not FileAccess.file_exists(OLD_SAVE): return
	var list = JSON.parse_string(FileAccess.get_file_as_string(OLD_SAVE))
	if list is Array and not list.is_empty() and replay(list) and over.is_empty():
		var free := range(1, SLOTS + 1).filter(func(n): return not FileAccess.file_exists(slot_file(n)))
		if free.is_empty() or not write_slot(free[0], list, "", "blue"): return
	DirAccess.remove_absolute(OLD_SAVE)
func unsaved() -> bool: return playing and not moves.is_empty() and over.is_empty() and JSON.stringify(move_list()) != saved

# ---------------- save, load and leave menus ----------------
func save_menu(word := "") -> void:
	var items := []
	var about := []
	var start := slot - 1
	for n in range(1, SLOTS + 1):
		var d := read_slot(n)
		if start < 0 and d.is_empty(): start = n - 1
		items.append(["%d. %s" % [n, "Empty" if d.is_empty() else describe(d)], "save %d" % n]); about.append("" if d.is_empty() else players(d))
	ui.open("save", "Save game", word, items + [["Back", "back"]], true, false, maxi(start, 0), about)
func save_to(n: int, sure := false) -> void:
	if not sure and n != slot and not read_slot(n).is_empty():
		ui.open("replace", "Replace this save?", describe(read_slot(n)) + "\n" + players(read_slot(n)), [["Keep it", "back"], ["Replace", "replace %d" % n]], false)
		return
	if not write_slot(n, move_list(), foe, you): save_menu("Could not save. Is the disk full?"); return
	slot = n; saved = JSON.stringify(move_list()); battle.fx.sfx("twinkle"); ui.close()
	if leaving != "": go()
	else: pause_menu("Saved in slot %d" % n)
func load_menu(word := "", start := 0) -> void:
	var items := []
	var about := []
	for n in range(1, SLOTS + 1):
		var d := read_slot(n)
		if not d.is_empty(): items.append(["%d. %s" % [n, describe(d)], "load %d" % n, false, ["Delete", "ask %d" % n]]); about.append(players(d))
	title.can_continue = not items.is_empty(); title.draw_menu()
	if items.is_empty(): ui.close(); title.open(false); return
	ui.open("load", "Load game", word, items + [["Back", "back"]], true, false, mini(start, items.size() - 1), about)
func load_from(n: int) -> void:
	var d := read_slot(n)
	if d.is_empty() or not replay(d.moves) or not over.is_empty():
		begin(); sync(); load_menu("Save %d is damaged and cannot be opened." % n); return
	slot = n; saved = JSON.stringify(move_list())
	if d.get("foe", "") in Title.LEVELS: title.level = d.foe
	ui.close(); sync(); title.gather(false)
func leave(to: String) -> void: # nothing is saved by itself, so ask before a game is lost
	leaving = to
	if to == "again" and link.on: leaving = ""; link.ask("again"); return # nothing is lost until the other player agrees
	if not unsaved(): go(); return
	ui.open("leave", "This game is not saved", "Leave now and it will be lost." if slot == 0 else "Moves since your last save will be lost.", [["Save game", "save"], ["Leave without saving", "drop"], ["Keep playing", "back"]])
func go() -> void:
	var to := leaving
	leaving = ""
	match to:
		"title": to_title()
		"again": new_game()
		"quit": get_tree().quit()

func load_options() -> void:
	var c := ConfigFile.new()
	if persist: c.load(OPTIONS)
	for k in [["fights", true], ["flip", true], ["sound", true], ["full", false], ["lines", 240], ["shape", "4:3"], ["crt", 2]]: set_option(k[0], c.get_value("game", k[0], k[1]), false)
	var l: String = c.get_value("game", "level", "easy")
	if l in Title.LEVELS: title.level = l
	for k in [["host_port", str(Net.PORT)], ["join_port", str(Net.PORT)], ["join_ip", ""]]:
		var v := str(c.get_value("game", k[0], k[1]))
		if not (Net.good_ip(v) if k[0] == "join_ip" else Net.good_port(v)): v = k[1]
		match k[0]:
			"host_port": link.host_port = int(v)
			"join_port": link.to_port = v
			"join_ip": link.to_ip = v
func keep(what: String, value) -> void:
	if not persist: return
	var c := ConfigFile.new()
	c.load(OPTIONS); c.set_value("game", what, value); c.save(OPTIONS)
func option_value(what: String):
	match what:
		"fights": return fights
		"flip": return flip
		"sound": return battle.fx.sound_on
		"lines": return lines
		"shape": return shape
		"crt": return frame.crt
		"full": return get_window().mode == Window.MODE_FULLSCREEN
		"level": return title.level
func set_option(what: String, value, by_hand := true) -> void:
	match what:
		"fights": fights = value
		"flip":
			flip = value
			if by_hand and playing and not busy: sit()
		"sound": battle.fx.sound_on = value
		"lines":
			lines = value; RenderingServer.global_shader_parameter_set("n64_dither", 0.0 if value == 0 else 1.0)
		"shape": shape = value
		"crt": frame.tune(value)
		"full":
			if by_hand or value: get_window().mode = Window.MODE_FULLSCREEN if value else Window.MODE_WINDOWED
		"level":
			title.level = value
			if foe != "": opponent(value, you)
	if by_hand: keep(what, value)
func opponent(level: String, side: String) -> void: # "" for two people; takes effect at once, also in the middle of a game
	foe = level; you = side; chosen = -1
	forget(); consider()
	if not busy and seat() != seat_now: sit()
	paint(); report()

# ---------------- pieces on the board ----------------
func actor(p: Dictionary) -> Actor:
	if not cast.has(p.id):
		var a: Actor = null
		for i in spare.size():
			if spare[i].kind == p.type and spare[i].side == p.color:
				a = spare.pop_at(i); break
		if a == null: a = battle.make(p.type, p.color)
		settle_in(a); cast[p.id] = a
	return cast[p.id]
func settle_in(a: Actor) -> void: # idle, each at its own moment
	battle.fresh(a); a.t = randf() * a.clip.dur
func sync() -> void: # put everything exactly where the rules say it is
	battle.stop(); battle.stage(null, null, Vector3.ZERO, Vector3.RIGHT)
	var st := now()
	var here := {}
	for p in st.board:
		if p != null: here[p.id] = true
	for id in cast.keys():
		if not here.has(id):
			var a: Actor = cast[id]
			battle.fresh(a); battle.reveal(a, false); cast.erase(id); spare.append(a)
	var checked := Rules.king_at(st, st.turn) if Rules.in_check(st) else -1
	for s in 64:
		if st.board[s] == null: continue
		var a := actor(st.board[s])
		if a.clip_name != "idle" or a.mood != "open" or not a.visible or a.speed != 1: settle_in(a)
		a.position = where(s); a.last_p = null; a.rotation.y = facing(a.side)
		if s == checked:
			a.mood = "scared"; a.play("guard" if over.is_empty() else "surrendered", 0)
			if not over.is_empty(): a.n.WhiteFlag.visible = true; a.weapon.visible = false
func hide_if(keep: Array, test: Callable) -> Array:
	var gone := cast.values().filter(func(a): return a.visible and not a in keep and test.call(a.position))
	for a in gone: battle.reveal(a, false)
	return gone
func show_all(list: Array) -> void:
	for a in list: battle.reveal(a, true)

# ---------------- scenes ----------------
# Knights keep to the lines between squares, so they never walk through anyone.
func path(m: Dictionary) -> Array:
	var f: int = m.from & 7
	var r: int = m.from >> 3
	var f2: int = m.to & 7
	var r2: int = m.to >> 3
	var df := (f2 - f) / 2.0
	var dr := (r2 - r) / 2.0
	var end := where(m.to)
	if m.piece.type != "knight": return [end]
	if absf(dr) == 1: return [pos(f + df, r), pos(f + df, r + dr) if m.captured != null else pos(f + df, r2), end]
	return [pos(f, r + dr), pos(f + df, r + dr) if m.captured != null else pos(f2, r + dr), end]
func travel(r: Runner, a: Actor, points: Array, hurry := 0.0) -> void:
	if hurry == 0: # long walks go faster
		var d := 0.0
		var p := a.position
		for q in points: d += p.distance_to(q); p = q
		hurry = clampf(d / a.clips.walk.speed / 2.2, 1, 2.6)
	for q in points:
		if a.position.distance_to(q) < 0.02: continue
		await battle.turn(r, a, Battle.heading(q - a.position), 0.3, hurry)
		await battle.walk_to(r, a, q, hurry)
func settle(r: Runner, a: Actor) -> void:
	await battle.turn(r, a, facing(a.side), 0.3, 1.6)
	a.play("idle", 0.15)
func animate(r: Runner, m: Dictionary) -> void:
	var a: Actor = cast[m.piece.id]
	var end := where(m.to)
	var route := path(m)
	if m.captured != null: await capture(r, m, a, route, end)
	elif m.has("castle_from"):
		var rook: Actor = cast[now().board[m.castle_to].id]
		var lane := 0.54 if m.from < 8 else 6.46 # the rook goes round behind the pawns
		await battle.together(r, [
			func(q): await travel(q, a, route); await settle(q, a),
			func(q): await travel(q, rook, [pos(m.castle_from & 7, lane), pos(m.castle_to & 7, lane), where(m.castle_to)]); await settle(q, rook)])
	else: await travel(r, a, route)
	if m.has("promo"):
		battle.fx.poof(battle.middle(a)); battle.fx.sfx("poof"); battle.reveal(a, false)
		var q := actor(now().board[m.to])
		q.position = end; q.rotation.y = facing(q.side); q.last_p = null
		await battle.wait(r, 0.25)
		battle.fx.sfx("win"); q.play(deal(q.kind + " wins", Moves.wins(q.kind)), 0.1)
		await battle.until(r, func(): return q.clip_name == "idle")
	elif not m.has("castle_from"): await settle(r, a)
	await outcome(r)
func deal(what: String, all: Array) -> String: # like a pack of cards: every one comes up before any comes again
	var pack: Array = packs.get(what, [])
	if pack.is_empty():
		pack = all.duplicate(); pack.shuffle()
		if pack.size() > 1 and pack[-1] == dealt.get(what): pack.reverse() # not twice running
	packs[what] = pack; dealt[what] = pack.pop_back()
	return dealt[what]
func capture(r: Runner, m: Dictionary, a: Actor, route: Array, end: Vector3) -> void:
	var b: Actor = cast[m.captured.id]
	var spot := where(m.cap_sq)
	if m.has("en_passant"): route[0] = spot
	var last: Vector3 = route[-2] if route.size() > 1 else a.position
	var dir := (spot - last).normalized()
	var way := route.slice(0, -1)
	if not fights:
		await travel(r, a, way + [spot - dir * 0.9])
		battle.fx.poof(battle.middle(b)); battle.fx.sfx("poof"); battle.reveal(b, false)
		await travel(r, a, [end], 1.4)
		return
	battle.choice = deal(a.kind, Moves.fighting(a)); battle.win = deal(a.kind + " wins", Moves.wins(a.kind))
	battle.stage(a, b, spot, dir)
	var gap := maxf(TILE, battle.reach_of())
	a.mood = "angry"
	if last.distance_to(spot) > gap + 0.02: way.append(spot - dir * gap)
	await travel(r, a, way)
	await battle.turn(r, a, Battle.heading(dir), 0.3, 1.4)
	a.play("idle", 0.12)
	# cut to the fight camera: clear the lane and everyone in front of it; the rest stay to watch
	var gone := hide_if([a, b], func(p): return (p.x - spot.x) * -dir.z + (p.z - spot.z) * dir.x > -1.2 * TILE)
	await battle.duel(r, end)
	show_all(gone); place_camera()
func outcome(r: Runner) -> void: # check, mate, and the change of sides
	var side: String = now().turn
	var s := Rules.king_at(now(), side)
	var king: Actor = cast[now().board[s].id]
	if over.has("winner"):
		var p := where(s)
		var out := Vector3(sin(facing(side) + 0.35), 0, cos(facing(side) + 0.35))
		var gone := hide_if([king], func(q): return q.distance_to(p + out * clampf((q - p).dot(out), 0, 3.9)) < 1.25)
		battle.stage(king, null, p, Vector3(0, 0, cos(facing(side))))
		battle.aim(p + out * 3.9 + Vector3(0, 1.5, 0), p + Vector3(0, 0.75, 0), p + out * 3.2 + Vector3(0, 1.25, 0), p + Vector3(0, 0.85, 0), 3.4)
		await battle.wait(r, 0.35)
		battle.fx.sfx("lose"); king.mood = "scared"; king.play("surrender", 0.1)
		await battle.until(r, func(): return king.clip_name == "surrendered")
		await battle.wait(r, 1.6)
		battle.shot = null; show_all(gone); place_camera(); battle.drop_loose(); battle.fx.sfx("win")
		for w in cast.values():
			if w.side == over.winner: w.play(Moves.wins(w.kind).pick_random(), 0.1); w.t = randf() * 0.25
		await battle.wait(r, 2.6)
	elif not over.is_empty():
		await battle.wait(r, 0.2)
		battle.fx.sfx("lose")
	elif Rules.in_check(now()):
		battle.fx.sfx("check"); king.mood = "scared"; king.play("alert", 0.05)
		await battle.wait(r, 0.75)
	if over.is_empty(): await swing(r)

# ---------------- camera ----------------
func home_turn(side: String) -> float: return PI if side == "blue" else 0.0
func seat() -> String:
	if foe != "" or link.on: return you
	return now().turn if flip and over.is_empty() else seat_now
func sit() -> void: # straight to the right side of the board
	seat_now = seat(); orbit = Vector3(HOME_RADIUS, HOME_PHI, home_turn(seat_now)); place_camera()
func place_camera() -> void:
	battle.shot = null
	battle.view(FOCUS + Vector3(sin(orbit.y) * sin(orbit.z), cos(orbit.y), sin(orbit.y) * cos(orbit.z)) * orbit.x, FOCUS)
func swing(r: Runner) -> void:
	var side := seat()
	if side == seat_now: return
	seat_now = side
	await glide(r, Vector3(orbit.x, orbit.y, home_turn(side)))
func glide(r: Runner, to: Vector3) -> void:
	var from := orbit
	to.z = from.z + wrapf(to.z - from.z, -PI, PI)
	var t := 0.0
	while true:
		t = minf(1, t + r.dt / 1.1)
		orbit = from.lerp(to, t * t * (3 - 2 * t)); place_camera()
		if t >= 1: break
		r.dt = await r.tick
	r.dt = 0

# ---------------- the computer ----------------
func yours() -> bool: return (foe == "" and not link.on) or now().turn == you
func consider() -> void: # its turn: start thinking right away, while your move still plays out
	if not playing or foe == "" or yours() or not over.is_empty() or brain != null: return
	brain = Brain.new(); thread = Thread.new(); pause = 0.4
	thread.start(brain.think.bind(states.duplicate(), foe))
func forget() -> void: # the position changed under it
	if brain == null: return
	brain.halted = true; thread.wait_to_finish(); brain = null; thread = null
func reply(dt: float) -> void: # plays its move once it has one and the board is quiet
	if brain == null or busy or ui.asking(): return
	pause -= dt
	if pause > 0 or thread.is_alive(): return
	thread.wait_to_finish()
	var a := brain.answer
	brain = null; thread = null
	var m := find_move(a.from, a.to, a.promo) if not a.is_empty() else {}
	if m.is_empty(): strays += 1; push_error("computer gave no legal move"); m = options.pick_random()
	commit(m)
func _exit_tree() -> void: forget(); link.finish()
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: # the window's own X; a second time always closes
		if leaving == "quit" and ui.page == "leave": get_tree().quit()
		else: leave("quit")

# ---------------- playing a move ----------------
func commit(m: Dictionary) -> void:
	last_spot[m.piece.color] = m.to; cursor = -1; note = ""
	chosen = -1; record(m); busy = true; moving = true; link.moved(m) if link.on else consider(); paint(); report()
	battle.run(func(r): await animate(r, m); finish())
func finish() -> void:
	busy = false; sync()
	if seat() != seat_now: sit()
	else: place_camera()
	show_cursor(); paint(); report()
func skip() -> void: # for the tests: players always see a scene to its end
	if busy: finish()
func reaches(m: Dictionary, s: int) -> bool: # castling may be pointed out by the king's square or by the rook
	return m.from == chosen and (m.to == s or m.get("castle_from", -1) == s)
func why_no_castle(s: int) -> String: # the king is picked up and s was clicked: if that is a rook at home, say what is in the way
	var st := now()
	var home := 0 if st.turn == "blue" else 56
	if not s in [home, home + 7] or st.board[s] == null or st.board[s].type != "rook" or st.board[s].color != st.turn: return ""
	var right := "K" if s > home else "Q"
	if not st.castle.contains(right if home == 0 else right.to_lower()): return "Can't castle: king or rook has moved"
	for q in ([home + 5, home + 6] if s > home else [home + 1, home + 2, home + 3]):
		if st.board[q] != null: return "Can't castle: pieces in between"
	return "Can't castle out of check" if Rules.in_check(st) else "Can't castle through or into check"
func choose(s: int) -> void:
	if busy or s < 0 or not yours(): return
	var list := options.filter(func(m): return reaches(m, s))
	note = why_no_castle(s) if chosen >= 0 and list.is_empty() and now().board[chosen].type == "king" else ""
	if chosen >= 0 and not list.is_empty():
		if list[0].has("promo"): ui.open("promote", "Promote the pawn to", "", Rules.PROMOTIONS.map(func(k): return [k.capitalize(), "promo %d %s" % [s, k]]), false)
		else: commit(list[0])
		return
	var p = now().board[s]
	if s != chosen and p != null and p.color == now().turn and over.is_empty():
		chosen = s; battle.fx.sfx("step")
		if note == "" and options.any(func(m): return m.from == s and m.has("castle_from")): note = "Blue marks: castle"
	else: chosen = -1
	paint(); report()
func undo() -> void:
	note = ""
	if not can_undo(): return
	if link.on: link.ask("undo"); return
	forget(); busy = false; chosen = -1; ui.close()
	while true: # against the computer, back to your own last choice
		states.pop_back(); moves.pop_back(); keys.pop_back(); texts.pop_back()
		if yours(): break
	refresh(); sync(); sit(); show_cursor(); paint(); report()
func can_undo() -> bool: return moves.any(func(m): return (foe == "" and not link.on) or m.piece.color == you)
func new_game(st := Rules.start()) -> void:
	note = ""
	playing = true; title.visible = false; ui.close(); last_spot = {}
	forget(); busy = false; chosen = -1; begin(st); slot = 0; saved = ""; seat_now = "blue"; sync(); sit(); consider(); show_cursor(); paint(); report()

# ---------------- title screen and menus ----------------
func to_title() -> void:
	forget(); link.quiet(); playing = false; busy = false; chosen = -1; cursor = -1; hover = -1; ui.close()
	begin(); slot = 0; saved = ""; leaving = ""
	sync(); orbit = Vector3(13.5, 1.1, orbit.z); place_camera()
	title.open(has_saves()); paint(); report()
func on_title(what: String) -> void:
	match what:
		"continue": load_menu()
		"new": title.gather(true)
		"net": link.menu()
		"start":
			if title.joined() == 1: ui.open("cpu", "CPU difficulty", "", Title.LEVELS.map(func(l): return [l, "cpu " + l]) + [["Back", "back"]], true, false, Title.LEVELS.find(title.level))
			else: enter(title.fresh)
		"settings": settings_menu()
		"quit": get_tree().quit()
func enter(fresh: bool) -> void:
	if title.joined() == 0: return
	var from := orbit
	var two: bool = title.joined() == 2
	foe = "" if two else title.level; you = "blue" if two or title.slots[0] != Title.NOBODY else "red"
	if fresh: new_game()
	else:
		playing = true; title.visible = false; ui.close(); seat_now = now().turn; seat_now = seat(); consider()
	var home := Vector3(HOME_RADIUS, HOME_PHI, home_turn(seat_now))
	orbit = from; busy = true; moving = false; cursor = -1; paint(); report() # come down from the title view to the player's chair
	battle.run(func(r): await glide(r, home); finish())
func pause_menu(word := "") -> void:
	if not playing or ui.asking(): return
	var gone := ""
	for c in ["red", "blue"]:
		var list := ""
		for k in LOST:
			var many := 0
			for m in moves:
				if m.captured != null and m.captured.color == c and m.captured.type == k: many += 1
			if many > 0: list += ("" if list == "" else ", ") + (k if many == 1 else "%d %ss" % [many, k])
		if list != "": gone += "\n%s lost: %s" % [c.capitalize(), list]
	var said := ""
	for i in range(maxi(0, texts.size() - texts.size() % 2 - 6), texts.size()): said += (("" if said == "" else "\n") + "%d. " % (i / 2 + 1) if i % 2 == 0 else " ") + texts[i]
	ui.open("pause", "Paused", (word + "\n" + said + gone).strip_edges(), [["Resume", "resume"], ["Save game", "save", moves.is_empty() or not over.is_empty()], ["Take back move", "undo", not can_undo()]] + ([["Say something", "net talk"]] if link.on else []) + [["Settings", "settings"], ["New game", "new"], ["Return to title", "title"]])
func settings_menu(start := 0) -> void:
	var items := []
	for o in SETTINGS:
		if o[0] == "level" and (not playing or foe == ""): continue
		var word := ""
		for v in o[2]:
			if v[1] == option_value(o[0]): word = v[0]
		items.append(["%s: %s" % [o[1], word], "set " + o[0]])
	ui.open("settings", "Settings", "", items + [["Back", "back"]], true, false, start)
func turn_setting(line: String, by: int) -> void:
	if line.begins_with("net set "): link.turn(line.substr(8), by); return
	if not line.begins_with("set "): return
	var what := line.substr(4)
	for o in SETTINGS:
		if o[0] != what: continue
		var values: Array = o[2].map(func(v): return v[1])
		set_option(what, values[posmod(values.find(option_value(what)) + by, values.size())])
	settings_menu(ui.at)
func back() -> void: # one menu up
	var was := ui.page
	if link.back(was): return
	ui.close()
	if was == "replace" or (was == "save" and leaving != ""):
		if was == "replace": save_menu()
		else: leave(leaving)
	elif was == "delete": load_menu()
	else:
		leaving = ""
		if playing and was != "pause" and was != "promote": pause_menu(); lost_check()
		else: report()
func on_answer(a: String) -> void:
	if a.begins_with("net "): link.answer(a.substr(4)); return
	if a.begins_with("set "): turn_setting(a, 1); return
	if a.begins_with("promo"):
		ui.close()
		var w := a.split(" ")
		var m := find_move(chosen, int(w[1]), w[2])
		if not m.is_empty() and not busy: commit(m)
		return
	match a:
		"resume", "back": back()
		"undo": undo()
		"settings": settings_menu()
		"title": leave("title")
		"again", "new": leave("again")
		"save": save_menu()
		"drop": go()
	var w := a.split(" ")
	if w.size() < 2: return
	var n := int(w[1])
	match w[0]:
		"cpu": title.level = w[1]; keep("level", w[1]); ui.close(); enter(title.fresh)
		"save": save_to(n)
		"replace": save_to(n, true)
		"load": load_from(n)
		"ask": ui.open("delete", "Delete this save?", describe(read_slot(n)) + "\n" + players(read_slot(n)), [["Keep it", "back"], ["Delete", "delete %d" % n]], false)
		"delete":
			DirAccess.remove_absolute(slot_file(n)); battle.fx.sfx("poof")
			load_menu()

# ---------------- markers on the squares and words around them ----------------
func mark(s: int, look: String) -> void:
	var m: MeshInstance3D = null
	for x in marks:
		if not x.visible: m = x; break
	if m == null:
		m = MeshInstance3D.new(); m.mesh = Effects.quad(true); m.scale = Vector3.ONE * TILE; battle.add_child(m); marks.append(m)
	m.visible = true; m.material_override = looks[look]; m.position = where(s) + Vector3(0, 0.008, 0)
func paint() -> void:
	for m in marks: m.visible = false
	if states.is_empty() or not playing: return
	if not moves.is_empty():
		for s in [moves.back().from, moves.back().to]:
			if s != chosen: mark(s, "last")
	if busy: return
	if Rules.in_check(now()): mark(Rules.king_at(now(), now().turn), "check")
	if chosen >= 0:
		mark(chosen, "chosen")
		var seen := {}
		for m in options:
			if m.from == chosen and not seen.has(m.to):
				seen[m.to] = true; mark(m.to, "castle" if m.has("castle_from") else ("take" if m.captured != null else "move"))
				if m.has("castle_from"): mark(m.castle_from, "castle_rook")
	var h := cursor if cursor >= 0 else hover
	if h >= 0 and h != chosen: mark(h, "hover")
func who(side: String) -> String: return "Player 1" if side == "blue" else "Player 2"
func winner() -> String:
	if link.on: return "You win" if over.winner == you else "Other player wins"
	return who(over.winner) + " wins" if foe == "" else ("You win" if over.winner == you else "Computer wins")
func report() -> void:
	if states.is_empty(): return
	ui.marker.visible = playing and not (busy and not over.is_empty()) # the last scene must not be given away
	if not playing: return
	var st: Dictionary = states[-2] if busy and moving else now() # until the scene is over it is still the move of the one who made it
	var side: String = st.turn
	if over.is_empty(): ui.say.text = ("Other player's move" if link.on and side != you else who(side) + "'s move" if foe == "" and not link.on else ("Your move" if side == you else ("Computer's move" if busy and moving else "Computer thinking"))) + (": check!" if Rules.in_check(st) else "")
	else: ui.say.text = "Checkmate! " + winner() if over.has("winner") else "Draw"
	ui.hint.text = note; ui.hint.visible = note != ""; ui.say.visible = note == ""
	ui.set_chip(over.get("winner", "") if not over.is_empty() else side)
	ui.marker.reset_size()
	if ui.page == "over" and (over.is_empty() or busy): ui.close()
	if ui.page == "" and not over.is_empty() and not busy: ui.open("over", winner() + "!" if over.has("winner") else "Draw", over.over, [["Rematch" if link.on else "New game", "again"], ["Return to title", "title"]], false, true)

# ---------------- who may do what ----------------
# Everything a player presses arrives here: up, down, left, right, ok, back, start.
func may(dev: int) -> bool: # only the player whose turn it is moves pieces
	return playing and yours() and (link.on or title.slots[0 if now().turn == "blue" else 1] == dev)
func act(dev: int, what: String) -> void:
	by_pad = dev != Title.KEYS
	var known: bool = not playing or dev == Title.KEYS or dev in title.slots or link.on
	if what == "talk":
		if link.on and (ui.page == "" or ui.page == "over"): link.talk_menu()
		return
	if ui.page == "entry" and link.entry_act(what): return
	if what == "erase": return
	if ui.page == "lost" and not known: # a fresh controller takes the empty chair
		if what == "ok":
			for i in 2:
				if title.slots[i] >= 0 and not title.slots[i] in title.pads: title.slots[i] = dev; ui.close(); lost_check(); show_cursor(); paint(); report(); return
		return
	if ui.page != "":
		if not known or (ui.page == "promote" and not may(dev)): return
		if ui.page == "over" and (what == "start" or (what == "back" and dev == Title.KEYS)): pause_menu()
		elif what == "start" and ui.page == "pause": back()
		elif what == "back":
			if ui.page != "over" and ui.page != "lost": back()
		elif ui.steer(what): battle.fx.sfx("step")
	elif not playing: title.act(dev, what)
	elif not known: return
	elif what == "start": pause_menu()
	elif busy or not may(dev): return
	elif what == "ok": choose(cursor)
	elif what == "back": chosen = -1; note = ""; paint(); report()
	else: move_cursor(what)
func move_cursor(what: String) -> void: # as seen on screen, however the view is turned
	if cursor < 0: cursor = Rules.king_at(now(), now().turn)
	else:
		var z := roundf(orbit.z / (PI / 2)) * PI / 2
		var up := Vector2i(roundi(sin(z)), roundi(-cos(z)))
		var right := Vector2i(roundi(-cos(z)), roundi(-sin(z)))
		var d: Vector2i = {"up": up, "down": -up, "right": right, "left": -right}[what]
		cursor = clampi((cursor & 7) + d.x, 0, 7) + 8 * clampi((cursor >> 3) + d.y, 0, 7)
	paint()
func show_cursor() -> void: # a controller player always sees the marker on their turn
	cursor = -1
	if not playing or busy or not over.is_empty() or not yours(): return
	if by_pad if link.on else title.slots[0 if now().turn == "blue" else 1] >= 0: cursor = last_spot.get(now().turn, Rules.king_at(now(), now().turn))

# ---------------- controllers ----------------
func plugged(dev: int, on: bool) -> void:
	if on: title.plug(dev)
	else:
		title.unplug(dev); sticks.erase(dev)
		if not playing: title.leave(dev); title.aims.erase(dev); title.draw_all()
	lost_check()
func lost_check() -> void: # a player's controller is gone: hold the game until it is back
	if not playing or link.on: return
	for i in 2:
		if title.slots[i] >= 0 and not title.slots[i] in title.pads:
			ui.open("lost", "Player %d's controller is off" % (i + 1), "Turn it back on, or press A on another controller.", [["Return to title", "title"]], true, false, -1)
			return
	if ui.page == "lost": ui.close(); report()
func _input(e: InputEvent) -> void:
	if not (e is InputEventJoypadButton or e is InputEventJoypadMotion): return
	var dev := e.device
	if not dev in title.pads:
		if not (e is InputEventJoypadButton and e.pressed): return
		title.plug(dev)
	if not sticks.has(dev): sticks[dev] = {"arrows": Vector2.ZERO, "left": Vector2.ZERO, "right": Vector2.ZERO, "zoom": 0.0, "going": "", "wait": 0.0}
	var s: Dictionary = sticks[dev]
	if e is InputEventJoypadButton:
		if ARROWS.has(e.button_index): s.arrows += ARROWS[e.button_index] * (1 if e.pressed else -1); s.arrows = s.arrows.clampf(-1, 1)
		elif e.pressed and BUTTONS.has(e.button_index): act(dev, BUTTONS[e.button_index])
	else:
		match e.axis:
			JOY_AXIS_LEFT_X: s.left.x = e.axis_value
			JOY_AXIS_LEFT_Y: s.left.y = e.axis_value
			JOY_AXIS_RIGHT_X: s.right.x = e.axis_value
			JOY_AXIS_RIGHT_Y: s.right.y = e.axis_value
			JOY_AXIS_TRIGGER_LEFT: s.zoom = e.axis_value
			JOY_AXIS_TRIGGER_RIGHT: s.zoom = -e.axis_value
	var v: Vector2 = s.arrows if s.arrows != Vector2.ZERO else s.left
	var go := ""
	if v.length() > (0.4 if s.going != "" else 0.6): go = ("right" if v.x > 0 else "left") if absf(v.x) > absf(v.y) else ("down" if v.y > 0 else "up")
	if go != s.going:
		s.going = go; s.wait = 0.36
		if go != "": act(dev, go)
func hold(dt: float) -> void: # held directions repeat; right stick looks around, triggers zoom
	for dev in sticks:
		var s: Dictionary = sticks[dev]
		if s.going != "" and (playing or ui.page != ""):
			s.wait -= dt
			if s.wait <= 0: s.wait = 0.12; act(dev, s.going)
		if playing and (link.on or dev in title.slots) and not battle.shot and not ui.asking():
			var look: Vector2 = s.right if s.right.length() > 0.2 else Vector2.ZERO
			if look != Vector2.ZERO or absf(s.zoom) > 0.1:
				orbit = Vector3(clampf(orbit.x * (1 + s.zoom * dt), 7, 22), clampf(orbit.y - look.y * dt * 1.2, 0.05, 1.35), orbit.z - look.x * dt * 2); place_camera()

# ---------------- mouse and keyboard ----------------
func under(at: Vector2) -> int: # the square meant by a click: a tall piece may stand in front of the square behind it
	var p := at / ui.board.size * Vector2(port.size)
	var o := battle.camera.project_ray_origin(p)
	var d := battle.camera.project_ray_normal(p)
	var found := []
	var board: Array = now().board
	for s in 64:
		if board[s] == null: continue
		var a: Actor = cast[board[s].id]
		var h := hit_piece(o, d, a)
		if h > 0: found.append([h, s])
	found.sort_custom(func(x, y): return x[0] < y[0])
	var list := found.map(func(x): return x[1])
	if d.y < 0:
		var g := o - d * (o.y / d.y)
		var f := 7 - floori(g.x / TILE + 4)
		var r := floori(g.z / TILE + 4)
		if f >= 0 and f < 8 and r >= 0 and r < 8: list.append(r * 8 + f)
	for s in list:
		if chosen >= 0 and options.any(func(m): return reaches(m, s)): return s
	for s in list:
		if board[s] != null and board[s].color == now().turn: return s
	return -1 if list.is_empty() else list[0]
static func hit_piece(o: Vector3, d: Vector3, a: Actor) -> float: # ray against an upright cylinder round the piece
	var r: float = a.info.radius
	var q := Vector2(o.x - a.position.x, o.z - a.position.z)
	var e := Vector2(d.x, d.z)
	var b := q.dot(e)
	var c := b * b - e.length_squared() * (q.length_squared() - r * r)
	if c < 0: return -1
	var t0 := (-b - sqrt(c)) / e.length_squared()
	var t1 := (-b + sqrt(c)) / e.length_squared()
	if o.y + d.y * t0 < 0 or o.y + d.y * t1 > a.info.height: return -1 # passes in front of the feet or over the head
	return t0
func board_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if not battle.shot and e.pressed: orbit.x = clampf(orbit.x * (0.94 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.06), 7, 22); place_camera()
		elif e.pressed: press = e.position; dragging = false
		else:
			if press != null and not dragging and e.button_index == MOUSE_BUTTON_LEFT and not busy and may(Title.KEYS):
				cursor = -1; hover = -1
				var s := under(e.position)
				if s >= 0: choose(s)
				else: chosen = -1; note = ""; paint(); report()
			press = null
	elif e is InputEventMouseMotion:
		if press != null:
			if not dragging and e.position.distance_to(press) > ui.board.size.y / 110: dragging = true
			if dragging and not battle.shot:
				orbit.z -= e.relative.x * TAU / ui.board.size.y * 0.6; orbit.y = clampf(orbit.y - e.relative.y * TAU / ui.board.size.y * 0.6, 0.05, 1.35); place_camera()
		elif not busy and may(Title.KEYS):
			var s := under(e.position)
			if s == pointed and cursor >= 0: return # a nudge of the mouse leaves the keyboard marker alone
			pointed = s
			if s >= 0 and not options.any(func(m): return m.from == s or reaches(m, s)): s = -1
			ui.board.mouse_default_cursor_shape = CURSOR_POINTING_HAND if s >= 0 else CURSOR_ARROW
			if s != hover or cursor >= 0: hover = s; cursor = -1; paint()
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed: return
	if ui.page == "entry" and link.entry_key(e): return
	var what: String = {KEY_UP: "up", KEY_DOWN: "down", KEY_LEFT: "left", KEY_RIGHT: "right"}.get(e.keycode, "")
	if what == "" and e.echo: return
	match e.keycode:
		KEY_F11:
			set_option("full", not option_value("full"))
			if ui.page == "settings": settings_menu(ui.at)
			return
		KEY_T: what = "talk"
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: what = "ok"
		KEY_ESCAPE: what = "start" if playing and ui.page == "" else "back"
	if what != "": act(Title.KEYS, what)

# ---------------- frame ----------------
func _process(dt: float) -> void:
	hold(dt)
	bank += minf(dt, 0.1)
	if bank < STEP: return
	while bank >= STEP:
		bank -= STEP; advance(STEP)
	fit(); port.render_target_update_mode = SubViewport.UPDATE_ONCE
func advance(dt: float) -> void:
	link.step(dt)
	if playing and ui.asking() and ui.page != "promote": return # paused
	if not playing: orbit.z += dt * 0.09; place_camera()
	reply(dt)
	battle.step(dt, cast.values())
	var c := battle.camera.position
	for t in trees: t.visible = Vector2(t.position.x - c.x, t.position.z - c.z).length() > 3.2
func fit() -> void: # menus are laid out for 240 lines and at least 320 across; more lines only make the same picture finer
	if size.x < 1 or size.y < 1: return
	var wide: float = {"4:3": 4 / 3.0, "16:9": 16 / 9.0}.get(shape, size.x / size.y)
	var space := Vector2(minf(size.x, size.y * wide), minf(size.y, size.x / wide)).round()
	var tall := 240 * maxf(1, 4 / 3.0 / wide)
	var room := Vector2i(roundi(tall * wide), roundi(tall))
	var fine := space.y / room.y
	if lines > 0: fine = minf(fine, lines / 240.0)
	var dots := Vector2i((Vector2(room) * fine).round()).clampi(2, 4096)
	if lines == 0: dots = Vector2i(space).clampi(2, 4096)
	if screen.size != dots or screen.size_2d_override != room: screen.size = dots; screen.size_2d_override = room; port.size = dots
	if frame.size != Vector2(dots): frame.size = dots
	frame.scale = space / Vector2(dots); frame.position = ((size - space) / 2).floor()
	frame.material.set_shader_parameter("rows", float(room.y))
	battle.camera.fov = rad_to_deg(2 * atan(tan(0.3665) * maxf(1, 1.5 / wide)))
