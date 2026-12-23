class_name Battle extends Node3D
# The fights: contact, reactions, cameras and step-by-step scenes. Positions and timing match the approved originals.

const TILE := 1.7
# the part of each piece that does the hitting: joint, points on it
const STRIKE := {
	"slash": ["Weapon", [Vector3(0, 0.4, 0), Vector3(0, 0.6, 0), Vector3(0, 0.8, 0), Vector3(0, 1, 0)]],
	"punch": ["Shield", [Vector3(0, 0, 0.06), Vector3(0, 0.15, 0.06), Vector3(0, -0.15, 0.06)]],
	"jab": ["Weapon", [Vector3(0, 0.88, 0), Vector3(0, 0.75, 0)]],
	"smash": ["HandR", [Vector3(0, 0, 0.2), Vector3(0, -0.15, 0.05), Vector3.ZERO]],
	"uppercut": ["HandR", [Vector3(0, 0, 0.1), Vector3(0, 0.1, 0), Vector3.ZERO]],
	"bonk": ["Weapon", [Vector3(0, 0.6, 0), Vector3(0, 0.6, 0.17), Vector3(0, 0.6, -0.17), Vector3(0, 0.77, 0)]]}
var teams: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/teams.json"))
var ranges: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ranges.json"))
var fx: Effects
var camera := Camera3D.new()
var look := Vector3.ZERO # what the camera points at
var A: Actor # attacker
var B: Actor # victim
var target := Vector3.ZERO
var axis := Vector3.RIGHT # direction of the attack
var script_now: Runner
var freeze := 0.0
var shake := 0.0
var shot = null
var hit = null # what happens when the blow connects
var loose = null # a weapon knocked out of someone's hand
var spark_t := 0.0
var shudder := 1.0

func _init() -> void:
	camera.near = 0.1; camera.far = 200
	add_child(camera)
	fx = Effects.new(camera)
	add_child(fx)

# ---------------- cast ----------------
func make(kind: String, side: String) -> Actor:
	var a := Actor.new()
	add_child(a)
	a.setup(kind, side, teams)
	a.on_event = on_event
	a.set_meta("shadow", Effects.floor_card(self, Color("0a0a28"), 0.62, "fx_blob", a.info.radius * 3))
	reveal(a, false)
	return a
func reveal(a: Actor, on: bool) -> void:
	a.visible = on; a.get_meta("shadow").visible = on
func fresh(a: Actor) -> void: # back to a clean idle, whatever happened before
	reveal(a, true)
	a.mood = "open"; a.flash = 0; a.speed = 1; a.play("idle", 0); a.lean = 0; a.lean_v = 0; a.last_speed = 0; a.last_p = null; a.stride = 1; a.inner.position.x = 0
	if a.weapon: a.weapon.visible = true
	if a.n.has("WhiteFlag"): a.n.WhiteFlag.visible = false
func stage(a: Actor, b: Actor, at: Vector3, dir: Vector3) -> void: # choose the fighters and the line they fight along
	if A: A.on_trail = null
	A = a; B = b; target = at; axis = Vector3(dir.x, 0, dir.z).normalized()
	if A: A.on_trail = fx.trail
func stop() -> void: # abandon whatever is playing
	if script_now: script_now.kill()
	script_now = null; hit = null; shot = null; freeze = 0; shake = 0; fx.clear()
	if loose: loose.m.queue_free()
	loose = null
func run(body: Callable) -> void: script_now = Runner.new(body)
func running() -> bool: return script_now != null
func foot(a: Actor) -> Vector3: return a.position
func middle(a: Actor) -> Vector3: return a.tumble.global_position
func chest(a: Actor) -> Vector3: return a.head.global_position
func forward(a: Actor) -> Vector3: return Vector3(sin(a.rotation.y), 0, cos(a.rotation.y))
func on_floor(p: Vector3) -> Vector3: return Vector3(p.x, 0, p.z)
func attack_name() -> String: return A.attacks.keys()[0]
func reach_of() -> float: # how far apart the two stand when the blow lands, measured per pairing
	return ranges["%s %s %s" % [A.kind, attack_name(), B.kind]]
