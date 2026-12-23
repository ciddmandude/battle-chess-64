# The extra moves. Measures how far apart the two stand when each blow lands (with "ranges", writes them to data/ranges.json),
# and looks for feet or bodies under the floor, sliding feet and jumps between poses.
extends SceneTree
var ran := false
func points(a: Actor, all := false) -> PackedVector3Array: # every triangle of a piece, weapon left out
	var out := PackedVector3Array()
	for m in a.find_children("*", "MeshInstance3D", true, false):
		if not all and a.weapon and a.weapon.is_ancestor_of(m): continue
		if not m.is_visible_in_tree(): continue
		var g: Transform3D = m.global_transform
		for v in m.mesh.get_faces(): out.append(g * v)
	return out
func gap(tris: PackedVector3Array, from: PackedVector3Array) -> float:
	var best := INF
	for i in range(0, tris.size(), 3):
		for p in from:
			best = minf(best, near(p, tris[i], tris[i + 1], tris[i + 2]))
	return best
func near(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var n := (b - a).cross(c - a)
	if n.length_squared() > 1e-12:
		n = n.normalized()
		var q := p - n * n.dot(p - a)
		if (b - a).cross(q - a).dot(n) >= 0 and (c - b).cross(q - b).dot(n) >= 0 and (a - c).cross(q - c).dot(n) >= 0: return p.distance_to(q)
	var d := INF
	for e in [[a, b], [b, c], [c, a]]: d = minf(d, p.distance_to(Geometry3D.get_closest_point_to_segment(p, e[0], e[1])))
	return d
func _process(_d: float) -> bool:
	if ran: return true
	ran = true
	var b := Battle.new(); root.add_child(b); b.fx.sound_on = false
	var kinds := ["pawn", "knight", "bishop", "rook", "queen", "king"]
	var write := "ranges" in OS.get_cmdline_user_args()
	var bad := 0
	var faults := []
	for k in kinds:
		var a := b.make(k, "blue"); b.reveal(a, true); a.on_event = func(_p, _e): pass
		for at in Moves.ATTACKS[k]:
			var clip: Dictionary = a.clips[at]
			var when := 0.0
			for e in clip.events: if e[1] == "contact": when = e[0]
			var line := "%s %s:" % [k, at]
			for v in kinds:
				var B := b.make(v, "red"); b.reveal(B, true)
				B.play("cower", 0); B.update(0.4); B.rotation.y = PI # faces the attacker, who looks along +z
				var r := 0.0
				if when == 0: r = {"hex": 2.2, "kiss": 1.9}[at] + (B.info.radius - 0.34) * 1.0
				elif at == "crush": r = 1.35
				else:
					a.play(at, 0); a.apply(a.eval(when, 1))
					var tris := points(B)
					var from := PackedVector3Array()
					for q in Battle.STRIKE[at][1]: from.append(a.n[Battle.STRIKE[at][0]].global_transform * q)
					if at == "clap": r = from[0].z + 0.04 # the victim stands between the fists
					else: # come closer until it touches
						r = 2.6
						while r > 0.75:
							var moved := PackedVector3Array()
							for q in from: moved.append(q - Vector3(0, 0, r))
							if gap(tris, moved) < 0.05: break
							r -= 0.02
				var name := "%s %s %s" % [k, at, v]
				if write: b.ranges[name] = snappedf(r, 0.01)
				elif not b.ranges.has(name) or absf(b.ranges[name] - r) > 0.021: bad += 1; print("FAIL %s stands at %s, should be %.2f" % [name, b.ranges.get(name), r])
				line += " %s %.2f" % [v, r]
				if r <= 0.77: bad += 1; print("FAIL %s never touches" % name)
				b.remove_child(B); B.free()
			if when > 0:
				a.play(at, 0); a.apply(a.eval(when, 1))
				line += "   strikes at %s" % (a.n[Battle.STRIKE[at][0]].global_transform * Battle.STRIKE[at][1][0]).snappedf(0.01)
			print(line)
		# the motion itself; the approved fall, "knock", sets how far limbs may dip into the floor
		var dip := 0.0
		for c in ["knock"] + Moves.ATTACKS[k].keys() + [Moves.WINS[k][0]] + Moves.DEATHS.keys():
			a.play("idle", 0); a.update(1 / 60.0); a.play(c, 0)
			var low := 0.0
			var low_t := 0.0
			var slide := 0.0
			var slide_t := 0.0
			var jump := 0.0
			var jump_t := 0.0
			var feet := [a.n.FootL, a.n.FootR] if a.n.has("FootL") else []
			var rest := 0.15 if k == "knight" else 0.012
			var last := []
			var head := Vector3.ZERO
			for i in int(a.clips[c].dur * 60) - 1:
				a.update(1 / 60.0)
				if a.clip_name != c: break
				var y := INF
				if i % 2 == 0:
					for p in points(a, false): y = minf(y, p.y)
					if y < low: low = y; low_t = a.t
				var now := feet.map(func(f): return f.global_position)
				if not last.is_empty():
					for j in now.size():
						if now[j].y < rest and last[j].y < rest:
							var s := Vector2(now[j].x - last[j].x, now[j].z - last[j].z).length() * 60
							if s > slide: slide = s; slide_t = a.t
					var h: float = a.head.global_position.distance_to(head) * 60
					if h > jump: jump = h; jump_t = a.t
				last = now; head = a.head.global_position
			if c == "knock": dip = low; continue
			var note := ""
			if low < (dip - 0.1 if c in Moves.DEATHS else -0.07): note += " | %.2f under the floor at %.2f" % [low, low_t]
			if slide > 1.2 and not c in Moves.DEATHS and c != "sweep": note += " | feet slide %.1f at %.2f" % [slide, slide_t]
			if jump > (24 if c in Moves.DEATHS or c == "crush" else 11): note += " | head moves %.1f at %.2f" % [jump, jump_t]
			if note != "": faults.append(k + " " + c + note)
		b.reveal(a, false)
	for f in faults: print("LOOK ", f)
	# every new attack against every piece, played as a whole fight
	var fights := 0
	for k in kinds:
		for at in Moves.ATTACKS[k]:
			for v in kinds:
				var A := b.make(k, "blue")
				var B := b.make(v, "red")
				b.stop(); b.choice = at; b.win = Moves.WINS[k][0]; b.stage(A, B, Vector3.ZERO, Vector3.RIGHT); b.fresh(A); b.fresh(B)
				A.position = Vector3(-3.4, 0, 0); A.rotation.y = PI / 2
				b.run(func(r): await b.duel(r, Vector3.ZERO))
				var seen := {}
				var i := 0
				while b.running() and i < 900:
					b.step(1 / 30.0, [A, B]); seen[A.clip_name] = 1; seen[B.clip_name] = 1; i += 1
				fights += 1
				var want := [at, A.attacks[at].death, Moves.WINS[k][0]]
				if i >= 900 or B.visible or not A.visible or not want.all(func(c): return seen.has(c)) or A.position.length() > 0.02:
					bad += 1; print("FAIL %s %s %s: %d steps, loser gone %s, clips %s" % [k, at, v, i, not B.visible, seen.keys()])
				b.stop(); b.stage(null, null, Vector3.ZERO, Vector3.RIGHT)
				for p in [A, B]: p.get_meta("shadow").free(); p.free()
	print("%d whole fights played" % fights)
	if write:
		var out := []
		for n in b.ranges: out.append(' "%s": %s' % [n, String.num(b.ranges[n], 2)])
		FileAccess.open("res://data/ranges.json", FileAccess.WRITE).store_string("{\n" + ",\n".join(out) + "\n}")
	print("%d faults, %d moves to look at" % [bad, faults.size()])
	quit(bad)
	return true
