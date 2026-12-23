class_name Effects extends Node3D
# Impact stars, dust, smoke, spell bolts, the weapon trail, blob shadows and sounds.

const TRAIL_LIFE := 0.17
static var flat_quad: ArrayMesh
var camera: Camera3D
var list: Array[Dictionary] = []
var bolts: Array[Dictionary] = []
var spare: Array[MeshInstance3D] = []
var cards := {} # materials by picture and colour
var card: ArrayMesh
var points: Array[Dictionary] = []
var trail_mesh := ImmediateMesh.new()
var trail_mat: ShaderMaterial
var players: Array[AudioStreamPlayer] = []
var next_player := 0
var sounds := {}
var sound_on := true

func _init(cam: Camera3D) -> void:
	camera = cam
	card = quad(false)
	trail_mat = material("clear", Color.WHITE, 1.0, null)
	trail_mat.set_shader_parameter("unlit", 1.0)
	var t := MeshInstance3D.new()
	t.mesh = trail_mesh; t.material_override = trail_mat; t.extra_cull_margin = 100
	add_child(t)
	for i in 10:
		players.append(AudioStreamPlayer.new()); add_child(players[i])
static func quad(lying: bool) -> ArrayMesh: # 1x1 card, facing the viewer or lying on the floor
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
		st.set_uv(Vector2(c[0], c[1]))
		st.set_normal(Vector3.UP if lying else Vector3.BACK)
		st.add_vertex(Vector3(c[0] - 0.5, 0, 0.5 - c[1]) if lying else Vector3(c[0] - 0.5, c[1] - 0.5, 0))
	return st.commit()
static func material(shader: String, color: Color, opacity: float, tex) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("color", Vector4(color.r, color.g, color.b, opacity))
	if tex != null:
		m.set_shader_parameter("map", load("res://assets/textures/%s.png" % tex)); m.set_shader_parameter("textured", true)
	return m
static func floor_card(parent: Node, color: Color, opacity: float, tex, size: float) -> MeshInstance3D:
	if flat_quad == null: flat_quad = quad(true)
	var m := MeshInstance3D.new()
	m.mesh = flat_quad
	m.material_override = material("clear", color, opacity, tex)
	m.material_override.set_shader_parameter("unlit", 1.0); m.material_override.set_shader_parameter("pull", 0.997)
	m.scale = Vector3.ONE * size
	parent.add_child(m)
	return m

func add(pic: String, at: Vector3, o := {}) -> void:
	var color: Color = o.get("color", Color.WHITE)
	var k := pic + color.to_html()
	if not cards.has(k):
		cards[k] = material("double", color, 1.0, "fx_" + pic)
		cards[k].set_shader_parameter("unlit", 1.0); cards[k].set_shader_parameter("cut", 0.5)
	var m: MeshInstance3D
	if spare.is_empty():
		m = MeshInstance3D.new(); m.mesh = card; add_child(m)
	else: m = spare.pop_back()
	m.material_override = cards[k]; m.visible = true; m.position = at
	var p := {"m": m, "t": 0.0, "life": 0.4, "v": Vector3.ZERO, "g": 0.0, "s0": 0.3, "s1": 0.3, "spin": 0.0, "roll": randf() * 6}
	p.merge(o, true)
	list.append(p)
func hit(at: Vector3, big := 1.0) -> void:
	add("star", at, {"life": 0.1, "s0": 0.95 * big, "s1": 0.5 * big, "roll": 0.3})
	for i in ceili(9 * big):
		var a := randf() * TAU
		var s := 2 + randf() * 3
		add("spark", at, {"life": 0.35 + randf() * 0.3, "v": Vector3(cos(a) * s, 1 + randf() * 3.5, sin(a) * s), "g": 11.0, "s0": 0.26, "s1": 0.06, "spin": 9.0})