func tall() -> float: return maxf(A.info.height, B.info.height)
# duel space: f along the attack, s toward the camera (the attacker's right-hand side)
func rel(f: float, y: float, s: float) -> Vector3:
	return target + axis * f + Vector3(-axis.z * s, y, axis.x * s)

# ---------------- events from the animations ----------------
func on_event(a: Actor, e: String) -> void:
	match e:
		"contact":
			if hit != null: hit.call()
		"tapHit", "bigHit":
			if hit == null: return
			var big := e == "bigHit"
			fx.hit(strike_at("bonk"), 0.9 if big else 0.6)
			if big: fx.dust(foot(B), 9, 0.32, 1.6)
			fx.sfx("slam" if big else "bonk"); freeze = 0.12 if big else 0.06; shake = 0.24 if big else 0.09
		"slam":
			fx.dust(foot(a) + forward(a) * 1.05, 12, 0.36, 2.2); shake = 0.3; freeze = 0.07; fx.sfx("slam")
		"cast":
			fx.sfx("whoosh")
			var blow = hit
			fx.bolt(a.n.Orb.global_position, middle(B) + Vector3(0, 0.15, 0), Color(a.team.magic), func(): if blow != null: blow.call())
		"stomp":
			fx.dust(foot(a), 4, 0.2, 0.8); shake = maxf(shake, 0.035); fx.sfx("thud")
		"twinkle":
			fx.add("star", middle(a), {"life": 0.5, "s0": 0.2, "s1": 1.5, "spin": 3.0}); reveal(a, false); drop_loose(); fx.sfx("twinkle")
		"drop":
			disarm(a); fx.sfx("whoosh")
		"flag":
			a.n.WhiteFlag.visible = true; fx.dust(a.n.WhiteFlag.global_position, 4, 0.2, 0.7); fx.sfx("hop")
		_:
			fx.sfx("step" if e == "tap" else e)
			match e:
				"step": fx.dust(foot(a) - forward(a) * 0.34, 2, 0.13, 0.35)
				"land": fx.dust(on_floor(middle(a)), 5); shake = maxf(shake, 0.03)
				"thud": fx.dust(on_floor(middle(a)), 9, 0.34, 1.6); shake = 0.14
				"poof":
					var p := middle(a)
					fx.poof(Vector3(p.x, maxf(0.1, p.y), p.z)); reveal(a, false); drop_loose()
func drop_loose() -> void:
	if loose == null: return
	fx.dust(on_floor(loose.m.position), 4, 0.3); loose.m.queue_free(); loose = null
func disarm(a: Actor) -> void: # knocked out of the hand, tumbles across the board
	if a.weapon == null: return
	var m: Node3D = a.weapon.duplicate()
	add_child(m)
	m.transform = a.weapon.global_transform.orthonormalized()
	a.weapon.visible = false
	var v := rel(0.75, 0, 1.5) - target
	loose = {"m": m, "v": Vector3(v.x, 4.6, v.z), "w": 13.0, "down": false}
func strike_at(attack: String) -> Vector3: # where the weapon touches, nudged toward the camera so the flash shows
	var c := chest(B)
	var best := c
	if STRIKE.has(attack):
		var near := INF
		for q in STRIKE[attack][1]:
			var p: Vector3 = A.n[STRIKE[attack][0]].global_transform * q
			if p.distance_to(c) < near: near = p.distance_to(c); best = p
	return Vector3(best.x, maxf(0.2, best.y), best.z) + rel(0, 0, 0.32) - target
func land(attack: String) -> void: # the blow connects
	var att: Dictionary = A.attacks[attack]
	fx.hit(strike_at(attack)); fx.sfx(att.sfx)
	freeze = att.freeze; shake = att.shake; B.flash = 0.75
	B.mood = "scared" if att.death in ["stagger", "zap"] else "dead"
	B.play(att.death, 0)
	if att.death in ["knock", "launch"]: disarm(B)

# ---------------- scenes ----------------
func wait(r: Runner, s: float) -> void:
	var t := 0.0
	while true:
		t += r.dt
		if t >= s: break
		r.dt = await r.tick
	r.dt = 0
