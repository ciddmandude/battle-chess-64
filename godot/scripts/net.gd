class_name Net extends RefCounted
# The wire between two copies of the game: one hosts, one joins, directly and without a server. Knows nothing about chess.
# Messages are small JSON dictionaries with a "t" for their type. Whatever arrives may be nonsense, so it is checked before use.

const VERSION := 1 # raise when the messages change: only equal versions play together
const PORT := 24640 # to host on, unless the host enters another
const LOOK := 24639 # hosts answer here when somebody on the home network looks for games
const BYE := 7 # sent along with a disconnection that is meant
const BIGGEST := 60000 # bytes in one message
const FIRST := ["Brave", "Clever", "Merry", "Mighty", "Noble", "Quick", "Sleepy", "Sneaky"]
const LAST := ["Bishop", "Castle", "King", "Knight", "Pawn", "Queen", "Rook", "Shield"]

var got := func(_m: Dictionary): pass # a message from the other player
var joined := func(): pass # host: a player got in
var gone := func(_bye: bool): pass # the connection to the other player ended, with or without a goodbye, or never came about
var refused := func(_why: String): pass # guest: "full" or "version"
var here := "*" # where to listen; tests stay inside this PC with 127.0.0.1
var conn: ENetConnection = null
var mate: ENetPacketPeer = null # the other player, once let in
var hosting := false
var port := 0
var key := 0 # a number for this game, which also gives it its name in the list
var me := randi() # tells a player who comes back from somebody new
var mate_id := -1
var waiting := {} # host: connections that have not said hello -> seconds
var age := 0.0
var ear: PacketPeerUDP = null # host: hears who is looking; guest: hears the answers
var found := {} # guest: "address:port" -> {name, address, port, key, free, age}
var ask_in := 0.0

# ---------------- addresses ----------------
static func good_ip(text: String) -> bool:
	var p := text.split(".")
	return p.size() == 4 and Array(p).all(func(x): return x.is_valid_int() and x.length() <= 3 and int(x) >= 0 and int(x) < 256)
static func good_port(text: String) -> bool: return text.is_valid_int() and int(text) > 0 and int(text) < 65536
static func split(text: String) -> Array: # "1.2.3.4:5" -> ["1.2.3.4", "5"], whatever else was copied with it
	var r := RegEx.create_from_string("(\\d{1,3}(?:\\.\\d{1,3}){3})(?:\\D{1,8}(\\d{1,5})(?!\\d))?").search(text)
	return ["", ""] if r == null else [r.get_string(1), r.get_string(2)]
static func is_private(a: String) -> bool:
	var p := a.split(".")
	if p.size() != 4: return true
	var x := int(p[0])
	var y := int(p[1])
	return x == 10 or x == 127 or x == 0 or (x == 192 and y == 168) or (x == 172 and y >= 16 and y < 32) or (x == 169 and y == 254) or (x == 100 and y >= 64 and y < 128)
static func home_addresses() -> Array: # of this PC on its own network, the likeliest first
	var list := Array(IP.get_local_addresses()).filter(func(a): return not a.contains(":") and is_private(a) and not a.begins_with("127.") and not a.begins_with("169.254."))
	var rank := func(a): return 0 if a.begins_with("192.168.") else (1 if a.begins_with("10.") else 2)
	list.sort_custom(func(a, b): return rank.call(a) < rank.call(b))
	return list
static func name_for(key_: int) -> String: return FIRST[key_ & 7] + " " + LAST[key_ >> 3 & 7] # nobody's real name goes over the network
static func number(v) -> int: return int(v) if (v is float and is_finite(v) and absf(v) < 1e12) or v is int else -1

# ---------------- host ----------------
func host(on_port: int) -> bool:
	stop(); hosting = true; key = randi() & 0xfffff; mate_id = -1
	port = on_port; conn = ENetConnection.new()
	if conn.create_host_bound(here, port, 6, 1) != OK: conn = null; hosting = false; return false
	ear = PacketPeerUDP.new()
	if ear.bind(LOOK, "0.0.0.0" if here == "*" else here) != OK: ear = null # a second host on this PC: its address still works
	return true
func hello(p: ENetPacketPeer, m: Dictionary) -> void:
	var why := ""
	if number(m.get("v")) != VERSION: why = "version"
	elif mate and number(m.get("me")) != mate_id: why = "full"
	waiting.erase(p)
	if why != "": post(p, {"t": "no", "why": why}); p.peer_disconnect_later(); return
	if mate: # back before the old connection was given up
		var old := mate
		mate = null; old.peer_disconnect_now()
	mate = p; mate_id = number(m.get("me")); joined.call()
