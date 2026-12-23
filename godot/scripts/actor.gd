class_name Actor extends Node3D
# One animated piece. A pose is a set of named channels (positions, directions or degrees).
# Hands and feet are placed by target and the limbs solved to reach them, so feet stay planted.
# Clips live in data/<kind>.json; looped moves (idle, walk...) in loops.gd; models in pieces/*.tscn.

const HITS := ["contact", "tapHit", "bigHit", "slam"]
const YXZ := EULER_ORDER_YXZ
static var library := {} # data per kind, loaded once

var kind: String
var side: String
var info: Dictionary
var attacks: Dictionary
var team: Dictionary
var clips: Dictionary
var base: Dictionary
var rig: Dictionary
var mid := 0.6

var clip_name := ""
var clip: Dictionary
var t := 0.0
var done := false
var pose: Dictionary
var from: Dictionary
var fade := 1.0
var fade_dur := 0.0
var speed := 1.0
var time := 0.0
var blink := randf() * 3.0
var mood := "open"
var flash := 0.0: set = set_flash
var stride := 1.0
var lean := 0.0
var lean_v := 0.0
var last_speed := 0.0
var last_p = null
var on_event := func(_p, _e): pass
var on_trail = null # set for the attacker: called with both ends of the weapon

var n := {} # joints by name
var mats: Array[ShaderMaterial] = []
var face_mat: ShaderMaterial
var faces := {}
var face_now := ""
var tumble: Node3D
var inner: Node3D
var body: Node3D # the joint that leans: chest for the knight, body for the rest
var head: Node3D
var weapon: Node3D
var arm_r := {}
var arm_l := {}
var leg_r := {}
var leg_l := {}
# springs: the knight's tail, the queen's curls
var tail_a := Vector2(0.6, 0)
var tail_v := Vector2.ZERO
var tail_last := Vector3.ZERO
var tail_yaw := 0.0
var curl_a := 0.0
var curl_v := 0.0
var curl_y := 0.0

static func v3(a) -> Vector3:
	return Vector3(a[0], a[1] if a.size() > 1 else 0.0, a[2] if a.size() > 2 else 0.0)
static func load_kind(k: String) -> Dictionary:
	if library.has(k): return library[k]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % k))
	Moves.add(k, d)
	for c in d.base: d.base[c] = v3(d.base[c])
	for p in d.poses.values():
		for c in p: p[c] = v3(p[c])
	for c in d.clips.values():
		if c.has("keys"): c.tracks = bake(c.keys, d.base)
	library[k] = d
	return d
# keys: [{t, stop?, channel: [..] or 0}]. Channels may skip keys. stop = come to rest there. 0 = the base pose.
static func bake(keys: Array, b: Dictionary) -> Dictionary:
	var out := {}
	for k in keys:
		for c in k:
			if c == "t" or c == "stop": continue
			if not out.has(c): out[c] = []
			out[c].append([k.t, b[c] if not k[c] is Array else v3(k[c]), k.has("stop")])
	for c in out:
		if out[c][0][0] > 0: out[c].push_front([0.0, b[c], true])
	return out
static func slope(tr: Array, j: int) -> Vector3:
	if j <= 0 or j >= tr.size() - 1 or tr[j][2]: return Vector3.ZERO
	return (tr[j + 1][1] - tr[j - 1][1]) / (tr[j + 1][0] - tr[j - 1][0])
static func sample(tr: Array, at: float) -> Vector3:
	var last := tr.size() - 1
	if at <= tr[0][0]: return tr[0][1]
	if at >= tr[last][0]: return tr[last][1]
	var i := 0
	while at > tr[i + 1][0]: i += 1
	var h: float = tr[i + 1][0] - tr[i][0]
	var u: float = (at - tr[i][0]) / h
	var u2 := u * u
	var u3 := u2 * u
	return (2 * u3 - 3 * u2 + 1) * tr[i][1] + (u3 - 2 * u2 + u) * h * slope(tr, i) + (3 * u2 - 2 * u3) * tr[i + 1][1] + (u3 - u2) * h * slope(tr, i + 1)

