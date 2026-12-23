class_name Online extends RefCounted
# A game between two PCs: its menus, and what the two copies tell each other. Net carries the messages; Game plays the chess.
# The host's list of moves is the true one. Both send their own moves; everything else that changes the board (taking back, a new game,
# somebody coming back) is done by the host, who then sends the whole state. "era" counts those, so late moves of an earlier one are dropped.

const SAYINGS := ["Hello!", "Good move!", "Nice fight!", "Oops!", "Hm, let me think", "Your turn!", "Be right back", "Good game!"]
const MOST := 2000 # moves in a list from outside
const BUSY_PAGES := ["save", "replace", "leave", "dropped"] # not to be covered by the news that the other player is gone

var g: Game
var net := Net.new()
var router: Router = null
var routers: Array[Router] = [] # the last ones may still be tidying up
var use_router := true
var on := false # a network game is on the board
var where := "home" # who can join: "home" or "internet"
var side := "blue" # what the host wants to play: or "red", "random"
var from_slot := 0 # the saved game to go on with; 0 for a new one
var list: Array = [] # its moves
var drawn_side := "blue" # the host's side, once random is settled
var era := 0
var queue: Array = [] # moves of the other player, waiting for the board to be quiet
var asked := {} # what the other player wants: {what, n}
var asking := {} # what this player wants
var target := {} # guest: where the host is
var trying := false # guest: connecting for the first time
var again_in := 0.0 # guest: until the next try to get back
var ended := false # guest: the host closed the game
var left := false # host: the other player said goodbye
const SIGNS := "0123456789."
var host_port := Net.PORT # what the host entered
var to_ip := "" # what the guest entered, remembered for next time
var to_port := str(Net.PORT)
var entry := "" # what is being typed: "ip", "port" or "host"
var typed := ""
var spot := 0
var untouched := false # typing replaces what was remembered
var said_for := 0.0 # a message stays this much longer
var heard := 0.0 # until the next message is listened to
var shown := "" # what the waiting page says now

func _init(game: Game) -> void:
	g = game
	net.got = got; net.joined = joined; net.gone = gone; net.refused = refused
func other() -> String: return Rules.other(g.you)

# ---------------- menus ----------------
func menu(word := "") -> void: g.ui.open("net", "Network game", word, [["Host a game", "net host"], ["Join a game", "net join"], ["Back", "back"]])
func host_menu(start := 0, word := "") -> void:
	var d := g.read_slot(from_slot) if from_slot > 0 else {}
	var board := "new game" if d.is_empty() else "save %d" % from_slot
	g.ui.open("host", "Host a game", word, [["Who can join: %s" % ("home network" if where == "home" else "internet"), "net set where"], ["Port: %d" % host_port, "net port"], ["You play: %s" % side, "net set side"], ["Board: %s" % board, "net set board"], ["Open the game", "net open"], ["Back", "back"]], true, false, start,
		["Players on the same network" if where == "home" else "Anyone with your IP and port", "The other player enters it too", "Blue goes first", "" if d.is_empty() else g.describe(d), "", ""])
func turn(what: String, by: int) -> void: # left or right on a line of the host menu
	match what:
		"where": where = "internet" if where == "home" else "home"
		"side":
			var all := ["blue", "red", "random"]
			side = all[posmod(all.find(side) + by, 3)]
		"board":
			var all := [0] + range(1, Game.SLOTS + 1).filter(func(n): return not g.read_slot(n).is_empty())
			from_slot = all[posmod(all.find(from_slot) + by, all.size())]
		_: return
	host_menu(g.ui.at)
func open_game() -> void:
	list = []
	if from_slot > 0:
		var d := g.read_slot(from_slot)
		var fine: bool = not d.is_empty() and g.replay(d.moves) and g.over.is_empty()
		if fine: list = g.move_list()
		g.begin(); g.sync()
		if not fine: host_menu(3, "Save %d is damaged and cannot be opened." % from_slot); return
	drawn_side = side if side != "random" else ["blue", "red"].pick_random()
	if not net.host(host_port): host_menu(1, "Port %d cannot be used. Another program may have it; try a different one." % host_port); return
	era = randi() & 0xffff; left = false; shown = ""
	if where == "internet" and use_router:
		router = Router.new(); routers.append(router); router.open(net.port)
	wait_page()
