class_name Moves
# Extra moves for variety, in the same form as data/<kind>.json: keys are poses at a time, 0 = the base pose, stop = come to rest.
# The game deals them out together with the originals (Game.deal); the move tester (demo.tscn) shows each one.

const ALL_ZERO := {"root": 0, "tumble": 0, "squash": 0, "bodyR": 0, "headR": 0, "handR": 0, "handL": 0, "footL": 0, "footR": 0, "toeL": 0, "toeR": 0}
const FEET := {"footL": 0, "footR": 0, "toeL": 0, "toeR": 0}
# death: what the victim plays. mood: the attacker's face
const ATTACKS := {
	"pawn": {
		"headbutt": {"label": "Headbutt", "death": "skid", "freeze": 0.12, "shake": 0.16, "sfx": "bonk"},
		"sweep": {"label": "Leg sweep", "death": "trip", "freeze": 0.09, "shake": 0.1, "sfx": "hit"}},
	"knight": {
		"thrust": {"label": "Lunge", "death": "skid", "freeze": 0.13, "shake": 0.16, "sfx": "hit"},
		"kick": {"label": "Mule kick", "death": "cannon", "freeze": 0.16, "shake": 0.26, "sfx": "hit"}},
	"bishop": {
		"whack": {"label": "Staff swing", "death": "cannon", "freeze": 0.14, "shake": 0.2, "sfx": "hit"},
		"hex": {"label": "Shrinking spell", "death": "shrink", "freeze": 0.06, "shake": 0.06, "sfx": "zap"}},
	"rook": {
		"clap": {"label": "Clap", "death": "squeeze", "freeze": 0.12, "shake": 0.16, "sfx": "slam"},
		"crush": {"label": "Belly flop", "death": "flat", "freeze": 0.05, "shake": 0.2, "sfx": "bonk"}},
	"queen": {
		"slap": {"label": "Double slap", "death": "dizzy", "freeze": 0.08, "shake": 0.08, "sfx": "hit"},
		"kiss": {"label": "Blown kiss", "death": "swoon", "freeze": 0.04, "shake": 0.0, "sfx": "twinkle", "mood": "open"}},
	"king": {
		"belly": {"label": "Belly bump", "death": "cannon", "freeze": 0.14, "shake": 0.2, "sfx": "bonk"},
		"golf": {"label": "Golf swing", "death": "launch", "freeze": 0.16, "shake": 0.22, "sfx": "hit"}}}
const WINS := {"pawn": ["cheer", "Spear pump"], "knight": ["salute", "Salute and bow"], "bishop": ["bless", "Staff twirl"], "rook": ["flex", "Muscles"], "queen": ["wave", "Royal wave"], "king": ["jig", "Little dance"]}
const DEATHS := {"skid": "Skids back", "trip": "Tripped", "cannon": "Sent flying", "shrink": "Shrunk", "squeeze": "Squeezed", "dizzy": "Dizzy", "swoon": "Swoons"}

static func add(kind: String, d: Dictionary) -> void: # called once, while a piece's data is loaded
	d.attacks.merge(ATTACKS[kind])
	d.clips.merge(deaths(d))
	d.clips.merge({"pawn": pawn, "knight": knight, "bishop": bishop, "rook": rook, "queen": queen, "king": king}[kind].call())
static func fighting(a: Actor) -> Array: # the attacks that take a piece; a stagger takes nobody
	return a.attacks.keys().filter(func(n): return a.attacks[n].death != "stagger")
static func wins(kind: String) -> Array: return ["victory", WINS[kind][0]]
static func key(t: float, a := {}, b := {}, stop := false) -> Dictionary:
	var k := {"t": t}
	if stop: k.stop = 1
	k.merge(a, true); k.merge(b, true)
	return k
static func rest(t: float, a := {}, b := {}) -> Dictionary: return key(t, a, b, true)

# ---------------- being beaten: the same for every piece, built from its own flailing, lying and scared poses ----------------
static func only_limbs(k: Dictionary) -> Dictionary:
	var o := k.duplicate()
	for c in ["t", "stop", "root", "tumble", "size", "squash"]: o.erase(c)
	return o