func dust(at: Vector3, count := 3, size := 0.22, spd := 0.8) -> void:
	for i in count:
		var a := (float(i) / count) * TAU + randf()
		add("puff", at + Vector3(0, 0.08, 0), {"life": 0.35 + randf() * 0.2, "v": Vector3(cos(a) * spd, 0.35, sin(a) * spd), "s0": size * 0.6, "s1": size * 1.3, "color": Color("f2e6cf")})
func poof(at: Vector3) -> void:
	for i in 12:
		var a := (i / 12.0) * TAU
		var s := 0.7 + randf() * 0.9
		add("puff", at + Vector3(0, 0.2, 0), {"life": 0.5 + randf() * 0.4, "v": Vector3(cos(a) * s, 0.4 + randf() * 1.4, sin(a) * s), "s0": 0.65, "s1": 0.2, "spin": 1.0})
	for i in 5: add("spark", at, {"life": 0.8, "v": Vector3((randf() - 0.5) * 2.4, 2.6 + randf(), (randf() - 0.5) * 2.4), "g": 5.0, "s0": 0.24, "s1": 0.1, "spin": 6.0})
func bolt(from: Vector3, to: Vector3, color: Color, landed: Callable, pic := "glow", takes := 0.2) -> void:
	bolts.append({"from": from, "to": to, "t": 0.0, "color": color, "landed": landed, "pic": pic, "takes": takes})
func update(dt: float) -> void:
	for b in bolts.duplicate():
		b.t += dt / b.takes
		var p: Vector3 = b.from.lerp(b.to, minf(1, b.t))
		if b.pic == "heart": add("heart", p + Vector3(0, sin(b.t * PI * 3) * 0.12, 0), {"life": 0.05, "s0": 0.5, "s1": 0.5, "roll": 0.0}); add("spark", p, {"life": 0.35, "s0": 0.16, "s1": 0.04, "spin": 8.0})
		else: add("glow", p, {"life": 0.12, "s0": 0.75, "s1": 0.3, "color": b.color}); add("glow", p, {"life": 0.35, "s0": 0.3, "s1": 0.05, "color": b.color, "spin": 8.0})
		if b.t >= 1:
			bolts.erase(b); b.landed.call()
	var alive: Array[Dictionary] = []
	for p in list:
		p.t += dt
		var k: float = p.t / p.life
		if k >= 1:
			p.m.visible = false; spare.append(p.m); continue
		p.v.y -= p.g * dt; p.m.position += p.v * dt; p.roll += p.spin * dt
		p.m.basis = (camera.basis.orthonormalized() * Basis(Vector3.BACK, p.roll)).scaled(Vector3.ONE * (p.s0 + (p.s1 - p.s0) * k))
		alive.append(p)
	list = alive
func clear() -> void:
	for p in list: p.m.visible = false; spare.append(p.m)
	list.clear(); bolts.clear(); points.clear(); draw_trail(0)

func trail(a: Vector3, b: Vector3) -> void:
	points.append({"a": a, "b": b, "age": 0.0})
	if points.size() > 40: points.pop_front()
func draw_trail(dt: float) -> void:
	for p in points: p.age += dt
	points = points.filter(func(p): return p.age < TRAIL_LIFE)
	trail_mesh.clear_surfaces()
	if points.size() < 2: return
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p in points:
		trail_mesh.surface_set_color(Color(0.45, 0.8, 1, 0)); trail_mesh.surface_add_vertex(p.a)
		trail_mesh.surface_set_color(Color(1, 1, 1, (1 - p.age / TRAIL_LIFE) * 0.95)); trail_mesh.surface_add_vertex(p.b)
	trail_mesh.surface_end()

func sfx(sound: String) -> void:
	if not sound_on: return
	if not sounds.has(sound):
		var path := "res://assets/sounds/%s.wav" % sound
		sounds[sound] = load(path) if ResourceLoader.exists(path) else null
	if sounds[sound] == null: return
	players[next_player].stream = sounds[sound]; players[next_player].play()
	next_player = (next_player + 1) % players.size()
