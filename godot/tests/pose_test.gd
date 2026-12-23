# Every clip of every piece, compared joint by joint with recordings from the original.
extends SceneTree
var ran := false
func _process(_d: float) -> bool:
	if ran: return true
	ran = true
	var teams: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/teams.json"))
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/poses.json"))
	var count := 0
	var worst := 0.0
	var who := ""
	var bad := 0
	for kind in want:
		var a := Actor.new()
		root.add_child(a)
		a.setup(kind, "blue", teams)
		for c in want[kind]:
			a.play(c, 0); a.stride = 0.8
			var clip_worst := 0.0
			for s in want[kind][c]:
				a.apply(a.eval(s.t, 1))
				if kind == "rook" and not a.head.rotation.is_zero_approx(): bad += 1; print("FAIL rook's head turns in ", c)
				for j in s.o:
					if kind == "rook" and (a.n[j] == a.head or a.head.is_ancestor_of(a.n[j])): continue # recorded before its head was fixed in place
					var v: Array = s.o[j]
					var e := maxf(a.n[j].global_position.distance_to(Vector3(v[0], v[1], v[2])), (a.n[j].global_transform * Vector3(0.1, 0.2, 0.3)).distance_to(Vector3(v[3], v[4], v[5])))
					count += 1
					clip_worst = maxf(clip_worst, e)
			if clip_worst > worst: worst = clip_worst; who = kind + " " + c
			if clip_worst > 0.002: bad += 1; print("FAIL %s %s off by %.3f" % [kind, c, clip_worst])
	print("%d joint positions checked, %d clips off, worst %.5f (%s)" % [count, bad, worst, who])
	quit(bad)
	return true