func home_ip() -> String:
	var all := Net.home_addresses()
	return all[0] if not all.is_empty() else ""
func my_ip() -> String: return router.address if router and router.state == "open" else home_ip()
func address_line() -> String: return "" if my_ip() == "" else "IP address: %s\nPort: %d" % [my_ip(), net.port]
func wait_page() -> void:
	var text := address_line()
	if where == "internet":
		if router and router.state == "asking": text = "Asking your router to open port %d..." % net.port
		elif router and router.state == "open": text += "\nGive these to your friend."
		else: text = "Your router did not open the port by itself. For internet play, forward UDP port %d to %s in the router's settings.\n%s" % [net.port, home_ip(), "At home:\n" + text]
	else: text += "\nIn the list as: " + Net.name_for(net.key)
	if g.ui.page == "wait" and text == shown: return
	shown = text
	var none: bool = my_ip() == "" or (router != null and router.state == "asking")
	g.ui.open("wait", "Waiting for player 2", text, [["Copy the address", "net copy", none], ["Stop hosting", "back"]], true, false, 1 if none else 0)
func join_menu(word := "") -> void:
	var items := []
	for k in net.found: items.append([net.found[k].name + ("" if net.found[k].free else " (full)"), "net game %d" % k, not net.found[k].free])
	if word == "": word = "Looking for games on your home network..." if items.is_empty() else "Games on your home network"
	g.ui.open("join", "Join a game", word, items + [["Enter an IP address", "net ip"], ["Back", "back"]], true, false, 0 if items.is_empty() or not items[0][2] else items.size())
# One line of digits: the host's port, or for the guest the host's address and then its port.
func enter(what: String, word := "") -> void:
	entry = what; typed = {"ip": to_ip, "port": to_port, "host": str(host_port)}[what]; spot = typed.length(); untouched = true
	entry_page(word)
func entry_page(word := "") -> void:
	var s := ""
	for i in typed.length(): s += "[%s]" % typed[i] if i == spot else typed[i]
	if spot == typed.length(): s += "[_]"
	var top: String = {"ip": "The host's IP address", "port": "The host's port", "host": "Port to host on"}[entry]
	g.ui.open("entry", s, (word if word != "" else top) + "\nType it, or use the arrows. X or backspace deletes.", [[{"ip": "Next", "port": "Join", "host": "OK"}[entry], "net enter"], ["Paste", "net paste"], ["Back", "back"]], false, false, -1)
func put_in(ch: String) -> void:
	if not (SIGNS if entry == "ip" else SIGNS.left(10)).contains(ch): return
	if untouched: typed = ""; spot = 0
	untouched = false
	if typed.length() < (15 if entry == "ip" else 5): typed = typed.insert(spot, ch); spot += 1
func entry_act(what: String) -> bool: # a controller, or the arrow keys
	match what:
		"left": spot = maxi(0, spot - 1); untouched = false
		"right": spot = mini(spot + 1, typed.length()); untouched = false
		"up", "down":
			var signs := SIGNS if entry == "ip" else SIGNS.left(10)
			untouched = false
			if spot < typed.length(): typed[spot] = signs[posmod(signs.find(typed[spot]) + (1 if what == "up" else -1), signs.length())]
			else: put_in("0"); spot = maxi(0, spot - 1)
		"erase":
			untouched = false
			var i := mini(spot, typed.length() - 1) if spot < typed.length() else typed.length() - 1
			if i >= 0: typed = typed.erase(i); spot = mini(i, typed.length())
		"ok", "start": entered(); return true
		_: return false
	entry_page(); return true
func entry_key(e: InputEventKey) -> bool: # typing it
	if e.keycode == KEY_V and e.is_command_or_control_pressed(): paste(DisplayServer.clipboard_get()); return true
	if e.keycode == KEY_BACKSPACE:
		untouched = false
		if spot > 0: typed = typed.erase(spot - 1); spot -= 1
		entry_page(); return true
	if e.keycode == KEY_DELETE: untouched = false; typed = typed.erase(spot) if spot < typed.length() else typed; entry_page(); return true
	if e.unicode == 0 or e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]: return false
	put_in("." if char(e.unicode) == "," else char(e.unicode)); entry_page()
	return true