static func deaths(d: Dictionary) -> Dictionary:
	var knock: Array = d.clips.knock.keys
	var S := only_limbs(knock[0]) # flailing
	var L := only_limbs(knock[3]) # lying
	var C: Dictionary = d.poses.scared.duplicate()
	var low: float = knock[5].root[1] # how far the middle sinks when lying
	var m: float = d.rig.mid
	# topples onto its back from standing at z, starting at time t; y0 is how far it has already turned
	var fall := func(t: float, z: float, spun := 0.0) -> Array: return [
		rest(t, {"root": [0, 0, z], "tumble": [-360, spun, 0], "squash": [1.04]}),
		key(t + 0.17, {"root": [0, 0.02, z - m * 0.42], "tumble": [-394, spun, 0]}),
		rest(t + 0.32, L, {"root": [0, low - 0.05, z - m * 0.95], "tumble": [-450, spun, 0], "squash": [0.76]}),
		key(t + 0.45, S, {"root": [0, low + 0.24, z - m * 1.05], "squash": [1.06]}),
		rest(t + 0.58, L, {"root": [0, low, z - m * 1.12], "tumble": [-450, spun, 0], "squash": [0.92]}),
		rest(t + 0.68, {"squash": [1]})]
	var start := func(q: float) -> Dictionary: return key(0, S, {"root": [0, 0, 0], "tumble": [-360, 0, 0], "size": [1], "squash": [q]})
	return {
		# slides back on its heels, teeters, nearly saves itself, falls
		"skid": {"dur": 2.55, "events": [[0.12, "skid"], [0.22, "skid"], [0.32, "skid"], [0.44, "skid"], [1.3, "thud"], [1.56, "land"], [2.2, "poof"]], "keys": [
			start.call(0.78),
			key(0.1, {"squash": [1.1], "root": [0, 0.05, -0.32], "tumble": [-377, 0, 4]}),
			key(0.3, {"squash": [1], "root": [0, 0.03, -0.95], "tumble": [-374, 0, -3]}),
			rest(0.54, {"root": [0, 0, -1.22], "tumble": [-352, 0, 0], "squash": [0.95]}),
			key(0.76, C, {"root": [0, 0.01, -1.22], "tumble": [-366, 0, 3], "squash": [1.03]})] + fall.call(0.98, -1.22)},
		# feet swept away: hangs in the air for a moment, then drops flat
		"trip": {"dur": 2.0, "events": [[0.06, "hop"], [0.68, "thud"], [0.94, "land"], [1.65, "poof"]], "keys": [
			start.call(0.9),
			key(0.14, {"root": [0, 0.26, 0.05], "tumble": [-405, 0, 8], "squash": [1.05]}),
			rest(0.32, {"root": [0, 0.52, -0.05], "tumble": [-452, 0, 0], "squash": [1.02]}),
			rest(0.48, C, {"root": [0, 0.5, -0.05], "tumble": [-450, 0, 0], "squash": [1]}),
			rest(0.68, L, {"root": [0, low - 0.05, -0.1], "tumble": [-450, 0, 0], "squash": [0.72]}),
			key(0.81, S, {"root": [0, low + 0.22, -0.18], "squash": [1.08]}),
			rest(0.94, L, {"root": [0, low, -0.24], "tumble": [-450, 0, 0], "squash": [0.92]}),
			rest(1.04, {"squash": [1]})]},
		# shot away low and fast, skipping over the floor like a stone
		"cannon": {"dur": 1.6, "events": [[0.04, "whoosh"], [0.4, "land"], [0.68, "land"], [0.92, "thud"], [1.3, "poof"]], "keys": [
			start.call(0.68),
			key(0.07, {"root": [0, 0.3, -0.45], "tumble": [-405, 0, 6], "squash": [1.25]}),
			key(0.22, {"root": [0, 0.55, -1.7], "tumble": [-560, 0, 10], "squash": [1.12]}),
			key(0.4, {"root": [0, low + 0.2, -3.0], "tumble": [-800, 0, -6], "squash": [0.85]}),
			key(0.54, {"root": [0, 0.3, -3.9], "tumble": [-980, 0, -8], "squash": [1.08]}),
			key(0.68, {"root": [0, low + 0.18, -4.6], "tumble": [-1130, 0, 5], "squash": [0.88]}),
			key(0.8, S, {"root": [0, 0.02, -5.05], "tumble": [-1180, 0, 0], "squash": [1.05]}),
			rest(0.92, L, {"root": [0, low, -5.35], "tumble": [-1170, 0, 0], "squash": [0.8]}),
			rest(1.04, {"root": [0, low, -5.45], "squash": [1]})]},
		# gets smaller in three wobbly steps, hops about in a panic, and is gone
		"shrink": {"dur": 2.3, "events": [[0.02, "shrink"], [0.42, "shrink"], [0.8, "shrink"], [1.3, "hop"], [1.52, "hop"], [1.74, "hop"], [1.98, "poof"]], "keys": [
			start.call(0.8),
			rest(0.14, {"size": [0.68], "root": [0, -m * 0.32, 0], "squash": [1.2]}),
			rest(0.26, C, {"squash": [0.86]}),
			rest(0.42, {"size": [0.76], "root": [0, -m * 0.24, 0], "squash": [1.05]}),
			rest(0.52, S, {"size": [0.42], "root": [0, -m * 0.58, 0], "squash": [1.25]}),
			rest(0.64, C, {"squash": [0.84]}),
			rest(0.8, {"size": [0.5], "root": [0, -m * 0.5, 0], "squash": [1.05]}),
			rest(0.9, S, {"size": [0.24], "root": [0, -m * 0.76, 0], "squash": [1.25], "tumble": [-360, 0, 0]}),
			rest(1.04, C, {"size": [0.28], "root": [0, -m * 0.72, 0], "squash": [0.85]}),
			rest(1.3, {"root": [0, -m * 0.72, 0], "squash": [0.8], "tumble": [-360, 0, 0]}),
			key(1.41, S, {"root": [0.08, 0.26 - m * 0.72, 0], "squash": [1.15], "tumble": [-360, 110, 0]}),
			rest(1.52, {"root": [0.16, -m * 0.72, 0], "squash": [0.8], "tumble": [-360, 180, 0]}),
			key(1.63, {"root": [0.02, 0.26 - m * 0.72, 0], "squash": [1.15], "tumble": [-360, 290, 0]}),
			rest(1.74, {"root": [-0.12, -m * 0.72, 0], "squash": [0.8], "tumble": [-360, 360, 0]}),
			key(1.86, {"root": [-0.06, 0.32 - m * 0.72, 0], "squash": [1.2]}),
			rest(1.98, {"root": [0, -m * 0.72, 0], "squash": [0.75], "tumble": [-360, 540, 0]})]},
		# pressed tall and thin, springs back like an accordion, falls over
		"squeeze": {"dur": 2.6, "events": [[0.42, "hop"], [1.32, "thud"], [1.58, "land"], [2.25, "poof"]], "keys": [
			start.call(1.3),
			rest(0.06, C, {"squash": [1.65]}),
			rest(0.34, {"squash": [1.58]}),
			rest(0.44, S, {"squash": [0.62]}),
			rest(0.55, {"squash": [1.32]}),
			rest(0.66, {"squash": [0.78], "root": [0, 0, 0], "tumble": [-360, 0, 0]}),
			rest(0.78, {"squash": [1.12], "tumble": [-360, 0, 7]}),
			rest(0.9, C, {"squash": [0.95], "tumble": [-360, 0, -6]})] + fall.call(1.0, 0.0)},
		# one slap tilts it, the next sets it spinning like a top; sways, drops
		"dizzy": {"dur": 3.0, "events": [[0.36, "spin"], [1.82, "thud"], [2.08, "land"], [2.7, "poof"]], "keys": [
			start.call(0.9),
			key(0.1, {"tumble": [-362, 40, -14], "root": [0.05, 0.04, -0.04], "squash": [1.06]}),
			rest(0.3, {"tumble": [-360, 30, -5], "root": [0.04, 0, -0.05], "squash": [0.95]}),
			key(0.42, S, {"tumble": [-360, -110, 10], "root": [-0.04, 0.05, -0.1], "squash": [1.06]}),
			key(0.8, S, {"tumble": [-360, -780, 4], "root": [0, 0.03, -0.2], "squash": [1.05]}),
			rest(1.12, C, {"tumble": [-360, -1080, 0], "root": [0, 0, -0.22], "squash": [0.96]}),
			key(1.26, {"tumble": [-360, -1080, 9], "root": [-0.05, 0.03, -0.22]}),
			key(1.4, {"tumble": [-360, -1080, -9], "root": [0.05, 0.03, -0.22]})] + fall.call(1.5, -0.22, -1080.0)},
		# melts: sways on the spot, sighs, keels over stiff with its feet up
		"swoon": {"dur": 3.0, "events": [[0.02, "hearts"], [0.55, "hearts"], [1.05, "hearts"], [1.82, "thud"], [2.08, "land"], [2.65, "hearts"], [2.7, "poof"]], "keys": [
			start.call(0.86),
			key(0.14, {"root": [0, 0.16, -0.04], "squash": [1.14], "tumble": [-360, 0, 0]}),
			rest(0.3, C, {"root": [0, 0, -0.04], "squash": [0.9]}),
			rest(0.55, {"squash": [1.03], "root": [-0.04, 0.02, -0.04], "tumble": [-360, 0, 7]}),
			rest(0.85, {"squash": [0.98], "root": [0.04, 0.02, -0.04], "tumble": [-360, 0, -7]}),
			rest(1.15, {"squash": [1.03], "root": [-0.04, 0.02, -0.04], "tumble": [-360, 0, 6]}),
			rest(1.35, C, {"squash": [1.1], "tumble": [-360, 0, 0], "root": [0, 0, -0.04]})] + fall.call(1.5, -0.04)}}

