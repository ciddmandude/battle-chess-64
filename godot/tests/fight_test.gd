# All 36 pairings played in full and compared with recordings of the approved fights.
extends SceneTree
var ran := false
func _process(_d: float) -> bool:
	if ran: return true # an error stopped the last frame
	ran = true
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fights.json"))
	var b := Battle.new()
	root.add_child(b)
	b.fx.sound_on = false
	var cast := {}
	var worst := 0.0
	var who := ""
	var bad := 0
	for pair in want:
		var k: PackedStringArray = pair.split(" ")
		for q in [k[0] + " blue", k[1] + " red"]:
			if not cast.has(q): cast[q] = b.make(q.split(" ")[0], q.split(" ")[1])
		var a: Actor = cast[k[0] + " blue"]
		var v: Actor = cast[k[1] + " red"]
		var at := Vector3(0.85, 0, 0.85)
		b.stop(); b.stage(a, v, at, Vector3.RIGHT); b.fresh(a); b.fresh(v)
		a.position = at - Vector3(3.4, 0, 0); a.rotation.y = PI / 2; v.position = at; v.rotation.y = 0
		b.run(func(r): await b.duel(r, at))
		var i := 0
		var off := 0.0
		var names := 0
		while b.running() and i < 900:
			b.step(1 / 30.0, [a, v])
			if i % 6 == 0 and i / 6 < want[pair].rec.size():
				var w: Array = want[pair].rec[i / 6]
				if w[0] != a.clip_name or w[1] != v.clip_name: names += 1
				off = maxf(off, b.chest(a).distance_to(Vector3(w[2], w[3], w[4])))
				if v.visible: off = maxf(off, b.chest(v).distance_to(Vector3(w[5], w[6], w[7])))
				if b.shot != null and i > 60: off = maxf(off, b.camera.position.distance_to(Vector3(w[8], w[9], w[10])))
			i += 1
		if off > worst: worst = off; who = pair
		if off > 0.02 or names or i != want[pair].steps:
			bad += 1; print("FAIL %s: off by %.3f, %d wrong clips, %d steps for %d" % [pair, off, names, i, want[pair].steps])
		b.reveal(a, false); b.reveal(v, false)
	print("%d fights checked, %d differ, worst %.4f (%s)" % [want.size(), bad, worst, who])
	quit(bad)
	return true