func answer_lookers() -> void:
	for i in 20:
		if ear == null or ear.get_available_packet_count() == 0: return
		var text := ear.get_packet().get_string_from_ascii()
		var from := ear.get_packet_ip()
		if text != "battle chess 64?" or not is_private(from): continue
		ear.set_dest_address(from, ear.get_packet_port())
		ear.put_packet(JSON.stringify({"game": "battle chess 64", "v": VERSION, "port": port, "key": key, "free": mate == null}).to_ascii_buffer())

# ---------------- guest ----------------
func join(address: String, port_: int) -> bool:
	stop(); port = port_; age = 0
	conn = ENetConnection.new()
	if conn.create_host(1, 1) != OK: conn = null; return false
	var p := conn.connect_to_host(address, port_, 1)
	if p == null: conn = null; return false
	patience(p)
	return true
func look(dt: float) -> bool: # searches the home network; true if the list changed
	if ear == null:
		found = {}; ask_in = 0; ear = PacketPeerUDP.new(); ear.set_broadcast_enabled(true)
		if ear.bind(0, "0.0.0.0" if here == "*" else here) != OK: ear = null; return false
	ask_in -= dt
	if ask_in <= 0:
		ask_in = 1.0
		var to := ["127.0.0.1"]
		if here == "*":
			to.append("255.255.255.255")
			for a in home_addresses(): to.append(a.substr(0, a.rfind(".")) + ".255") # each network of this PC
		for a in to: ear.set_dest_address(a, LOOK); ear.put_packet("battle chess 64?".to_ascii_buffer())
	var was := listed()
	for k in found.keys():
		found[k].age += dt
		if found[k].age > 3.5: found.erase(k)
	for i in 50:
		if ear.get_available_packet_count() == 0: break
		var raw := ear.get_packet()
		var from := ear.get_packet_ip()
		var m = parse(raw)
		if m.get("game") != "battle chess 64" or not is_private(from): continue
		var p := number(m.get("port"))
		var k := number(m.get("key"))
		if p < 1 or p > 65535 or k < 0 or k > 0xfffff or found.size() >= 6 and not found.has(k): continue
		if found.has(k) and found[k].address != "127.0.0.1" and from != found[k].address: continue # the same game heard on two networks
		found[k] = {"name": name_for(k), "address": from, "port": p, "key": k, "free": m.get("free") == true and number(m.get("v")) == VERSION, "age": 0.0}
	return listed() != was
func listed() -> Array: return found.keys().map(func(k): return [k, found[k].free])
func deaf() -> void: # stop looking
	if ear: ear.close()
	ear = null; found = {}

# ---------------- both ----------------
static func patience(p: ENetPacketPeer) -> void: p.set_timeout(32, 5000, 10000) # a lost player is noticed in 5 to 10 seconds
static func parse(raw: PackedByteArray) -> Dictionary:
	if raw.size() == 0 or raw.size() > BIGGEST or raw[0] != 123: return {} # 123 is {
	var j := JSON.new()
	if j.parse(raw.get_string_from_utf8()) != OK or not j.data is Dictionary: return {}
	return j.data
func post(p: ENetPacketPeer, m: Dictionary) -> void:
	if p and p.get_state() == ENetPacketPeer.STATE_CONNECTED: p.send(0, JSON.stringify(m).to_utf8_buffer(), ENetPacketPeer.FLAG_RELIABLE)
func send(m: Dictionary) -> void: post(mate, m)
func linked() -> bool: return mate != null
func poll(dt: float) -> void:
	if hosting: answer_lookers()
	if conn == null: return
	if not hosting and mate == null:
		age += dt
		if age > 8: drop(); gone.call(false); return
	for p in waiting.keys():
		waiting[p] += dt
		if waiting[p] > 5: waiting.erase(p); p.peer_disconnect_now()
	for i in 64:
		if conn == null: return # a message ended it
		var e := conn.service()
		var p: ENetPacketPeer = e[1]
		match e[0]:
			ENetConnection.EVENT_CONNECT:
				patience(p)
				if hosting: waiting[p] = 0.0
				else: post(p, {"t": "hello", "v": VERSION, "me": me})
			ENetConnection.EVENT_DISCONNECT:
				waiting.erase(p)
				if hosting:
					if p == mate: mate = null; gone.call(e[2] == BYE)
				else: drop(); gone.call(e[2] == BYE); return
			ENetConnection.EVENT_RECEIVE:
				var m := parse(p.get_packet())
				if not m.get("t") is String: continue
				if hosting:
					if waiting.has(p):
						if m.t == "hello": hello(p, m)
					elif p == mate: got.call(m)
				elif m.t == "no": drop(); refused.call(str(m.get("why"))); return
				else:
					if mate == null: mate = p
					got.call(m)
			_: return
func drop() -> void: # guest: gives up this connection
	mate = null
	if conn: conn.destroy()
	conn = null
func stop() -> void: # tells the other side, as well as one can on the way out
	if conn and mate:
		conn.flush(); mate.peer_disconnect_now(BYE); conn.flush()
	drop(); deaf(); hosting = false; waiting = {}