func paste(text: String) -> void: # an address may bring its port along
	var two := Net.split(text)
	if entry == "ip" and two[0] != "":
		typed = two[0]
		if two[1] != "": to_port = two[1]
	elif entry != "ip" and Net.good_port(two[1] if two[1] != "" else text.strip_edges()): typed = two[1] if two[1] != "" else text.strip_edges()
	else: entry_page("That does not fit here."); return
	spot = typed.length(); untouched = false; entry_page()
func entered() -> void:
	match entry:
		"ip":
			if not Net.good_ip(typed): entry_page("Four numbers up to 255 with dots between"); return
			to_ip = typed; enter("port")
		"port":
			if not Net.good_port(typed): entry_page("A number from 1 to 65535"); return
			to_port = typed; g.keep("join_ip", to_ip); g.keep("join_port", to_port)
			connect_to({"address": to_ip, "port": int(to_port)})
		"host":
			if not Net.good_port(typed): entry_page("A number from 1 to 65535"); return
			host_port = int(typed); g.keep("host_port", host_port); host_menu(1)
func connect_to(t: Dictionary) -> void:
	target = t; trying = true; ended = false
	if not net.join(t.address, t.port): gone(); return
	g.ui.open("trying", "Connecting...", "", [["Cancel", "back"]])
func back(page: String) -> bool: # one menu up; true if this page is one of ours
	match page:
		"net": g.ui.close()
		"host": menu()
		"wait": quiet(); host_menu(4)
		"join": net.stop(); menu()
		"entry":
			if entry == "host": host_menu(1)
			elif entry == "port": enter("ip")
			else: join_menu()
		"trying": trying = false; net.stop(); join_menu()
		"asking": net.send({"t": "cancel"}); asking = {}; g.ui.close(); g.report()
		"asked": reply(false)
		"talk": g.ui.close(); g.report()
		"dropped": pass
		_: return false
	return true
func answer(a: String) -> void: # a menu line was picked
	var w := a.split(" ")
	match w[0]:
		"menu": menu()
		"host":
			if from_slot > 0 and g.read_slot(from_slot).is_empty(): from_slot = 0
			host_menu()
		"set": turn(w[1], 1)
		"open": open_game()
		"copy": DisplayServer.clipboard_set("%s:%d" % [my_ip(), net.port]); g.battle.fx.sfx("twinkle")
		"join": net.stop(); join_menu()
		"game":
			if net.found.has(int(w[1])): connect_to(net.found[int(w[1])].duplicate())
		"ip": net.stop(); enter("ip")
		"port": enter("host")
		"enter": entered()
		"paste": paste(DisplayServer.clipboard_get())
		"yes": reply(true)
		"no": reply(false)
		"talk": talk_menu()
		"say": say(int(w[1]))

# ---------------- the game ----------------
func quiet() -> void: # no network any more
	on = false; trying = false; ended = false; left = false; queue = []; asked = {}; asking = {}; said_for = 0
	g.ui.tell(""); net.stop()
	if router: router.close(); router = null
func finish() -> void: # the program ends
	quiet()
	for r in routers: r.finish()
	routers = []
func state() -> Dictionary: return {"t": "state", "era": era, "side": other(), "moves": g.move_list()}
func joined() -> void: # host
	var first := not on
	left = false; asked = {}; asking = {}
	if first: start(list, drawn_side); g.slot = from_slot; g.saved = JSON.stringify(list) if from_slot > 0 else ""
	elif g.ui.page in ["dropped", "asked", "asking"]: g.ui.close(); g.report()
	net.send(state()); g.battle.fx.sfx("twinkle")
	g.ui.tell("Player joined" if first else "The other player is back"); said_for = 3
func start(moves: Array, mine: String) -> void:
	on = true; trying = false; g.foe = ""; g.you = mine; g.last_spot = {}; g.leaving = ""; g.slot = 0; g.saved = ""
	g.playing = true; g.title.visible = false
	put(moves)