# ---------------- pawn ----------------
static func pawn() -> Dictionary: return {
	"headbutt": {"dur": 1.75, "next": "idle", "events": [[0.44, "whoosh"], [0.58, "contact"], [0.74, "land"], [1.26, "hop"], [1.48, "land"]], "keys": [
		rest(0, ALL_ZERO, {"body": 0, "grip": 0}),
		key(0.24, {"root": [0, 0, -0.1], "squash": [0.9], "bodyR": [-8, 0, 0], "headR": [-6, 0, 0], "handR": [-0.4, 0.38, -0.02], "handL": [0.4, 0.36, -0.06], "grip": [-0.25, 1, -0.25]}),
		rest(0.42, {"root": [0, 0, -0.16], "tumble": [0, 0, 0], "squash": [0.8], "bodyR": [-14, 0, 0], "headR": [-8, 0, 0], "handR": [-0.4, 0.36, -0.1], "handL": [0.4, 0.34, -0.12]}, FEET),
		key(0.5, {"root": [0, 0.12, 0.16], "tumble": [26, 0, 0], "squash": [1.12], "bodyR": [8, 0, 0], "headR": [10, 0, 0], "toeL": [35, 8, 0], "toeR": [35, -8, 0]}),
		rest(0.58, {"root": [0, 0.13, 0.5], "tumble": [44, 0, 0], "squash": [1], "bodyR": [10, 0, 0], "headR": [14, 0, 0], "handR": [-0.42, 0.42, -0.14], "handL": [0.42, 0.42, -0.14], "grip": [-0.35, 0.9, -0.5]}),
		rest(0.76, {"root": [0, 0, 0.34], "tumble": [0, 0, 0], "squash": [0.82], "bodyR": [6, 0, 0], "headR": [4, 0, 0], "handR": [-0.38, 0.4, 0.12], "handL": [0.38, 0.38, 0.1], "grip": 0}, FEET),
		key(0.88, {"squash": [1.03], "headR": [2, 24, 6]}),
		key(0.98, {"squash": [1], "headR": [2, -24, -6]}),
		key(1.08, {"headR": [2, 18, 4]}),
		rest(1.2, {"headR": [0, 0, 0], "root": [0, 0, 0.34], "squash": [0.88], "bodyR": [2, 0, 0]}),
		key(1.34, {"root": [0, 0.15, 0.16], "squash": [1.06]}),
		rest(1.48, {"root": [0, 0, 0], "squash": [0.9]}),
		rest(1.66, ALL_ZERO, {"body": 0, "grip": 0})]},
	"sweep": {"dur": 1.6, "next": "idle", "tips": [0.4, 0.86], "trail": [[0.42, 0.72]], "events": [[0.42, "whoosh"], [0.5, "contact"], [0.5, "spin"], [1.12, "hop"]], "keys": [
		rest(0, ALL_ZERO, {"body": 0, "grip": 0}),
		key(0.2, {"tumble": [0, -50, 0], "squash": [0.88], "bodyR": [8, 0, 0], "handR": [-0.36, 0.34, 0.12], "grip": [-0.7, 0.2, 0.6], "handL": [0.36, 0.42, 0.1]}),
		rest(0.4, {"tumble": [0, -88, 0], "squash": [0.76], "bodyR": [12, 0, 0], "headR": [-10, 40, 0], "handR": [-0.36, 0.3, 0.16], "grip": [-0.5, -0.14, 0.85], "handL": [0.38, 0.46, 0.02]}),
		key(0.5, {"tumble": [0, 26, 0], "squash": [0.78], "bodyR": [14, 0, 0], "headR": [-10, 0, 0], "handR": [-0.24, 0.3, 0.28], "grip": [-0.35, -0.08, 0.94], "handL": [0.42, 0.44, -0.08]}),
		key(0.62, {"tumble": [0, 190, 0], "squash": [0.82]}),
		rest(0.84, {"tumble": [0, 360, 0], "squash": [0.8], "bodyR": [12, 0, 0], "headR": [-8, 0, 0], "handR": [-0.3, 0.32, 0.24], "grip": [-0.6, -0.1, 0.8], "handL": [0.4, 0.46, 0.02]}),
		rest(1.06, {"squash": [0.84], "bodyR": [10, 0, 0], "root": [0, 0, 0], "handR": [-0.32, 0.36, 0.22], "grip": [-0.4, 0.5, 0.7]}),
		key(1.2, {"root": [0, 0.12, 0], "squash": [1.08]}),
		rest(1.34, {"root": [0, 0, 0], "squash": [0.93]}),
		rest(1.52, ALL_ZERO, {"tumble": [0, 360, 0], "body": 0, "grip": 0})]},
	"cheer": {"dur": 1.9, "next": "idle", "events": [[0.36, "tap"], [0.68, "tap"], [1.0, "tap"], [1.0, "hop"], [1.32, "land"]], "keys": [
		rest(0, ALL_ZERO, {"grip": 0}),
		rest(0.2, {"squash": [0.9], "handR": [-0.3, 0.42, 0.24], "handL": [0.36, 0.4, 0.1], "headR": [4, 0, 0], "bodyR": [4, 0, 0]}),
		rest(0.36, {"squash": [1.06], "handR": [-0.32, 0.78, 0.12], "grip": [0, 1, 0.1], "handL": [0.4, 0.44, 0.04], "headR": [-14, 8, 0], "bodyR": [-6, 8, 0], "footL": [0.18, 0.1, 0.12]}),
		rest(0.52, {"squash": [0.9], "handR": [-0.3, 0.46, 0.22], "headR": [2, 0, 0], "bodyR": [4, 0, 0], "footL": 0, "footR": 0}),
		rest(0.68, {"squash": [1.06], "handR": [-0.32, 0.78, 0.12], "headR": [-14, -8, 0], "bodyR": [-6, -8, 0], "footR": [-0.18, 0.1, 0.12]}),
		rest(0.84, {"squash": [0.9], "handR": [-0.3, 0.46, 0.22], "headR": [2, 0, 0], "bodyR": [4, 0, 0], "footR": 0}),
		rest(1.0, {"root": [0, 0, 0], "squash": [0.8]}),
		key(1.16, {"root": [0, 0.3, 0], "squash": [1.14], "handR": [-0.32, 0.8, 0.1], "handL": [0.38, 0.74, 0.06], "headR": [-16, 0, 0], "bodyR": [-6, 0, 0]}),
		rest(1.32, {"root": [0, 0, 0], "squash": [0.86]}),
		rest(1.48, {"squash": [1.02], "handR": [-0.32, 0.76, 0.1], "headR": [-10, 0, 0]}),
		rest(1.82, ALL_ZERO, {"grip": 0})]}}