func until(r: Runner, f: Callable) -> void:
	while not f.call(): r.dt = await r.tick
	r.dt = 0
func together(r: Runner, bodies: Array) -> void:
	for b in bodies: r.kids.append(Runner.new(b))
	while true:
		var busy := false
		for k in r.kids:
			k.step(r.dt)
			if not k.done: busy = true
		if not busy: break
		r.dt = await r.tick
	r.kids.clear(); r.dt = 0
static func heading(d: Vector3) -> float: return atan2(d.x, d.z)
# hurry > 1 plays the same walk faster, feet and body together
func walk_to(r: Runner, a: Actor, to: Vector3, hurry := 1.0) -> void:
	var start := a.position
	var d := start.distance_to(to)
	if d < 0.02: return
	# whole half-strides only, starting and ending with the feet together; stride length absorbs the difference
	var c: Dictionary = a.clips.walk
	var full: float = c.speed * c.dur
	var half := maxi(1, roundi((2 * d) / full))
	a.stride = d / (half * full / 2)
	var pace: float = d / (half * c.dur / 2) * hurry
	a.play("walk", 0.1); a.t = c.dur * 0.25; a.speed = hurry
	var x := 0.0
	while true:
		x = minf(d, x + pace * r.dt)
		a.position = start.lerp(to, x / d)
		if x >= d - 1e-6: break
		r.dt = await r.tick
	r.dt = 0; a.speed = 1
func turn(r: Runner, a: Actor, yaw: float, s: float, hurry := 1.0, steps := true) -> void:
	var y0 := a.rotation.y
	var dy := atan2(sin(yaw - y0), cos(yaw - y0))
	if absf(dy) < 0.02: return
	if steps: # small steps on the spot, never a spin on ice
		a.stride = 0.25; a.play("walk", 0.08); s = a.clips.walk.dur * (1.0 if absf(dy) > 1 else 0.5) / hurry; a.speed = hurry
	var t := 0.0
	while true:
		t = minf(1, t + r.dt / s)
		a.rotation.y = y0 + dy * t * t * (3 - 2 * t)
		if t >= 1: break
		r.dt = await r.tick
	r.dt = 0; a.speed = 1
func aim(from: Vector3, look1: Vector3, to: Vector3, look2: Vector3, dur: float) -> void: # a moving camera shot
	shot = {"from": from, "look": look1, "to": to, "look2": look2, "dur": dur, "t": 0.0}
# the fight itself, from one square away to the victory pose. dest: where the winner ends up
func duel(r: Runner, dest: Vector3) -> void:
	var k := 0.55 + 0.25 * tall()
	var y := 0.46 * tall()
	var yaw := heading(axis)
	var gap := reach_of()
	var off := dest - target
	await walk_to(r, A, rel(-maxf(TILE, gap), 0, 0))
	A.play("idle", 0.15); A.mood = "angry"
	aim(rel(-0.85, 1.35, 5.1 * k), rel(-0.85, y, 0), rel(-0.8, 1.2, 4.4 * k), rel(-0.8, y, 0), 2.2)
	await wait(r, 0.15)
	B.play("alert", 0.05)
	await wait(r, 0.15)
	await turn(r, B, yaw + PI, 0.25, 1, false)
	await wait(r, 0.7)
	await walk_to(r, A, rel(-gap, 0, 0))
	A.play("idle", 0.12)
	await wait(r, 0.1)
	var c := -gap / 2
	var attack := attack_name()
	var death: String = A.attacks[attack].death
	aim(rel(c - 0.7, 0.8, 3.6 * k), rel(c, y, 0), rel(c - 0.55, 0.75, 3.35 * k), rel(c + 0.05, y, 0), 1.6)
	hit = land.bind(attack)
	A.play(attack, 0.1)
	await wait(r, 0.2)
	B.mood = "scared"; B.play("cower", 0.1)
	await until(r, func(): return B.clip_name == death and B.t > 0.06)
	match death:
		"knock": aim(rel(-1.35, 1.5, 4.85 * k), rel(0.25, 0.7, 0), rel(-0.65, 1.3, 4.7 * k), rel(0.55, 0.5, 0), 1.8)
		"launch": aim(rel(-2.4, 0.7, 3.4 * k), rel(0, 1.2, 0), rel(-2.9, 0.6, 3.5 * k), rel(2.8, 4.3, 0), 1.0)
		"zap": aim(rel(-2.2, 1.3, 4.6 * k), rel(-0.7, 1, 0), rel(-1.1, 0.9, 4.3 * k), rel(-0.5, 1.2, 0), 2)
		_: aim(camera.position, look, rel(c + 0.2, 1.7, 3.3 * k), rel(c + 0.25, 0.5, 0), 2)
	await until(r, func(): return B.done and A.clip_name == "idle")
	hit = null; A.mood = "open"
	await wait(r, 0.15)
	aim(rel(-1.9, 1.4, 4.4 * k), rel(-0.4, y, 0), rel(-1.3, 1.3, 4.1 * k), rel(0, y, 0), 1.4)
	await walk_to(r, A, dest)
	aim((rel(2.75, 1.05, 2.55)).lerp(rel(0, 1.05, 0), 1 - k) + off, rel(0, y + 0.05, 0) + off, rel(2.25, 0.95, 2.25) + off, rel(0, y + 0.15, 0) + off, 2.4)
	await turn(r, A, yaw - 0.6, 0.25)
	A.play("idle", 0.12)
	await wait(r, 0.12)
	fx.sfx("win"); A.play("victory", 0.1)
	await until(r, func(): return A.clip_name == "idle")
	await wait(r, 0.4)
	shot = null