func put(moves: Array) -> void: # the board as it is now, without playing how it came about
	queue = []; g.replay(moves); g.busy = false; g.chosen = -1; g.note = ""; g.ui.close()
	g.sync(); g.sit(); g.show_cursor(); g.paint(); g.report()
static func clean(v) -> Array: # a list of moves from outside: [] or null entries never get through
	var out := []
	if not v is Array or v.size() > MOST: return [null]
	for e in v:
		if not (e is Array and e.size() == 3 and e[2] is String): return [null]
		out.append([Net.number(e[0]), Net.number(e[1]), e[2]])
	return out
func take_state(m: Dictionary) -> void: # guest
	var moves := clean(m.get("moves"))
	if moves == [null] or not m.get("side") in Title.SIDES: return
	var n := Net.number(m.get("era"))
	var mine := g.move_list()
	var same: bool = on and n == era and m.side == g.you
	var was_era := era
	era = n; asked = {}; asking = {}; queue = []
	if not on or m.side != g.you: start(moves, m.side)
	elif same and moves == mine: pass
	elif same and mine.size() == moves.size() + 1 and mine.slice(0, -1) == moves and g.moves.back().piece.color == g.you: net.send({"t": "move", "era": era, "n": moves.size(), "m": mine.back()}) # it got lost on the way
	elif same and moves.size() == mine.size() + 1 and moves.slice(0, -1) == mine: queue = [moves.back()]
	else:
		if moves.is_empty() and was_era != era: g.slot = 0; g.saved = ""
		put(moves)
	if g.move_list() != moves and queue.is_empty() and not same: ended = true # a list that is no game of chess
	if g.ui.page in ["dropped", "asked", "asking", "trying"]: g.ui.close(); g.report()
func moved(m: Dictionary) -> void: # a move was played here
	if m.piece.color == g.you: net.send({"t": "move", "era": era, "n": g.moves.size() - 1, "m": [m.from, m.to, m.get("promo", "")]})
func mend() -> void: # the two boards differ
	if net.hosting: net.send(state())
	else: net.send({"t": "resync"})
func got(m: Dictionary) -> void:
	if m.t == "state":
		if not net.hosting: take_state(m)
		return
	if not on: return
	match m.t:
		"move":
			if Net.number(m.get("era")) != era: return
			var e := clean([m.get("m")])
			if e == [null] or Net.number(m.get("n")) != g.moves.size() + queue.size() or not queue.is_empty() or g.now().turn == g.you: mend()
			else: queue = e
		"resync": if net.hosting: net.send(state())
		"ask":
			if not m.get("what") in ["undo", "again"]: return
			var a := {"what": m.what, "n": Net.number(m.get("n"))}
			if asking.is_empty(): asked = a
			elif asking.what == "again" and a.what == "again": # both asked at the same moment, so both agree
				asking = {}; g.ui.close()
				if net.hosting: carry_out(a, other())
			elif net.hosting: net.send({"t": "answer", "yes": false}) # one question at a time; the host's goes first
			else: asked = a
		"cancel":
			asked = {}
			if g.ui.page == "asked": g.ui.close(); g.report()
		"answer":
			if asking.is_empty(): return
			var a := asking
			asking = {}
			if g.ui.page == "asking": g.ui.close(); g.report()
			if m.get("yes") != true: news("They said no")
			elif net.hosting: carry_out(a, g.you)
		"say":
			var i := Net.number(m.get("i"))
			if i >= 0 and i < SAYINGS.size() and heard <= 0: heard = 1.0; news("They say: " + SAYINGS[i])
func news(text: String) -> void: g.ui.tell(text); said_for = 4; g.battle.fx.sfx("step")

# ---------------- asking the other player ----------------
func ask(what: String) -> void:
	if not net.linked(): g.ui.close(); dropped_page(); return
	if not queue.is_empty(): g.ui.close(); g.report(); return # they have just moved
	if asked.get("what") == what and what == "again": reply(true); return # both want it
	asking = {"what": what, "n": g.moves.size()}
	net.send({"t": "ask", "what": what, "n": asking.n})
	g.ui.open("asking", "Asking...", "The other player has to agree.", [["Never mind", "back"]])