func setup(k: String, s: String, teams: Dictionary) -> Actor:
	kind = k; side = s; team = teams[s]
	var d := load_kind(k)
	info = d.info; attacks = d.attacks; clips = d.clips; base = d.base; rig = d.rig; mid = rig.mid; pose = base
	var model: Node3D = load("res://pieces/%s_%s.tscn" % [k, s]).instantiate()
	add_child(model)
	var own := {} # materials are copied, so a hit flashes only this piece
	collect(model, own)
	for m in ["open", "half", "closed", "angry", "scared", "dead"]:
		faces[m] = load("res://assets/textures/%s_%s_face_%s.png" % [k, s, m])
	face_mat = n.Face.material_override
	tumble = n.Tumble; inner = n.Inner; head = n.Head; body = n.get("Chest", n.get("Body")); weapon = n.get("Weapon")
	arm_r = {"up": n.ArmR, "lo": n.ForeR, "end": n.HandR, "a": rig.arm.a, "b": rig.arm.b}
	arm_l = {"up": n.ArmL, "lo": n.ForeL, "end": n.HandL, "a": rig.arm.a, "b": rig.arm.b}
	if k == "knight":
		leg_r = {"up": n.LegR, "lo": n.ShinR, "end": n.FootR, "a": rig.leg.a, "b": rig.leg.b}
		leg_l = {"up": n.LegL, "lo": n.ShinL, "end": n.FootL, "a": rig.leg.a, "b": rig.leg.b}
	play("idle", 0)
	return self
func collect(node: Node, own: Dictionary) -> void:
	n[String(node.name)] = node
	if node is MeshInstance3D:
		var m: ShaderMaterial = node.material_override
		if not own.has(m):
			own[m] = m.duplicate()
			mats.append(own[m])
		node.material_override = own[m]
	for c in node.get_children(): collect(c, own)
func set_flash(v: float) -> void:
	if v == flash: return
	flash = v
	for m in mats: m.set_shader_parameter("flash", v)

func play(c: String, f := 0.15) -> void:
	# blend from the current pose, but never unwind whole spins
	from = pose.duplicate()
	var tw: Vector3 = from.tumble
	from.tumble = Vector3(tw.x - 360 * roundf(tw.x / 360), tw.y - 360 * roundf(tw.y / 360), tw.z - 360 * roundf(tw.z / 360))
	fade = 0.0 if f > 0 else 1.0
	fade_dur = f; clip_name = c; clip = clips[c]; t = 0.0; done = false
func eval(at: float, f := -1.0) -> Dictionary:
	if f < 0: f = fade
	var out := base.duplicate()
	if clip.has("tracks"):
		for c in clip.tracks: out[c] = sample(clip.tracks[c], at)
	else: out.merge(Loops.pose(self, clip_name, at / clip.dur, at), true)
	if f < 1:
		var k := f * f * (3 - 2 * f)
		for c in out: out[c] = from[c] + (out[c] - from[c]) * k
	return out

func update(dt: float) -> void:
	dt *= speed; time += dt
	var t0 := t
	var c := clip
	var t1 := t0 + dt
	fade = minf(1.0, fade + dt / (fade_dur if fade_dur > 0 else 1.0))
	var events: Array = c.get("events", [])
	# blows land on their exact pose: stop this frame at the moment of contact
	if not c.has("loop"):
		for e in events:
			if e[1] in HITS and e[0] > t0 + 1e-6 and e[0] < t1:
				t1 = e[0]
				break
	var due := events.filter(func(e): return e[0] > t0 + 1e-6 and e[0] <= t1 + 1e-6)
	if c.has("loop"):
		if t1 >= c.dur:
			t1 = fmod(t1, c.dur)
			due.append_array(events.filter(func(e): return e[0] > 1e-6 and e[0] <= t1 + 1e-6))
	elif t1 >= c.dur:
		t1 = c.dur; done = true
	# sub-steps give the weapon trail a smooth arc even at 30 fps
	if c.has("trail") and on_trail != null:
		for i in range(1, 5):
			var at := t0 + ((t1 - t0) * i) / 5
			if in_trail(at):
				apply(eval(at)); trail_point()
	t = t1; pose = eval(t1); apply(pose); secondary(dt)
	if in_trail(t1): trail_point()
	sway(dt)
	for e in due: on_event.call(self, e[1])
	if clip != c: return
	if done and c.has("next"): play(c.next, c.get("nextFade", 0.2))
func in_trail(at: float) -> bool:
	return clip.get("trail", []).any(func(r): return at > r[0] and at < r[1])
