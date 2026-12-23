class_name Loops
# Looped moves, written as formulas. p runs 0..1 over the loop, t is seconds. Channels left out keep the base pose.

static func pose(a: Actor, clip: String, p: float, t: float) -> Dictionary:
	match clip:
		"idle": return idle(a.kind, p)
		"walk": return walk(a.kind, p, a.stride)
		"guard":
			var g: Dictionary = Actor.library[a.kind].poses.ready.duplicate()
			g.squash = Vector3(1 + sin(p * 6.283) * 0.012, 0, 0)
			return g
		"cower": # shivers
			var s: Dictionary = Actor.library[a.kind].poses.scared.duplicate()
			var c := "chestR" if a.kind == "knight" else "bodyR"
			s[c] += Vector3(0, 0, sin(t * 55) * 2)
			return s
		"surrendered": # waves the white flag
			var w := sin(p * TAU * 2)
			var s := sin(p * TAU)
			return {"squash": Vector3(0.88 + s * 0.008, 0, 0), "bodyR": Vector3(12, 0, 0), "headR": Vector3(16 + s * 3, s * 7, 0), "handR": Vector3(-0.46 + w * 0.06, 0.92, 0.3),
				"handL": Vector3(0.34, 0.3, 0.3), "grip": Vector3(w * 0.55, 1, 0.1)}
	return {}

static func bump(p: float, at: float, width: float) -> float: # one smooth rise and fall
	var q := maxf(0, 1 - absf(p - at) / width)
	return q * q * (3 - 2 * q)
static func idle(kind: String, p: float) -> Dictionary:
	var w := sin(p * TAU)
	var c := cos(p * TAU * 2)
	var b := sin(p * TAU * 2)
	match kind:
		"pawn":
			return {"body": Vector3(w * 0.015, c * 0.01, 0), "bodyR": Vector3(0, w * 5, w * 3), "headR": Vector3(c * 2, w * 14, -w * 4),
				"handR": Vector3(-0.36, 0.42 + c * 0.01, 0.2), "handL": Vector3(0.36, 0.36 + c * 0.02, 0.14)}
		"knight": # an impatient toss of the head once per loop
			var toss := bump(p, 0.7, 0.11) * (sin((p - 0.7) * 60) * 0.35 + 1)
			return {"hips": Vector3(w * 0.012, -0.018 + b * 0.012, 0), "chestR": Vector3(3 - b * 1.6, -6 + w * 2, 0), "headR": Vector3(b * 1.5 - toss * 20, 14 - toss * 10, toss * 9),
				"handR": Vector3(-0.45, 0.04 + b * 0.012, 0.2), "blade": Vector3(-0.3 + w * 0.03, 0.9, 0.22 + b * 0.03), "handL": Vector3(0.42, 0.08 + b * 0.014, 0.24)}
		"bishop": # hovers, nods off, catches himself
			var nod := bump(p, 0.72, 0.13)
			return {"root": Vector3(0, 0.05 + c * 0.025, 0), "bodyR": Vector3(nod * 4, w * 3, w * 1.5), "headR": Vector3(nod * 20, w * 6, 0),
				"handR": Vector3(-0.44, 0.62 + c * 0.012, 0.18), "handL": Vector3(0.36, 0.52 + c * 0.015, 0.26)}
		"rook": # sways a little, like a lookout; the head stays put
			var look := clampf(w * 1.7, -1, 1)
			return {"squash": Vector3(1 + c * 0.012, 0, 0), "bodyR": Vector3(0, look * 4, 0),
				"handR": Vector3(-0.62, 0.42 + c * 0.02, 0.16), "handL": Vector3(0.62, 0.42 + c * 0.02, 0.16)}
		"queen": # hand on hip, weight shifts, a flick of the head
			var f := bump(p, 0.66, 0.1)
			return {"body": Vector3(w * 0.02, 0, 0), "bodyR": Vector3(0, -8, w * 2.5), "headR": Vector3(-4 - f * 8, 12 + f * 22, -w * 4 + f * 8),
				"handR": Vector3(-0.25, 0.52, 0.14), "handL": Vector3(0.42, 0.56 + c * 0.015 + f * 0.2, 0.14 + f * 0.06), "squash": Vector3(1 + c * 0.006, 0, 0)}
		"king": # breathes with the whole belly, then pats it
			var pat := sin(((p - 0.55) / 0.3) * PI) if p > 0.55 and p < 0.85 else 0.0
			var tap := pat * absf(sin(p * TAU * 7))
			return {"squash": Vector3(1 - b * 0.014, 0, 0), "bodyR": Vector3(-2 - pat * 3, 4, b * 0.8), "headR": Vector3(pat * 8, 4 + w * 9, 0),
				"handR": Vector3(-0.56, 0.5 + b * 0.012, 0.18), "handL": Vector3(0.54 - pat * 0.36, 0.46 + pat * 0.03, 0.18 + pat * 0.28 + tap * 0.1)}
	return {}