func asked_page() -> void:
	g.battle.fx.sfx("twinkle")
	g.ui.open("asked", "Take back?" if asked.what == "undo" else "New game?", "The other player wants to take back a move." if asked.what == "undo" else "The other player wants to start a new game.", [["Allow", "net yes"], ["No", "net no"]], false, false, 1)
func reply(yes: bool) -> void:
	var a := asked
	asked = {}
	if g.ui.page != "": g.ui.close()
	if a.is_empty(): g.report(); return
	asking = {}
	net.send({"t": "answer", "yes": yes})
	if yes and net.hosting: carry_out(a, other())
	else: g.report()
func carry_out(a: Dictionary, who: String) -> void: # host only: do what was agreed, for the side that asked
	if a.n != g.moves.size(): mend(); return
	if a.what == "again":
		if not g.over.is_empty(): g.you = other()
		era += 1; g.slot = 0; g.saved = ""; put([])
	else:
		if not g.moves.any(func(m): return m.piece.color == who): return
		var moves := g.move_list()
		moves.pop_back()
		if ("blue" if moves.size() % 2 == 0 else "red") != who: moves.pop_back()
		era += 1; put(moves)
	net.send(state())

# ---------------- short messages ----------------
func talk_menu() -> void: g.ui.open("talk", "Say", "", range(SAYINGS.size()).map(func(i): return [SAYINGS[i], "net say %d" % i]) + [["Back", "back"]])
func say(i: int) -> void:
	net.send({"t": "say", "i": i}); g.ui.close(); g.report()
	g.ui.tell("You say: " + SAYINGS[i]); said_for = 2.5

# ---------------- losing each other ----------------
func gone(bye := false) -> void:
	if trying: trying = false; net.stop(); join_menu("Nobody answered. Check the IP address and port, and that the host is waiting."); return
	left = bye and net.hosting; ended = bye and not net.hosting
	queue = []; asked = {}; asking = {}; again_in = 1.0
	if g.ui.page in ["asked", "asking"]: g.ui.close(); g.report()
func refused(why: String) -> void:
	if on: again_in = 3.0; return # back too soon; keep trying
	trying = false; net.stop()
	join_menu({"full": "That game already has two players.", "version": "The other player has a different version of the game."}.get(why, "That game is not open any more."))
func dropped_page() -> void:
	var head := "Player left" if left else ("Game closed" if ended else "Connection lost")
	var text := "The other player has closed the game." if ended else ("Waiting for the other player to come back." if net.hosting else "Trying to get back into the game...")
	if net.hosting: text += "\n" + address_line()
	var safe: bool = not g.moves.is_empty() and g.over.is_empty() and not g.unsaved()
	if safe: text += "\nThe game is saved."
	g.ui.open("dropped", head, text, [["Save game", "save", safe or g.moves.is_empty() or not g.over.is_empty()], ["Return to title", "title"]], true, false, 1 if safe else 0)

# ---------------- every step ----------------
func step(dt: float) -> void:
	heard = maxf(0, heard - dt)
	routers = routers.filter(func(r): return r == router or not r.done())
	net.poll(dt)
	if said_for > 0 and not g.ui.asking():
		said_for -= dt
		if said_for <= 0: g.ui.tell("")
	match g.ui.page:
		"wait": wait_page()
		"join":
			if net.look(dt):
				var value: String = g.ui.lines[g.ui.at].get_meta("value") if g.ui.at >= 0 else ""
				join_menu()
				for i in g.ui.lines.size(): # stay on the same line while the list changes
					if g.ui.lines[i].get_meta("value") == value and not g.ui.lines[i].disabled: g.ui.light(i)
	if not on: return
	if not net.linked():
		if not net.hosting and not ended and net.conn == null:
			again_in -= dt
			if again_in <= 0: again_in = 1.0; net.join(target.address, target.port)
		if queue.is_empty() and g.over.is_empty() and not g.busy and not g.ui.page in BUSY_PAGES: dropped_page()
		return
	if g.busy or g.ui.asking(): return
	if not queue.is_empty():
		var e: Array = queue.pop_front()
		var m := g.find_move(e[0], e[1], e[2])
		if m.is_empty(): mend()
		else: g.commit(m)
	elif not asked.is_empty():
		if asked.n == g.moves.size(): asked_page()
		else: reply(false)