# ---------------- knight ----------------
const K_ZERO := {"root": 0, "tumble": 0, "hips": 0, "hipsR": 0, "chestR": 0, "headR": 0, "handR": 0, "blade": 0, "handL": 0, "shield": 0, "footL": 0, "footR": 0, "toeL": 0, "toeR": 0, "squash": 0}
static func knight() -> Dictionary: return {
	"thrust": {"dur": 1.6, "next": "idle", "trail": [[0.5, 0.62]], "events": [[0.5, "whoosh"], [0.58, "contact"], [0.6, "step"], [1.22, "step"]], "keys": [
		rest(0, K_ZERO),
		key(0.2, {"hips": [0, -0.06, -0.06], "handR": [-0.44, 0.24, 0], "blade": [-0.1, 0.5, 0.85], "chestR": [2, -28, 0], "headR": [0, 34, 0]}),
		rest(0.48, {"hips": [-0.02, -0.1, -0.14], "hipsR": [0, -26, 0], "chestR": [-6, -44, 0], "headR": [4, 66, 0], "handR": [-0.36, 0.22, -0.2], "blade": [0.72, 0.02, 0.7], "handL": [0.34, 0.24, 0.32], "shield": [0.3, 0, 1], "footL": 0, "toeL": 0, "footR": 0, "toeR": 0, "root": [0, 0, 0]}),
		key(0.53, {"footL": [0.17, 0.1, 0.34], "toeL": [-24, 6, 0], "hips": [0, -0.06, 0.08]}),
		rest(0.58, {"root": [0, 0, 0.16], "hips": [0, -0.15, 0.24], "hipsR": [8, 16, 0], "chestR": [16, 26, 0], "headR": [-14, -34, 0], "handR": [-0.32, 0.3, 0.34], "blade": [-0.72, 0.36, 0.72], "handL": [0.46, 0.14, -0.1], "shield": [1, 0, 0.3], "footL": [0.17, 0, 0.46], "toeL": [0, 6, 0], "footR": [-0.2, 0, -0.2], "toeR": [30, -20, 0]}),
		key(0.66, {"hips": [0, -0.14, 0.21], "handR": [-0.33, 0.29, 0.32]}),
		rest(0.94, {"root": [0, 0, 0.16], "hips": [0, -0.145, 0.22], "hipsR": [8, 16, 0], "chestR": [15, 25, 0], "headR": [-14, -32, 0], "handR": [-0.33, 0.29, 0.32], "blade": [-0.72, 0.38, 0.72], "footL": [0.17, 0, 0.46], "footR": [-0.2, 0, -0.2], "toeR": [30, -20, 0]}),
		key(1.12, {"root": [0, 0.04, 0.08], "hips": [0, -0.05, 0.08], "footL": [0.18, 0.08, 0.24], "handR": [-0.36, 0.16, 0.3], "blade": [-0.35, 0.5, 0.75]}),
		rest(1.5, K_ZERO)]},
	# he is a horse, after all
	"kick": {"dur": 2.0, "next": "idle", "events": [[0.08, "hop"], [0.36, "land"], [0.56, "whoosh"], [0.66, "contact"], [0.92, "land"], [1.2, "hop"], [1.5, "land"]], "keys": [
		rest(0, K_ZERO),
		rest(0.08, {"squash": [0.88], "root": [0, 0, 0], "tumble": [0, 0, 0]}),
		key(0.22, {"root": [0, 0.16, 0], "tumble": [0, 95, 0], "squash": [1.06], "headR": [0, 30, 0]}),
		rest(0.38, {"root": [0, 0, 0], "tumble": [0, 180, 0], "squash": [0.84], "hips": [0, -0.1, 0.02], "hipsR": [14, 0, 0], "chestR": [26, 0, 0], "headR": [-20, 60, 0], "handR": [-0.48, 0.02, 0.22], "blade": [-0.8, 0.35, 0.3], "handL": [0.46, 0.04, 0.22], "shield": [0.7, 0, 0.8], "footL": [0.13, 0, 0.06], "footR": [-0.13, 0, 0.06], "toeL": [0, 4, 0], "toeR": [0, -4, 0]}),
		rest(0.54, {"root": [0, 0, -0.04], "squash": [0.76], "hips": [0, -0.13, 0.05], "headR": [-22, 74, 0]}),
		key(0.6, {"root": [0, 0.1, 0.16], "squash": [1.06], "hips": [0, 0, 0], "hipsR": [40, 0, 0], "footL": [0.12, 0.2, -0.05], "footR": [-0.12, 0.2, -0.05], "toeL": [30, 0, 0], "toeR": [30, 0, 0]}),
		rest(0.66, {"root": [0, 0.14, 0.36], "squash": [1.05], "hips": [0, 0, 0], "hipsR": [56, 0, 0], "chestR": [22, 0, 0], "headR": [-46, 40, 0], "handR": [-0.5, 0.1, 0.24], "handL": [0.48, 0.1, 0.24], "footL": [0.13, 0.28, -0.46], "footR": [-0.13, 0.28, -0.46], "toeL": [78, 0, 0], "toeR": [78, 0, 0]}),
		key(0.76, {"root": [0, 0.13, 0.28], "footL": [0.13, 0.26, -0.36], "footR": [-0.13, 0.26, -0.36]}),
		rest(0.92, {"root": [0, 0, 0.26], "squash": [0.84], "hips": [0, -0.09, 0], "hipsR": [8, 0, 0], "chestR": [18, 0, 0], "headR": [-14, 60, 0], "footL": [0.14, 0, 0.06], "footR": [-0.14, 0, 0.06], "toeL": [0, 6, 0], "toeR": [0, -6, 0]}),
		rest(1.18, {"root": [0, 0, 0.26], "tumble": [0, 180, 0], "squash": [0.92], "hips": [0, -0.04, 0], "hipsR": [2, 0, 0], "chestR": [2, 0, 0], "headR": [-6, 64, 0]}),
		key(1.34, {"root": [0, 0.15, 0.13], "tumble": [0, 275, 0], "squash": [1.06], "headR": [0, 24, 0]}),
		rest(1.5, {"root": [0, 0, 0], "tumble": [0, 360, 0], "squash": [0.88]}),
		rest(1.86, K_ZERO, {"tumble": [0, 360, 0]})]},
	"salute": {"dur": 2.5, "next": "idle", "events": [[0.3, "tap"], [0.92, "whoosh"]], "keys": [
		rest(0, K_ZERO),
		rest(0.34, {"hips": [0, 0.01, 0], "hipsR": [0, 0, 0], "chestR": [-6, 0, 0], "headR": [-6, 0, 0], "handR": [-0.1, 0.24, 0.42], "blade": [0, 1, 0.02], "handL": [0.42, 0, 0.1], "footL": [0.11, 0, 0.02], "footR": [-0.11, 0, 0.02], "toeL": [0, 14, 0], "toeR": [0, -14, 0]}),
		rest(0.82, {"handR": [-0.1, 0.26, 0.42], "blade": [0, 1, 0.02], "headR": [-8, 0, 0], "chestR": [-7, 0, 0], "hipsR": [0, 0, 0]}),
		key(1.0, {"handR": [-0.42, 0.24, 0.26], "blade": [-0.8, 0.5, 0.4]}),
		rest(1.24, {"hips": [0, -0.05, -0.08], "hipsR": [14, 0, 0], "chestR": [34, 0, 0], "headR": [16, 0, 0], "handR": [-0.52, 0.06, 0.06], "blade": [-0.85, -0.2, 0.3], "handL": [0.14, 0.14, 0.34], "shield": [0.2, 0.1, 1], "footL": [0.13, 0, 0.16], "footR": [-0.13, 0, -0.08]}),
		rest(1.66, {"hips": [0, -0.055, -0.08], "hipsR": [14, 0, 0], "chestR": [36, 0, 0], "headR": [18, 0, 0], "handR": [-0.52, 0.06, 0.06], "blade": [-0.85, -0.2, 0.3], "handL": [0.14, 0.14, 0.34], "shield": [0.2, 0.1, 1], "footL": [0.13, 0, 0.16], "footR": [-0.13, 0, -0.08]}),
		key(1.95, {"headR": [-12, 6, 4], "chestR": [4, 0, 0]}),
		rest(2.35, K_ZERO)]}}