# ---------------- frame ----------------
func step(real: float, cast: Array) -> void:
	var held := freeze > 0
	freeze -= real
	var act := 0.0 if held else real
	if not held and script_now:
		var s := script_now
		s.step(real)
		if s.done and script_now == s: script_now = null
	for a in cast: a.update(act)
	if B:
		B.inner.position.x = 0
		if held and B.flash > 0.1: # rattles in place while the hit is frozen
			shudder = -shudder; B.inner.position.x = shudder * 0.035
		if not held:
			B.flash = maxf(0, B.flash - real * 8)
			if B.clip_name == "zap" and not B.done: # crackle while the spell holds
				B.flash = maxf(B.flash, 0.4 if sin(B.t * 45) > 0.3 else 0.0)
				spark_t += real
				if spark_t > 0.05:
					spark_t = 0
					var a := randf() * TAU
					fx.add("glow", middle(B) + Vector3(cos(a) * 0.5, randf() - 0.5, sin(a) * 0.5), {"life": 0.4, "v": Vector3(0, 1.2, 0), "s0": 0.26, "s1": 0.05, "spin": 7.0, "color": Color(A.team.magic)})
	if loose != null and not held and not loose.down:
		var m: Node3D = loose.m
		loose.v.y -= 11 * real; m.position += loose.v * real; m.rotate_object_local(Vector3.RIGHT, loose.w * real)
		if m.position.y < 0.06:
			m.position.y = 0.06
			if loose.v.y < -2.5:
				loose.v *= Vector3(0.5, -0.4, 0.5); loose.w *= 0.6; fx.sfx("step")
			else:
				loose.down = true; m.basis = Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.BACK, 1.1)
	for a in cast:
		var s: MeshInstance3D = a.get_meta("shadow")
		if not s.visible: continue
		var p := middle(a)
		s.position = Vector3(p.x, 0.012, p.z)
		s.scale = Vector3.ONE * (a.info.radius * 3 * maxf(0.5, 1 - maxf(0, p.y - a.mid - 0.03) * 0.5) * minf(1, a.tumble.scale.x * 1.2))
	fx.draw_trail(0.0 if held else real)
	if shot != null:
		shot.t = minf(1, shot.t + real / shot.dur)
		var k: float = shot.t * shot.t * (3 - 2 * shot.t)
		view(shot.from.lerp(shot.to, k), shot.look.lerp(shot.look2, k))
	shake = maxf(0, shake - real * 0.55)
	camera.h_offset = (randf() - 0.5) * shake; camera.v_offset = (randf() - 0.5) * shake
	fx.update(real * 0.35 if held else real)
func view(from: Vector3, at: Vector3) -> void:
	look = at; camera.look_at_from_position(from, at)