static func walk(kind: String, p: float, k: float) -> Dictionary:
	var w := sin(p * TAU)
	var c := cos(p * TAU)
	match kind:
		"knight":
			var l := march(p, k)
			var r := march(p + 0.5, k)
			var c2 := cos(p * TAU * 2)
			return {"hips": Vector3(w * 0.03, -0.035 - c2 * 0.026, 0.02), "hipsR": Vector3(4, -c * 9, w * 3), "chestR": Vector3(3, c * 15, -w * 3),
				"headR": Vector3(-5 + cos(p * TAU * 2 + 0.6) * 3.5, -c * 6, 0), "footL": Vector3(0.15, l.y, l.x), "footR": Vector3(-0.15, r.y, r.x), "toeL": Vector3(l.z, 4, 0), "toeR": Vector3(r.z, -4, 0),
				"handR": Vector3(-0.44, 0.04 + 0.02 * c2, 0.16 + c * 0.12), "blade": Vector3(-0.32, 0.9, 0.12 + c * 0.16), "handL": Vector3(0.42, 0.08, 0.18 - c * 0.12), "shield": Vector3(0.7, 0, 1)}
		"bishop": # glides
			return {"root": Vector3(w * 0.03, 0.09 + c * 0.03, 0), "bodyR": Vector3(11, w * 4, -w * 4), "headR": Vector3(-8, -w * 4, w * 3),
				"handR": Vector3(-0.4, 0.64 + c * 0.02, 0.12), "grip": Vector3(-0.08, 1, 0.24 + w * 0.05), "handL": Vector3(0.34, 0.5, 0.06)}
		"pawn": return waddle(p, k, 0.13, 0.09, 8, 0.16, 0.05, 0.03, 9, {"handL": Vector3(0.38, 0.36, 0.1 - c * 0.12)})
		"rook": return waddle(p, k, 0.18, 0.15, 9, 0.22, 0.07, 0.05, 10, {"handR": Vector3(-0.62, 0.42, 0.14 + c * 0.2), "handL": Vector3(0.62, 0.42, 0.14 - c * 0.2)})
		"queen": return waddle(p, k, 0.18, 0.07, 3, 0.1, 0.045, 0.025, 13, {"handR": Vector3(-0.4, 0.56, 0.08 + c * 0.16), "handL": Vector3(0.4, 0.56, 0.08 - c * 0.16), "headR": Vector3(-6, c * 9, 0)})
		"king": return waddle(p, k, 0.16, 0.1, 8, 0.19, 0.06, 0.04, 8, {"handR": Vector3(-0.56, 0.5, 0.14 + c * 0.1), "handL": Vector3(0.56, 0.46, 0.12 - c * 0.18)})
	return {}
static func march(q: float, k: float) -> Vector3: # knight's foot: x forward, y up, z toe angle
	q -= floorf(q)
	if q < 0.5: return Vector3((0.2 - q * 0.8) * k, 0, -14 * (1 - q / 0.08) if q < 0.08 else ((q - 0.4) * 260 if q > 0.4 else 0.0))
	var u := (q - 0.5) * 2
	return Vector3((-0.2 + 0.4 * u * u * (3 - 2 * u)) * k, 0.13 * sin(u * PI), 26 * (1 - u) * (1 - u) - 18 * u * u)
static func step(q: float, k: float, stride: float, lift: float) -> Vector2: # x forward, y up
	q -= floorf(q)
	var u := (q - 0.5) * 2
	return Vector2((stride - q * 4 * stride) * k, 0) if q < 0.5 else Vector2((-stride + 2 * stride * u * u * (3 - 2 * u)) * k, lift * sin(u * PI))
# rolling two-footed walk; covers 4 * stride per loop
static func waddle(p: float, k: float, stride: float, lift: float, roll: float, width: float, sway: float, bob: float, twist: float, arms: Dictionary) -> Dictionary:
	var w := sin(p * TAU)
	var c := cos(p * TAU)
	var l := step(p, k, stride, lift)
	var r := step(p + 0.5, k, stride, lift)
	var out := {"body": Vector3(w * sway, absf(c) * bob, 0), "bodyR": Vector3(4, -c * twist, -w * roll), "headR": Vector3(0, c * twist * 0.7, w * roll * 0.6),
		"footL": Vector3(width, l.y, l.x + 0.03), "footR": Vector3(-width, r.y, r.x + 0.03), "toeL": Vector3(-l.y * 200, 8, 0), "toeR": Vector3(-r.y * 200, -8, 0)}
	out.merge(arms, true)
	return out