# ---------------- bishop ----------------
static func bishop() -> Dictionary: return {
	"whack": {"dur": 1.75, "next": "idle", "tips": [0.4, 0.85], "trail": [[0.52, 0.8]], "events": [[0.52, "whoosh"], [0.6, "contact"]], "keys": [
		rest(0, ALL_ZERO, {"grip": 0}),
		key(0.22, {"root": [0, 0.06, -0.06], "bodyR": [0, -26, 0], "headR": [0, 24, 0], "handR": [-0.42, 0.7, 0.02], "grip": [-0.4, 0.9, -0.3], "handL": [0.2, 0.62, 0.36]}),
		rest(0.5, {"root": [0, 0.04, -0.12], "squash": [0.92], "bodyR": [-6, -58, 0], "headR": [2, 56, 0], "handR": [-0.4, 0.72, -0.08], "grip": [-0.3, 0.75, -0.65], "handL": [-0.02, 0.66, 0.38]}),
		key(0.55, {"root": [0, 0.07, 0.06], "bodyR": [4, -24, 0], "handR": [-0.38, 0.66, 0.24], "grip": [-0.9, 0.3, 0.3]}),
		key(0.6, {"root": [0, 0.06, 0.18], "squash": [1.04], "bodyR": [12, 8, 0], "headR": [-6, -6, 0], "handR": [-0.24, 0.6, 0.42], "grip": [-0.25, 0.06, 1], "handL": [0.16, 0.62, 0.36]}),
		key(0.68, {"root": [0, 0.06, 0.2], "bodyR": [10, 40, 0], "headR": [-6, -32, 0], "handR": [-0.02, 0.66, 0.46], "grip": [0.8, 0.3, 0.6]}),
		rest(0.84, {"root": [0, 0.08, 0.16], "squash": [1], "bodyR": [2, 62, 0], "headR": [-8, -52, 0], "handR": [0.06, 0.84, 0.36], "grip": [0.75, 0.75, -0.4], "handL": [0.3, 0.76, 0.24]}),
		rest(1.2, {"root": [0, 0.09, 0.14], "bodyR": [0, 60, 0], "headR": [-10, -52, 0], "handR": [0.06, 0.85, 0.36], "grip": [0.75, 0.78, -0.4], "handL": [0.3, 0.76, 0.24]}),
		rest(1.66, ALL_ZERO, {"grip": 0})]},
	"hex": {"dur": 2.9, "next": "idle", "events": [[0.2, "charge"], [1.12, "cast"]], "keys": [
		rest(0, ALL_ZERO, {"grip": 0}),
		rest(0.25, {"root": [0, 0.08, -0.04], "bodyR": [-4, -10, 0], "handR": [-0.34, 0.84, 0.3], "grip": [-0.35, 0.9, 0.2], "handL": [0.36, 0.8, 0.26], "headR": [2, 8, 0]}),
		# stirs a circle in the air with the orb
		key(0.4, {"grip": [-0.05, 0.9, 0.6], "handR": [-0.3, 0.84, 0.32], "handL": [0.4, 0.74, 0.2], "root": [0, 0.13, -0.04]}),
		key(0.55, {"grip": [0.4, 0.9, 0.1], "handR": [-0.26, 0.86, 0.28], "handL": [0.36, 0.84, 0.28], "bodyR": [-4, 6, 4]}),
		key(0.7, {"grip": [0, 0.9, -0.35], "handR": [-0.3, 0.88, 0.22], "handL": [0.32, 0.9, 0.3], "root": [0, 0.2, -0.05]}),
		key(0.82, {"grip": [-0.5, 0.9, 0], "handR": [-0.36, 0.9, 0.22], "handL": [0.36, 0.84, 0.24], "bodyR": [-8, -16, -4]}),
		rest(1.0, {"grip": [-0.2, 0.95, -0.5], "handR": [-0.38, 1, 0.04], "handL": [0.3, 0.86, 0.36], "root": [0, 0.24, -0.1], "squash": [1.06], "bodyR": [-12, -22, 0], "headR": [0, 20, 0]}),
		rest(1.12, {"grip": [-0.3, 0.12, 1], "handR": [-0.18, 0.78, 0.44], "handL": [0.44, 0.62, -0.04], "root": [0, 0.06, 0.14], "squash": [0.95], "bodyR": [18, 18, 0], "headR": [-12, -16, 0]}),
		rest(1.5, {"grip": [-0.28, 0.2, 1], "handR": [-0.19, 0.76, 0.42], "handL": [0.42, 0.62, 0], "root": [0, 0.09, 0.12], "squash": [1], "bodyR": [14, 16, 0], "headR": [-10, -14, 0]}),
		# leans down to look at what is left
		rest(1.95, {"grip": 0, "handR": 0, "handL": [0.12, 0.72, 0.36], "root": [0, 0.06, 0.12], "bodyR": [24, 0, 0], "headR": [6, 0, 10]}),
		rest(2.4, {"grip": 0, "handR": 0, "handL": [0.12, 0.72, 0.36], "root": [0, 0.08, 0.12], "bodyR": [24, 0, 0], "headR": [6, 0, -8]}),
		rest(2.8, ALL_ZERO, {"grip": 0})]},
	"bless": {"dur": 2.4, "next": "idle", "events": [[0.35, "whoosh"], [0.62, "whoosh"], [1.15, "shine"]], "keys": [
		rest(0, ALL_ZERO, {"grip": 0}),
		rest(0.24, {"root": [0, 0.05, 0], "handR": [-0.34, 0.74, 0.34], "grip": [0, 1, 0], "handL": [0.38, 0.6, 0.16]}),
		key(0.36, {"grip": [1, 0.05, 0.1], "root": [0, 0.12, 0]}),
		key(0.48, {"grip": [0, -1, 0.1]}),
		key(0.6, {"grip": [-1, 0.05, 0.1], "root": [0, 0.2, 0]}),
		key(0.72, {"grip": [0, 1, 0.1]}),
		key(0.84, {"grip": [1, 0.05, 0.1], "handR": [-0.34, 0.86, 0.3]}),
		key(0.95, {"grip": [0, -1, 0.1]}),
		key(1.05, {"grip": [-1, 0.1, 0.1], "root": [0, 0.24, 0]}),
		rest(1.2, {"grip": [-0.05, 1, 0.05], "handR": [-0.36, 1.06, 0.2], "handL": [0.46, 0.94, 0.12], "root": [0, 0.26, 0], "bodyR": [-10, 0, 0], "headR": [-14, 0, 0]}),
		rest(1.75, {"grip": [-0.05, 1, 0.05], "handR": [-0.36, 1.08, 0.2], "handL": [0.46, 0.96, 0.12], "root": [0, 0.23, 0], "bodyR": [-10, 0, 0], "headR": [-14, 0, 0]}),
		rest(2.3, ALL_ZERO, {"grip": 0})]}}

