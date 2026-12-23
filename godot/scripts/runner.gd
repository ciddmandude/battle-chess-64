class_name Runner extends RefCounted
# Plays a scene written as a coroutine: each `r.dt = await r.tick` waits for the next frame.
# After a wait finishes the scene sets r.dt = 0 and carries on within the same frame.
signal tick(dt: float)
var dt := 0.0
var done := false
var body: Callable
var started := false
var kids: Array[Runner] = []
func _init(b: Callable) -> void: body = b
func step(d: float) -> void:
	if done: return
	if started: tick.emit(d)
	else:
		started = true; _run()
func _run() -> void:
	await body.call(self)
	done = true
func kill() -> void: # drop a scene half way: unhooked coroutines are freed
	done = true
	for k in kids: k.kill()
	kids.clear()
	for c in tick.get_connections(): tick.disconnect(c.callable)