func trail_point() -> void:
	if on_trail != null and clip.has("tips"): on_trail.call(weapon.global_transform * Vector3(0, clip.tips[0], 0), weapon.global_transform * Vector3(0, clip.tips[1], 0))
	elif on_trail != null and n.has("TipA"): on_trail.call(n.TipA.global_position, n.TipB.global_position)
# the body lags when the piece starts, tips and settles when it stops
func sway(dt: float) -> void:
	if dt <= 0: return
	var p := position
	var last: Vector3 = p if last_p == null else last_p
	var v := ((p.x - last.x) * sin(rotation.y) + (p.z - last.z) * cos(rotation.y)) / dt
	if absf(v) > 5: v = 0
	last_p = p
	lean_v -= (v - last_speed) * 0.85; last_speed = v
	for i in 2:
		lean_v += (-lean * 130 - lean_v * 9) * dt / 2; lean += lean_v * dt / 2
	body.rotation.x += lean
	if kind != "rook": head.rotation.x -= lean * 0.5

# ---------------- pose to joints ----------------
static func turn_to(node: Node3D, r: Vector3) -> void:
	node.rotation = r * (PI / 180)
static func euler_q(r: Vector3) -> Quaternion:
	return Quaternion(Basis.from_euler(r * (PI / 180), YXZ))
# how far a pitched foot must rise for its toe or heel to stay on the floor
static func foot_lift(deg: float, toe: float, heel: float) -> float:
	return maxf(sin(deg_to_rad(deg)) * toe, -sin(deg_to_rad(deg)) * heel)
func apply(p: Dictionary) -> void:
	tumble.position = p.root + Vector3(0, mid, 0)
	turn_to(tumble, p.tumble)
	tumble.scale = Vector3.ONE * maxf(0.01, p.size.x)
	var q: float = p.squash.x
	var w := minf(1.45, 1 / sqrt(q))
	# upright: squash toward the floor. On its back: squash along the depth of the body
	var lying: bool = absf(p.tumble.x) > 200 and absf(sin(deg_to_rad(p.tumble.x))) > 0.7
	inner.scale = Vector3(w, w, q) if lying else Vector3(w, q, w)
	inner.position.y = -mid * w if lying else -mid
	if kind == "knight": apply_knight(p)
	else: apply_toon(p)
	arm_r.end.basis = Basis(arm_r.q).scaled(Vector3.ONE * p.fistR.x)
	arm_l.end.basis = Basis(arm_l.q).scaled(Vector3.ONE * p.fistL.x)
func apply_toon(p: Dictionary) -> void:
	# leaning tips the body up onto the edge of its base rather than through the floor
	body.position = Vector3(p.body.x, rig.bodyY + p.body.y + absf(sin(deg_to_rad(p.bodyR.x))) * rig.hem, p.body.z)
	turn_to(body, p.bodyR)
	if kind != "rook": turn_to(head, p.headR) # the rook is one solid tower: its head never turns
	var off := Vector3(0, rig.bodyY, 0)
	var fore := reach(arm_r, p.handR - off, Vector3(-0.8, -0.6, -0.4))
	arm_r.q = arm_r.ql.inverse() * aim_y(p.grip, fore + Vector3(0, -0.2, 0.15))
	reach(arm_l, p.handL - off, Vector3(0.8, -0.6, -0.4))
	arm_l.q = arm_l.ql.inverse()
	if n.has("FootL"):
		for f in [[n.FootL, p.footL, p.toeL], [n.FootR, p.footR, p.toeR]]:
			f[0].position = f[1] + Vector3(0, foot_lift(f[2].x, 0.25 * rig.footK, 0.12 * rig.footK), 0)
			turn_to(f[0], f[2])
func apply_knight(p: Dictionary) -> void:
	var hips: Node3D = n.Hips
	hips.position = Vector3(0, 0.5, 0) + p.hips
	turn_to(hips, p.hipsR); turn_to(body, p.chestR); turn_to(head, p.headR)
	var fore := reach(arm_r, p.handR, Vector3(-0.7, -0.5, -0.6))
	arm_r.q = arm_r.ql.inverse() * aim_y(p.blade, fore + Vector3(0, -0.2, 0.15))
	reach(arm_l, p.handL, Vector3(0.8, -0.6, -0.4))
	arm_l.q = arm_l.ql.inverse() * aim_z(p.shield)
	var inv := euler_q(p.hipsR).inverse()
	for l in [[leg_l, p.footL, p.toeL, 1.0], [leg_r, p.footR, p.toeR, -1.0]]:
		var ankle: Vector3 = inv * (l[1] + Vector3(0, 0.135 + foot_lift(l[2].x, 0.25, 0.1), 0) - hips.position)
		reach(l[0], ankle, inv * Vector3(l[3] * 0.25, 0, 1))
		l[0].end.quaternion = l[0].ql.inverse() * (inv * euler_q(l[2]))