# ---------------- rook ----------------
static func rook() -> Dictionary: return {
	"clap": {"dur": 1.9, "next": "idle", "events": [[0.54, "whoosh"], [0.62, "contact"], [0.66, "step"]], "keys": [
		rest(0, ALL_ZERO, {"body": 0, "fistR": [1], "fistL": [1]}),
		key(0.28, {"squash": [0.95], "bodyR": [2, 0, 0], "handR": [-0.9, 0.72, 0.24], "handL": [0.9, 0.72, 0.24]}),
		rest(0.52, {"root": [0, 0, -0.06], "squash": [1.05], "bodyR": [-12, 0, 0], "body": [0, 0, 0], "handR": [-1.02, 0.86, 0.04], "handL": [1.02, 0.86, 0.04], "fistR": [1.2], "fistL": [1.2]}, FEET),
		key(0.57, {"handR": [-0.86, 0.98, 0.46], "handL": [0.86, 0.98, 0.46], "footL": [0.23, 0.1, 0.2], "bodyR": [2, 0, 0]}),
		rest(0.62, {"root": [0, 0, 0.06], "body": [0, 0, 0.14], "squash": [0.97], "bodyR": [15, 0, 0], "handR": [-0.37, 1.02, 0.7], "handL": [0.37, 1.02, 0.7], "fistR": [1.55], "fistL": [1.55], "footL": [0.23, 0, 0.3], "toeR": [14, -16, 0]}),
		rest(0.98, {"root": [0, 0, 0.06], "body": [0, 0, 0.14], "squash": [0.95], "bodyR": [16, 0, 0], "handR": [-0.33, 1.03, 0.7], "handL": [0.33, 1.03, 0.7], "fistR": [1.5], "fistL": [1.5]}),
		rest(1.12, {"bodyR": [-4, 0, 0], "squash": [1.02], "handR": [-0.88, 0.76, 0.36], "handL": [0.88, 0.76, 0.36], "fistR": [1], "fistL": [1], "body": [0, 0, 0.06]}),
		rest(1.36, {"bodyR": [-4, 0, 0], "handR": [-0.86, 0.72, 0.34], "handL": [0.86, 0.72, 0.34], "footL": [0.23, 0, 0.3], "toeR": [0, -14, 0], "root": [0, 0, 0.06]}),
		key(1.56, {"footL": [0.22, 0.08, 0.16], "root": [0, 0, 0.03]}),
		rest(1.8, ALL_ZERO, {"body": 0})]},
	"crush": {"dur": 2.6, "next": "idle", "events": [[0.36, "hop"], [0.82, "contact"], [0.88, "slam"], [1.66, "hop"], [2.08, "stomp"]], "keys": [
		rest(0, ALL_ZERO, {"body": 0}),
		rest(0.32, {"root": [0, 0, -0.05], "tumble": [0, 0, 0], "squash": [0.7], "bodyR": [10, 0, 0], "handR": [-0.66, 0.34, -0.14], "handL": [0.66, 0.34, -0.14]}, FEET),
		key(0.44, {"root": [0, 0.75, 0.3], "squash": [1.2], "bodyR": [-4, 0, 0], "handR": [-0.68, 1.2, 0.1], "handL": [0.68, 1.2, 0.1], "toeL": [30, 12, 0], "toeR": [30, -12, 0]}),
		key(0.62, {"root": [0, 1.62, 0.95], "tumble": [16, 0, 0], "squash": [1.04], "handR": [-0.92, 1, 0.1], "handL": [0.92, 1, 0.1], "footL": [0.3, 0.04, 0.12], "footR": [-0.3, 0.04, 0.12]}),
		key(0.74, {"root": [0, 1.5, 1.22], "tumble": [14, 0, 0], "squash": [1.06]}),
		key(0.82, {"root": [0, 0.8, 1.32], "tumble": [4, 0, 0], "squash": [1.12]}),
		rest(0.88, {"root": [0, 0.13, 1.35], "tumble": [0, 0, 0], "squash": [0.62], "bodyR": [6, 0, 0], "handR": [-0.8, 0.5, 0.2], "handL": [0.8, 0.5, 0.2], "toeL": 0, "toeR": 0}),
		rest(1.0, {"squash": [1.08], "root": [0, 0.13, 1.35]}),
		rest(1.1, {"squash": [0.94], "handR": [-0.6, 0.46, 0.3], "handL": [0.6, 0.46, 0.3]}),
		key(1.24, {"squash": [1], "bodyR": [4, 14, 0]}),
		key(1.4, {"bodyR": [4, -14, 0]}),
		rest(1.58, {"root": [0, 0.13, 1.35], "squash": [0.78], "bodyR": [10, 0, 0], "handR": [-0.66, 0.36, -0.1], "handL": [0.66, 0.36, -0.1]}),
		key(1.8, {"root": [0, 0.85, 0.75], "squash": [1.12], "bodyR": [-4, 0, 0], "handR": [-0.8, 0.9, 0.1], "handL": [0.8, 0.9, 0.1]}),
		rest(2.08, {"root": [0, 0, 0], "squash": [0.78], "bodyR": [6, 0, 0]}, FEET),
		rest(2.24, {"squash": [1.04]}),
		rest(2.5, ALL_ZERO, {"body": 0})]},
	"flex": {"dur": 2.4, "next": "idle", "events": [[0.4, "tap"], [0.95, "tap"], [1.5, "stomp"]], "keys": [
		rest(0, ALL_ZERO, {"fistR": [1], "fistL": [1]}),
		rest(0.22, {"squash": [0.92], "bodyR": [8, 0, 0], "handR": [-0.7, 0.4, 0.3], "handL": [0.7, 0.4, 0.3]}),
		rest(0.42, {"squash": [1.06], "bodyR": [-6, -16, 0], "handR": [-0.8, 1.26, 0.1], "handL": [0.66, 0.4, 0.26], "fistR": [1.45]}),
		key(0.54, {"fistR": [1.2]}),
		rest(0.66, {"fistR": [1.45], "bodyR": [-6, -16, 0], "handR": [-0.76, 1.28, 0.1], "squash": [1.02]}),
		rest(0.96, {"squash": [1.06], "bodyR": [-6, 16, 0], "handL": [0.8, 1.26, 0.1], "handR": [-0.66, 0.4, 0.26], "fistL": [1.45], "fistR": [1]}),
		key(1.08, {"fistL": [1.2]}),
		rest(1.2, {"fistL": [1.45], "bodyR": [-6, 16, 0], "handL": [0.76, 1.28, 0.1], "squash": [1.02]}),
		rest(1.5, {"squash": [0.9], "bodyR": [14, 0, 0], "handR": [-0.34, 0.56, 0.6], "handL": [0.34, 0.56, 0.6], "fistR": [1.5], "fistL": [1.5]}),
		key(1.62, {"squash": [0.95], "fistR": [1.3], "fistL": [1.3]}),
		rest(1.92, {"squash": [0.93], "bodyR": [14, 0, 0], "handR": [-0.34, 0.56, 0.6], "handL": [0.34, 0.56, 0.6], "fistR": [1.4], "fistL": [1.4]}),
		rest(2.3, ALL_ZERO, {"fistR": [1], "fistL": [1]})]}}

