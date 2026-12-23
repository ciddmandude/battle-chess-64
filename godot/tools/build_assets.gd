# Turns the exported data in data/raw into Godot scenes: pieces/*.tscn and stage.tscn.
# Run: godot --headless --path . --script res://tools/build_assets.gd
extends SceneTree

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://pieces/meshes")
	for kind in ["pawn", "knight", "bishop", "rook", "queen", "king"]:
		for team in ["blue", "red"]:
			build("%s_%s" % [kind, team], kind, "res://pieces/%s_%s.tscn" % [kind, team])
	build("stage", "stage", "res://stage.tscn")
	quit()

func read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func build(file: String, mesh_name: String, out: String) -> void:
	var d := read("res://data/raw/%s.json" % file)
	var meshes: Array = []
	for i in d.meshes.size():
		var path := "res://pieces/meshes/%s_%02d.res" % [mesh_name, i]
		var m := make_mesh(d.meshes[i])
		ResourceSaver.save(m, path)
		m.take_over_path(path)
		meshes.append(m)
	var mats: Array = d.mats.map(make_material)
	var root := make_node(d.tree, meshes, mats)
	root.name = file.to_pascal_case()
	own(root, root)
	var scene := PackedScene.new()
	scene.pack(root)
	print(out, " ", error_string(ResourceSaver.save(scene, out)), " meshes ", meshes.size(), " materials ", mats.size())
	root.free()

func own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		own(c, root)

func make_mesh(g: Dictionary) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in range(0, g.p.size(), 3):
		p.append(Vector3(g.p[i], g.p[i + 1], g.p[i + 2]))
		n.append(Vector3(g.n[i], g.n[i + 1], g.n[i + 2]))
	for i in range(0, g.u.size(), 2):
		u.append(Vector2(g.u[i], g.u[i + 1]))
	for i in range(0, g.i.size(), 3): # Godot winds front faces the other way
		idx.append_array([int(g.i[i]), int(g.i[i + 2]), int(g.i[i + 1])])
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func make_material(d: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var kind := "solid"
	if d.sky: kind = "sky"
	elif d.transparent: kind = "clear"
	elif d.double: kind = "double"
	elif d.repeat: kind = "solid_repeat"
	m.shader = load("res://shaders/%s.gdshader" % kind)
	var c := Color(d.color)
	m.set_shader_parameter("color", Vector4(c.r, c.g, c.b, d.opacity))
	m.set_shader_parameter("unlit", d.unlit)
	m.set_shader_parameter("cut", d.cut)
	if d.map != null:
		m.set_shader_parameter("map", load("res://assets/textures/%s.png" % d.map))
		m.set_shader_parameter("textured", true)
	if d.sky:
		m.set_shader_parameter("fog_range", Vector2(900, 999))
		m.render_priority = -10
	return m

func make_node(d: Dictionary, meshes: Array, mats: Array) -> Node3D:
	var n: Node3D
	if d.has("mesh"):
		n = MeshInstance3D.new()
		n.mesh = meshes[int(d.mesh)]
		n.material_override = mats[int(d.mat)]
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		n = Node3D.new()
	n.name = d.name
	n.visible = not d.has("hidden")
	n.transform = Transform3D(Basis(Quaternion(d.quat[0], d.quat[1], d.quat[2], d.quat[3]).normalized()) * Basis.from_scale(Vector3(d.scale[0], d.scale[1], d.scale[2])), Vector3(d.pos[0], d.pos[1], d.pos[2]))
	for k in d.kids:
		n.add_child(make_node(k, meshes, mats))
	return n