# quaternion with local y along dir and local z as near hint as possible
static func aim_y(dir: Vector3, hint: Vector3) -> Quaternion:
	var y := dir.normalized()
	var z := hint - y * hint.dot(y)
	if z.length_squared() < 1e-6: z = Vector3(y.y, -y.x, 0.01)
	z = z.normalized()
	var x := y.cross(z).normalized()
	return Quaternion(Basis(x, y, x.cross(y)))
static func aim_z(dir: Vector3) -> Quaternion:
	var z := dir.normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Quaternion(Basis(x, z.cross(x), z))
# Two-bone reach; bones hang along -Y. Leaves the lower bone's rotation in limb.ql, returns its direction.
static func reach(l: Dictionary, target: Vector3, pole: Vector3) -> Vector3:
	var a: float = l.a
	var b: float = l.b
	var d: Vector3 = target - l.up.position
	# ease into full stretch, so elbows and knees never snap straight
	var full := a + b
	var soft := full * 0.9
	var ln := d.length()
	if ln > soft: ln = full - (full - soft) * exp((soft - ln) / (full - soft))
	ln = minf(maxf(ln, absf(a - b) + 0.02), full - 0.002)
	d = d.normalized()
	var bend := (pole - d * pole.dot(d)).normalized()
	var c := (a * a + ln * ln - b * b) / (2 * a * ln)
	var u := d * c + bend * sqrt(maxf(0, 1 - c * c))
	var fore := (d * ln - u * a).normalized()
	var qu := aim_y(-u, bend)
	l.ql = aim_y(-fore, bend)
	l.up.quaternion = qu
	l.lo.quaternion = qu.inverse() * l.ql
	return fore

# ---------------- small extras: blinking, springs ----------------
func secondary(dt: float) -> void:
	# quick double blink about every two seconds
	var f := int(floorf(fmod(time + blink, 2.13) * 30))
	var look := mood
	if mood == "open" and f < 7: look = ["half", "closed", "half", "open", "half", "closed", "half"][f]
	if look != face_now:
		face_now = look; face_mat.set_shader_parameter("map", faces[look])
	match kind:
		"bishop":
			var hot := clip_name == "cast" and t > 0.25 and t < 2.4
			n.Orb.scale = Vector3.ONE * ((1.5 if hot else 1.0) + sin(time * (40 if hot else 4)) * (0.35 if hot else 0.08))
		"rook": n.Pennant.rotation.y = -1.2 + sin(time * 5) * 0.35
		"queen": # curls fling outward when the gown spins
			if dt <= 0: return
			var y := deg_to_rad(pose.tumble.y)
			var spin := absf(y - curl_y) / dt
			curl_y = y
			curl_v += ((minf(1.15, spin * 0.05) - curl_a) * 140 - curl_v * 10) * dt; curl_a += curl_v * dt
			n.CurlR.rotation = Vector3(0, 0, -0.08 - curl_a); n.CurlL.rotation = Vector3(0, 0, 0.08 + curl_a)
		"knight": # tail lags behind movement and turning
			if dt <= 0: return
			var now: Vector3 = n.Hips.global_position
			var v := (now - tail_last) / dt
			if v.length() > 8: v = Vector3.ZERO
			tail_last = now
			var yaw: float = rotation.y + deg_to_rad(pose.hipsR.y)
			var spin := clampf((yaw - tail_yaw) / dt, -9, 9)
			tail_yaw = yaw
			v = v.rotated(Vector3.UP, -yaw)
			var goal := Vector2(0.5 + clampf(v.z * 0.28 - v.y * 0.3, -0.4, 0.9), clampf(spin * 0.12 + sin(time * 2.4) * 0.12, -0.8, 0.8))
			for i in 2:
				tail_v += ((goal - tail_a) * 120 - tail_v * 11) * dt; tail_a += tail_v * dt
			n.Tail.rotation = Vector3(tail_a.x, 0, tail_a.y)