# ---------------- queen ----------------
static func queen() -> Dictionary: return {
	"slap": {"dur": 1.75, "next": "idle", "trail": [[0.38, 0.54], [0.7, 0.84]], "events": [[0.4, "whoosh"], [0.46, "contact"], [0.7, "whoosh"], [0.78, "tapHit"]], "keys": [
		rest(0, ALL_ZERO, {"body": 0, "fistR": [1]}),
		key(0.2, {"bodyR": [0, -26, 0], "headR": [0, 24, 0], "handR": [-0.5, 0.8, 0.1], "handL": [0.26, 0.56, 0.2]}),
		rest(0.37, {"squash": [0.95], "bodyR": [-5, -46, 0], "headR": [0, 46, 0], "handR": [-0.52, 0.92, 0.04], "handL": [0.28, 0.52, 0.18]}, FEET),
		key(0.46, {"root": [0, 0.02, 0.18], "squash": [1.03], "bodyR": [8, 6, 0], "headR": [-4, -4, 0], "handR": [-0.18, 0.94, 0.46], "fistR": [1.7], "footL": [0.13, 0, 0.24]}),
		key(0.53, {"bodyR": [6, 32, 0], "headR": [-4, -28, 0], "handR": [0.1, 0.9, 0.42], "fistR": [1.3]}),
		rest(0.68, {"root": [0, 0, 0.18], "bodyR": [0, 48, 0], "headR": [-2, -44, 0], "handR": [0.16, 0.94, 0.34], "handL": [0.36, 0.52, 0.06], "fistR": [1]}),
		key(0.78, {"root": [0, 0.02, 0.22], "bodyR": [8, 8, 0], "headR": [-4, -6, 0], "handR": [-0.14, 0.94, 0.46], "fistR": [1.7]}),
		key(0.86, {"bodyR": [2, -24, 0], "headR": [-6, 22, 0], "handR": [-0.46, 0.96, 0.28], "fistR": [1.3]}),
		rest(1.02, {"root": [0, 0, 0.18], "bodyR": [-4, -32, 0], "headR": [-12, 26, 0], "handR": [-0.54, 0.94, 0.12], "fistR": [1], "footL": [0.13, 0, 0.24]}),
		rest(1.26, {"bodyR": [-4, -30, 0], "headR": [-14, 26, -6], "handR": [-0.52, 0.86, 0.12], "handL": [0.28, 0.52, 0.16], "root": [0, 0, 0.18]}),
		key(1.44, {"root": [0, 0.08, 0.09], "footL": [0.12, 0.05, 0.16]}),
		rest(1.66, ALL_ZERO, {"body": 0})]},
	"kiss": {"dur": 2.8, "next": "idle", "events": [[0.7, "tap"], [1.0, "kiss"]], "keys": [
		rest(0, ALL_ZERO, {"body": 0}),
		rest(0.3, {"body": [-0.05, 0, 0], "bodyR": [0, -14, 8], "headR": [-4, 10, -10], "handR": [-0.26, 0.56, 0.2], "handL": [0.42, 0.62, 0.14]}),
		rest(0.6, {"body": [0.05, 0, 0], "bodyR": [0, 10, -8], "headR": [-4, -8, 10], "handR": [-0.2, 0.86, 0.36], "handL": [0.46, 0.66, 0.04]}),
		rest(0.76, {"body": [0, 0, 0], "bodyR": [4, 0, 0], "headR": [8, 0, 0], "handR": [-0.06, 0.94, 0.4], "squash": [0.94]}),
		rest(0.94, {"bodyR": [-4, 0, 0], "headR": [-4, 0, 0], "handR": [-0.05, 0.96, 0.39], "squash": [1]}),
		rest(1.08, {"body": [0, 0, 0.05], "bodyR": [14, 14, 0], "headR": [-10, -10, 8], "handR": [-0.2, 0.86, 0.46], "handL": [0.46, 0.56, -0.14], "squash": [1.05], "footR": [-0.12, 0.12, -0.08], "toeR": [40, -10, 0]}),
		rest(1.6, {"body": [0, 0, 0.05], "bodyR": [13, 14, 0], "headR": [-10, -10, 10], "handR": [-0.2, 0.84, 0.46], "handL": [0.46, 0.56, -0.14], "squash": [1.02], "footR": [-0.12, 0.12, -0.08], "toeR": [40, -10, 0]}),
		rest(1.95, {"body": [0, 0, 0], "bodyR": [0, -8, 4], "headR": [-6, 14, -8], "handR": [-0.24, 0.52, 0.16], "handL": [0.4, 0.7, 0.2], "squash": [1], "footR": 0, "toeR": 0}),
		rest(2.35, {"bodyR": [0, -8, 4], "headR": [-6, 20, -8], "handR": [-0.24, 0.52, 0.16], "handL": [0.4, 0.7, 0.2]}),
		rest(2.7, ALL_ZERO, {"body": 0})]},
	"wave": {"dur": 2.5, "next": "idle", "events": [[0.05, "tap"]], "keys": [
		rest(0, ALL_ZERO),
		rest(0.35, {"bodyR": [-3, -14, 3], "headR": [-10, 12, -6], "handR": [-0.52, 1.02, 0.14], "handL": [0.24, 0.52, 0.18]}),
		rest(0.6, {"handR": [-0.42, 1.12, 0.16], "headR": [-10, 0, 4], "bodyR": [-3, -6, -2]}),
		rest(0.85, {"handR": [-0.6, 0.96, 0.12], "headR": [-10, -12, 6], "bodyR": [-3, 2, -3]}),
		rest(1.1, {"handR": [-0.42, 1.12, 0.16], "headR": [-10, 0, 4], "bodyR": [-3, 8, -2]}),
		rest(1.35, {"handR": [-0.6, 0.96, 0.12], "headR": [-10, 12, -6], "bodyR": [-3, 0, 3]}),
		rest(1.6, {"handR": [-0.42, 1.12, 0.16], "headR": [-10, 6, -2], "bodyR": [-3, -6, 2], "handL": [0.24, 0.52, 0.18]}),
		rest(1.95, {"handR": [-0.24, 0.56, 0.18], "headR": [-16, 0, 8], "bodyR": [-5, 0, 0]}),
		rest(2.4, ALL_ZERO)]}}

