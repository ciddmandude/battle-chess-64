class_name Router extends RefCounted
# Asks the host's own router (UPnP) to let the other player in, and tells it to stop afterwards. Slow, so it lives on a thread.
# Talks to the router only, never to a server: the router also knows the address the internet sees.

const LEASE := 86400 # seconds; the router forgets the opening by itself if the game never gets to close it
const NAME := "Battle Chess 64"
var make := func(): return UPNP.new() # tests put a pretend router here
var state := "" # "asking", "open" or "shut"
var address := "" # as the internet sees it, once open
var thread: Thread = null
var enough := Semaphore.new()
var over := false # read by the thread
var lock := Mutex.new()

func open(port: int) -> void:
	state = "asking"; thread = Thread.new(); thread.start(work.bind(port))
func close() -> void: # returns at once; the thread tidies up
	lock.lock(); over = true; lock.unlock()
	enough.post()
func finish() -> void: # waits for the tidying up, when the program ends
	close()
	if thread and thread.is_started(): thread.wait_to_finish()
	thread = null
func done() -> bool: return thread == null or not thread.is_alive()
func stopped() -> bool:
	lock.lock()
	var x := over
	lock.unlock()
	return x
func tell(s: String, a := "") -> void: (func(): state = s; address = a).call_deferred()
func work(port: int) -> void:
	var u = make.call()
	if u.discover(2500, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS or u.get_gateway() == null or not u.get_gateway().is_valid_gateway():
		tell("shut"); return
	if stopped(): return
	var got: int = u.add_port_mapping(port, port, NAME, "UDP", LEASE)
	if got == UPNP.UPNP_RESULT_ONLY_PERMANENT_LEASE_SUPPORTED: got = u.add_port_mapping(port, port, NAME, "UDP", 0)
	if got != UPNP.UPNP_RESULT_SUCCESS: tell("shut"); return
	var a: String = u.query_external_address()
	# a private address here means another router stands in front of this one, and nobody can get through both
	if a.is_valid_ip_address() and not a.contains(":") and not Net.is_private(a): tell("open", a); enough.wait()
	else: tell("shut")
	u.delete_port_mapping(port, "UDP")
