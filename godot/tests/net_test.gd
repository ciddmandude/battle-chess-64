# Two copies of the game play each other through real sockets that never leave this PC. The router is a pretend one: no test may open the real one.
# godot --headless --path . --script res://tests/net_test.gd
extends SceneTree
var h: Game # host
var j: Game # joins
var bad := 0
class Gateway extends RefCounted:
	func is_valid_gateway() -> bool: return true
class Fake extends RefCounted: # a router
	var log_: Array
	var outside := "81.2.69.160"
	var there := true
	func discover(_a, _b, _c) -> int: OS.delay_msec(60); return 0 if there else UPNP.UPNP_RESULT_NO_DEVICES
	func get_gateway(): return Gateway.new() if there else null
	func add_port_mapping(p, _i, _n, _u, time) -> int: log_.append("open %d %d" % [p, time]); return 0 if time == 0 else UPNP.UPNP_RESULT_ONLY_PERMANENT_LEASE_SUPPORTED
	func delete_port_mapping(p, _u) -> int: log_.append("close %d" % p); return 0
	func query_external_address() -> String: return outside
func _initialize() -> void: run()
func check(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("ok   " if ok else "FAIL ", what, "" if ok else "   host %s '%s' %d, guest %s '%s' %d" % [h.ui.page, h.ui.say.text, h.moves.size(), j.ui.page, j.ui.say.text, j.moves.size()])
func make() -> Game:
	var g: Game = load("res://main.tscn").instantiate()
	g.persist = false; g.folder = "user://saves_net_%d" % OS.get_process_id(); root.add_child(g); g.set_process(false)
	g.battle.fx.sound_on = false; g.fights = false; g.link.net.here = "127.0.0.1"; g.link.use_router = false
	return g
func go(until: Callable, most := 900) -> bool: # both run until it is so
	for i in most:
		if until.call(): return true
		h.advance(1 / 30.0); j.advance(1 / 30.0); OS.delay_msec(1)
	return until.call()
func slow(until: Callable, seconds: float) -> bool: # in real time, for what the sockets themselves time
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if until.call(): return true
		h.advance(1 / 30.0); j.advance(1 / 30.0); OS.delay_msec(33)
	return until.call()
func some(n: int) -> void: go(func(): return false, n)
func same() -> bool: return h.move_list() == j.move_list() and Rules.key(h.now()) == Rules.key(j.now()) and h.you != j.you and h.link.era == j.link.era
func still() -> bool: return not h.busy and not j.busy and h.link.queue.is_empty() and j.link.queue.is_empty()
func mover() -> Game: return h if h.now().turn == h.you else j
func play(from: String, to: String) -> bool:
	var n := h.moves.size()
	var g := mover()
	g.choose(Rules.square(from)); g.choose(Rules.square(to))
	return go(func(): return h.moves.size() == n + 1 and j.moves.size() == n + 1 and still())
func keys(g: Game, text: String) -> void:
	for ch in text:
		var e := InputEventKey.new(); e.pressed = true
		if ch == "\n": e.keycode = KEY_ENTER
		elif ch == "\b": e.keycode = KEY_BACKSPACE
		else: e.unicode = ch.unicode_at(0); e.keycode = ch.unicode_at(0) as Key
		g._unhandled_key_input(e)
func pick(g: Game, value: String) -> void: g.on_answer(value)
func has(g: Game, value: String) -> bool: return g.ui.page != "" and g.ui.lines.any(func(b): return b.get_meta("value") == value and not b.disabled)
func meet() -> bool:
	pick(j, "net join")
	if not go(func(): return j.ui.lines.any(func(b): return str(b.get_meta("value")).begins_with("net game ") and not b.disabled)): return false
	pick(j, j.ui.lines[0].get_meta("value"))
	return go(func(): return j.link.on and h.link.on and h.ui.page == "" and j.ui.page == "")
func run() -> void:
	await process_frame
	h = make(); j = make()
	await process_frame
	h.to_title(); j.to_title()
	# addresses
	check("good and bad addresses", ["1.2.3.4", "255.255.255.255", "10.0.0.1"].all(Net.good_ip) and not ["", "1.2.3", "1.2.3.256", "1..2.3", "a.b.c.d", "1.2.3.4.5", "1.2.3.-4"].any(Net.good_ip))
	check("good and bad ports", ["1", "24640", "65535"].all(Net.good_port) and not ["", "0", "65536", "x", "-5"].any(Net.good_port))
	check("pasted text", Net.split("ip 81.2.69.160:5000 ok") == ["81.2.69.160", "5000"] and Net.split("81.2.69.160") == ["81.2.69.160", ""] and Net.split("IP address: 1.2.3.4\nPort: 77") == ["1.2.3.4", "77"] and Net.split("hello") == ["", ""])
	# meeting at home
	h.on_title("net"); pick(h, "net host"); pick(h, "net open")
	check("hosting", h.ui.page == "wait" and h.link.net.hosting)
	j.on_title("net")
	check("found at home and joined", meet())
	check("sides: host blue, guest red", h.you == "blue" and j.you == "red" and same() and h.seat_now == "blue" and j.seat_now == "red")
	check("whose move", h.ui.say.text == "Your move" and j.ui.say.text == "Other player's move" and h.may(3) and not j.may(-1))
	j.choose(12); j.choose(28); some(5)
	check("out of turn does nothing", h.moves.is_empty() and j.moves.is_empty())
	for from_to in [["d2", "d4"]]: # the words change when the scene is over, not before
		h.choose(Rules.square(from_to[0])); h.choose(Rules.square(from_to[1])); var early := false
		go(func(): return j.busy)
		while h.busy or j.busy:
			if (h.busy and h.ui.say.text != "Your move") or (j.busy and j.ui.say.text != "Other player's move"): early = true
			some(1)
		check("whose move changes after the scene", not early and h.ui.say.text == "Other player's move" and j.ui.say.text == "Your move")
	h.undo(); go(func(): return j.ui.page == "asked"); pick(j, "net yes"); go(func(): return j.moves.is_empty() and still())
	check("moves arrive", play("e2", "e4") and play("e7", "e5") and play("g1", "f3") and same() and h.moves.size() == 3)
	check("no computer started", h.brain == null and j.brain == null)
	# messages
	j.act(-1, "talk"); pick(j, "net say 1"); go(func(): return h.ui.toast.visible)
	check("a message arrives", h.ui.toast.get_child(0).text == "They say: Good move!")
	some(200); check("and goes away", not h.ui.toast.visible and not j.ui.toast.visible)
	# taking back
	h.pause_menu(); pick(h, "undo"); go(func(): return j.ui.page == "asked")
	check("take back is asked", j.ui.page == "asked" and h.ui.page == "asking")
	pick(j, "net no"); go(func(): return h.ui.page == "")
	check("no means no", h.moves.size() == 3 and same() and h.ui.page == "")
	h.undo(); go(func(): return j.ui.page == "asked"); pick(j, "net yes"); go(func(): return j.moves.size() == 2)
	check("host takes back one", h.moves.size() == 2 and same() and h.now().turn == "blue")
	play("g1", "f3"); play("b8", "c6"); play("f1", "b5")
	j.undo(); go(func(): return h.ui.page == "asked"); pick(h, "net yes"); go(func(): return j.moves.size() == 3)
	check("guest takes back its last move and the answer to it", h.moves.size() == 3 and same() and h.now().turn == "red")
	j.undo(); go(func(): return h.ui.page == "asked"); j.back(); go(func(): return h.ui.page == "")
	check("never mind", h.ui.page == "" and h.moves.size() == 3 and same())
	j.undo(); j.back(); j.choose(57); j.choose(42); go(func(): return h.moves.size() == 4 and still())
	check("a move right after never mind", same() and h.moves.size() == 4 and h.ui.page == "")
	# nonsense from outside
	for m in [{"t": "move"}, {"t": "move", "era": h.link.era, "n": 4, "m": [0, 63, ""]}, {"t": "move", "era": h.link.era, "n": 4, "m": [{}, [], 5]}, {"t": "move", "era": {}, "n": "x", "m": 5}, {"t": "ask", "what": [], "n": {}}, {"t": "say", "i": 1e300}, {"t": "say", "i": "x"}, {"t": "answer", "yes": 7}, {"t": "state", "moves": [1, 2], "side": "blue", "era": 1}, {"t": 5}, {"x": 1}, {"t": "cancel"}, {"t": "resync"}]:
		j.link.net.send(m); h.link.net.send(m); some(8)
	for raw in [PackedByteArray([1, 2, 3]), "{".to_utf8_buffer(), "[1]".to_utf8_buffer(), "x".repeat(200000).to_utf8_buffer()]: j.link.net.mate.send(0, raw, 1); some(5)
	some(30); check("nonsense changes nothing", same() and h.moves.size() == 4 and h.link.net.linked() and still())
	# a stranger, a wrong code
	var s := Net.new()
	var word := [""]
	s.refused = func(w): word[0] = w
	s.join("127.0.0.1", h.link.net.port); go(func(): s.poll(0.03); return word[0] != "")
	check("a third player is refused", word[0] == "full" and h.link.net.linked()); s.stop()
	# losing each other: the guest's line is cut without a word, while a move of its own is on the way
	play("f1", "b5")
	j.link.net.mate = null; j.link.net.conn = null
	j.choose(48); j.choose(40); some(20)
	check("the guest notices", j.link.on)
	check("the guest comes back, and the lost move arrives", slow(func(): return h.link.net.linked() and j.link.net.linked() and h.moves.size() == 6 and still() and j.ui.page == "", 14) and same())
	play("b5", "a4")
	h.choose(0) # nothing
	j.link.quiet(); go(func(): return h.ui.page == "dropped"); check("the host hears goodbye and waits", h.ui.page == "dropped" and h.ui.heading.text == "Player left")
	check("the host can save", has(h, "save"))
	pick(h, "save"); pick(h, "save 3"); some(3)
	check("saved, still waiting", h.ui.page == "dropped" and not h.read_slot(3).is_empty() and h.ui.words.text.contains("saved"))
	j.to_title(); check("a guest who left can join again", meet() and same() and h.moves.size() == 7)
	# host goes silent: the guest notices by itself
	h.link.net.conn.destroy(); h.link.net.conn = null; h.link.net.mate = null
	check("the guest notices a silent host", slow(func(): return j.ui.page == "dropped", 13) and has(j, "save") and j.ui.heading.text == "Connection lost")
	h.to_title(); j.to_title()
	# going on with a saved game, as red
	pick(h, "net host"); pick(h, "net set board"); pick(h, "net set side"); pick(h, "net open")
	check("a saved game goes on", meet() and h.moves.size() == 7 and same() and h.you == "red" and j.you == "blue" and not h.unsaved())
	h.to_title(); go(func(): return j.ui.page == "dropped")
	check("the guest hears the host close", j.ui.heading.text == "Game closed" and has(j, "title"))
	j.to_title(); h.link.from_slot = 0; h.link.side = "blue"
	# to the end, and again
	pick(h, "net open"); meet()
	for m in ["f2f3", "e7e5", "g2g4", "d8h4"]: play(m.substr(0, 2), m.substr(2))
	some(400); check("mate", h.ui.page == "over" and j.ui.page == "over" and h.ui.heading.text == "Other player wins!" and j.ui.heading.text == "You win!" and has(h, "again"))
	pick(j, "again"); go(func(): return h.ui.page == "asked"); pick(h, "net yes"); go(func(): return j.moves.is_empty() and still() and j.ui.page == "")
	check("rematch with sides swapped", same() and h.you == "red" and j.you == "blue" and h.moves.is_empty() and h.seat_now == "red")
	for m in ["f2f3", "e7e5", "g2g4", "d8h4"]: play(m.substr(0, 2), m.substr(2))
	some(400); pick(j, "again"); pick(h, "again"); go(func(): return h.moves.is_empty() and j.moves.is_empty() and still() and h.ui.page == "" and j.ui.page == "")
	check("both ask at once", same() and h.you == "blue" and h.ui.page == "" and j.ui.page == "")
	# a whole random game with scenes, take-backs and menus
	h.fights = true; seed(5)
	var fair := true
	var n := 0
	for i in 60:
		if not h.over.is_empty(): break
		var g := mover()
		g.commit(g.options.pick_random()); n += 1
		if i % 9 == 4: j.pause_menu(); some(30); j.back()
		if not go(func(): return still() and h.moves.size() == j.moves.size(), 4000) or not same(): fair = false; break
		if i % 13 == 12: g.undo(); go(func(): return (j if g == h else h).ui.page == "asked"); pick(j if g == h else h, "net yes"); go(func(): return still() and same() and g.ui.page == "", 2000)
	check("%d random moves, one side with fights and one without: same board" % n, fair and same())
	h.to_title(); j.to_title()
	# the router
	var log_ := []
	var fake := Fake.new(); fake.log_ = log_
	var r := Router.new(); r.make = func(): return fake
	r.open(24640)
	for i in 100: await process_frame; OS.delay_msec(2)
	check("router opens and tells the address", r.state == "open" and r.address == "81.2.69.160" and log_ == ["open 24640 86400", "open 24640 0"])
	h.link.router = r; h.link.where = "internet"; h.link.net.host(24650); h.link.wait_page()
	check("the address is shown with the port", h.ui.words.text.contains("81.2.69.160") and h.ui.words.text.contains("24650"))
	h.link.router = null; r.finish(); check("and closes afterwards", log_.back() == "close 24640")
	for x in [["100.70.1.1", true], ["", true], ["", false]]:
		fake = Fake.new(); fake.log_ = []; fake.outside = x[0]; fake.there = x[1]
		r = Router.new(); r.make = func(): return fake
		r.open(24641)
		for i in 100: await process_frame; OS.delay_msec(2)
		check("no way in: %s" % [x], r.state == "shut" and (fake.log_.is_empty() or fake.log_.back() == "close 24641")); r.finish()
	# the host enters a port, the guest the address and that port
	h.link.quiet(); h.ui.close(); h.link.where = "home"; pick(h, "net host"); pick(h, "net port"); keys(h, "31234\n")
	check("host port entered", h.ui.page == "host" and h.link.host_port == 31234)
	pick(h, "net open"); check("hosting on it", h.ui.page == "wait" and h.link.net.port == 31234 and h.ui.words.text.contains("31234"))
	pick(j, "net join"); pick(j, "net ip"); keys(j, "127.0.1\n"); check("half an address is refused", j.ui.page == "entry" and j.link.entry == "ip")
	keys(j, "\b\b.0.1\n"); check("then the port", j.link.to_ip == "127.0.0.1" and j.link.entry == "port")
	keys(j, "31234\n"); check("joined with address and port", go(func(): return j.link.on and h.link.on) and same())
	j.to_title(); h.to_title()
	pick(j, "net join"); pick(j, "net ip"); check("address remembered", j.link.typed == "127.0.0.1")
	for i in 9: j.act(3, "erase")
	for ch in "10.0.9.7": # up from 0
		j.act(3, "up")
		for k in Online.SIGNS.find(ch): j.act(3, "up")
		j.act(3, "right")
	check("an address by controller", j.link.typed == "10.0.9.7"); j.act(3, "ok"); check("and on to the port", j.link.entry == "port" and j.link.typed == "31234")
	j.act(3, "back"); j.act(3, "back"); j.back(); j.back()
	s = Net.new(); s.here = "127.0.0.1"; s.host(31234); pick(h, "net host"); pick(h, "net open"); check("a port in use is refused", h.ui.page == "host" and h.ui.words.text.contains("31234")); s.stop(); h.back(); h.back()
	pick(j, "net join"); j.link.connect_to({"address": "127.0.0.1", "port": 31999}); check("nobody there", slow(func(): return j.ui.page == "join", 11) and j.ui.words.text.contains("Nobody")); j.back(); j.back()
	check("back to the title", j.ui.page == "" and not j.playing)
	for n_ in range(1, 9): DirAccess.remove_absolute(h.slot_file(n_))
	DirAccess.remove_absolute(h.folder)
	h.queue_free(); j.queue_free(); await process_frame
	print("%d problems" % bad); quit(1 if bad else 0)