# ---------------- king ----------------
static func king() -> Dictionary: return {
	"belly": {"dur": 1.95, "next": "idle", "events": [[0.46, "hop"], [0.6, "contact"], [0.72, "stomp"], [1.36, "hop"], [1.58, "land"]], "keys": [
		rest(0, ALL_ZERO, {"body": 0, "grip": 0}),
		key(0.24, {"squash": [0.94], "bodyR": [10, 0, 0], "headR": [-4, 0, 0], "handR": [-0.62, 0.6, 0.06], "handL": [0.62, 0.58, 0.06], "grip": [-0.7, 0.8, -0.1]}),
		rest(0.44, {"root": [0, 0, -0.16], "tumble": [0, 0, 0], "body": [0, 0, -0.06], "squash": [0.82], "bodyR": [18, 0, 0], "headR": [-10, 0, 0], "handR": [-0.64, 0.6, -0.1], "handL": [0.64, 0.58, -0.1], "grip": [-0.8, 0.7, -0.3]}, FEET),
		key(0.52, {"root": [0, 0.12, 0.14], "tumble": [-6, 0, 0], "squash": [1.08], "bodyR": [-6, 0, 0], "toeL": [20, 14, 0], "toeR": [20, -14, 0]}),
		rest(0.6, {"root": [0, 0.13, 0.48], "tumble": [-14, 0, 0], "body": [0, 0, 0.1], "squash": [0.94], "bodyR": [-10, 0, 0], "headR": [12, 0, 0], "handR": [-0.66, 0.76, -0.06], "handL": [0.66, 0.74, -0.06]}),
		rest(0.72, {"root": [0, 0, 0.4], "tumble": [0, 0, 0], "body": [0, 0, 0.04], "squash": [0.84], "bodyR": [-6, 0, 0], "headR": [4, 0, 0]}, FEET),
		key(0.82, {"squash": [1.08]}),
		key(0.92, {"squash": [0.94]}),
		rest(1.02, {"squash": [1.02], "root": [0, 0, 0.4], "bodyR": [-8, 0, 0], "headR": [2, 0, 0], "handR": [-0.6, 0.6, 0.1], "grip": 0, "handL": [0.22, 0.5, 0.48]}),
		rest(1.3, {"squash": [0.9], "root": [0, 0, 0.4], "bodyR": [-2, 0, 0], "handL": [0.22, 0.48, 0.46]}),
		key(1.44, {"root": [0, 0.13, 0.2], "squash": [1.07]}),
		rest(1.58, {"root": [0, 0, 0], "squash": [0.88]}),
		rest(1.84, ALL_ZERO, {"body": 0, "grip": 0})]},
	# lines up the ball, two small practice swings, then lets go
	"golf": {"dur": 2.9, "next": "idle", "trail": [[1.2, 1.46]], "events": [[1.2, "whoosh"], [1.3, "contact"]], "keys": [
		rest(0, ALL_ZERO, {"grip": 0}),
		rest(0.34, {"squash": [0.94], "bodyR": [16, -20, 0], "headR": [6, 16, 0], "handR": [-0.24, 0.5, 0.42], "grip": [-0.35, -0.6, 0.7], "handL": [0.02, 0.56, 0.46]}),
		rest(0.5, {"handR": [-0.32, 0.5, 0.36], "grip": [-0.75, -0.45, 0.45], "bodyR": [15, -26, 0]}),
		rest(0.66, {"handR": [-0.24, 0.5, 0.42], "grip": [-0.35, -0.6, 0.7], "bodyR": [16, -20, 0], "headR": [6, 16, 0]}),
		rest(0.8, {"handR": [-0.32, 0.5, 0.36], "grip": [-0.75, -0.45, 0.45], "bodyR": [15, -26, 0], "headR": [-6, 24, 0]}),
		rest(1.1, {"root": [0, 0, -0.04], "squash": [1.05], "bodyR": [-4, -50, 0], "headR": [6, 46, 0], "handR": [-0.52, 0.98, 0], "grip": [-0.4, 0.75, -0.55], "handL": [-0.06, 0.8, 0.44]}, FEET),
		rest(1.18, {"bodyR": [-5, -53, 0], "handR": [-0.52, 1, -0.02], "grip": [-0.36, 0.74, -0.6]}),
		key(1.24, {"bodyR": [8, -26, 0], "handR": [-0.44, 0.58, 0.28], "grip": [-0.85, -0.35, 0.2], "squash": [0.95]}),
		key(1.3, {"root": [0, 0, 0.06], "squash": [0.92], "bodyR": [14, 6, 0], "headR": [2, -4, 0], "handR": [-0.18, 0.54, 0.5], "grip": [-0.1, -0.3, 1], "handL": [0.3, 0.6, 0.36]}),
		key(1.38, {"squash": [1.06], "bodyR": [-4, 36, 0], "headR": [-16, -20, 0], "handR": [0.08, 1.02, 0.44], "grip": [0.5, 0.8, 0.45]}),
		rest(1.52, {"root": [0, 0.02, 0.06], "squash": [1.08], "bodyR": [-10, 54, 0], "headR": [-26, -46, 0], "handR": [0.08, 1.14, 0.3], "grip": [0.7, 0.65, -0.5], "handL": [0.44, 0.7, 0.24], "footR": [-0.19, 0, 0.08], "toeR": [24, -10, 0]}),
		# shades his eyes to follow the shot
		rest(1.9, {"squash": [1], "root": [0, 0, 0.06], "bodyR": [-8, 10, 0], "headR": [-24, -8, 0], "handR": [-0.56, 0.54, 0.16], "grip": 0, "handL": [0.26, 1.16, 0.42], "toeR": 0, "footR": 0}),
		rest(2.4, {"bodyR": [-9, 8, 0], "headR": [-28, -6, 0], "handR": [-0.56, 0.54, 0.16], "handL": [0.26, 1.17, 0.42], "root": [0, 0, 0.06]}),
		rest(2.8, ALL_ZERO, {"grip": 0})]},
	"jig": {"dur": 2.4, "next": "idle", "events": [[0.3, "tap"], [0.6, "tap"], [0.9, "tap"], [1.2, "tap"], [1.2, "spin"], [1.8, "stomp"]], "keys": [
		rest(0, ALL_ZERO, {"body": 0, "grip": 0}),
		rest(0.3, {"body": [-0.08, 0, 0], "bodyR": [-4, 0, 9], "headR": [-4, 0, -12], "squash": [0.96], "handR": [-0.6, 0.86, 0.16], "handL": [0.6, 0.6, 0.16], "footL": [0.3, 0.14, 0.1], "toeL": [-20, 16, 0]}),
		rest(0.6, {"body": [0.08, 0, 0], "bodyR": [-4, 0, -9], "headR": [-4, 0, 12], "handR": [-0.6, 0.6, 0.16], "handL": [0.6, 0.9, 0.16], "footL": 0, "toeL": 0, "footR": [-0.3, 0.14, 0.1], "toeR": [-20, -16, 0]}),
		rest(0.9, {"body": [-0.08, 0, 0], "bodyR": [-4, 0, 9], "headR": [-4, 0, -12], "handR": [-0.6, 0.86, 0.16], "handL": [0.6, 0.6, 0.16], "footR": 0, "toeR": 0, "footL": [0.3, 0.14, 0.1], "toeL": [-20, 16, 0]}),
		rest(1.2, {"body": [0, 0, 0], "bodyR": [0, 0, 0], "headR": 0, "root": [0, 0, 0], "tumble": [0, 0, 0], "squash": [0.86], "footL": 0, "toeL": 0}),
		key(1.5, {"root": [0, 0.2, 0], "tumble": [0, 180, 0], "squash": [1.08], "handR": [-0.62, 0.9, 0.05], "handL": [0.62, 0.9, 0.05]}),
		rest(1.8, {"root": [0, 0, 0], "tumble": [0, 360, 0], "squash": [0.86], "handR": [-0.58, 1.04, 0.12], "grip": [-0.2, 1, 0], "handL": [0.58, 1.02, 0.12], "headR": [-14, 0, 0]}),
		rest(1.96, {"squash": [1.03]}),
		rest(2.08, {"squash": [1], "handR": [-0.58, 1.04, 0.12], "handL": [0.58, 1.02, 0.12], "headR": [-14, 0, 0], "grip": [-0.2, 1, 0]}),
		rest(2.32, ALL_ZERO, {"tumble": [0, 360, 0], "body": 0, "grip": 0})]}}
