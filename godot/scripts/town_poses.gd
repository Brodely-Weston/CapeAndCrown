class_name TownPoses
extends RefCounted
## Stage 2.36: what the townsfolk do with their hands, and what they hold in them (scripts/hand_props.gd). Townsfolk decides what somebody is about ("doing");
## here he is given the posture for it. Places are in his own measure: his feet at 0, -Z before him, some 1.7 high.

const LOADS := {"crate": Vector3(0.44, 0.32, 0.32), "keg": Vector3(0.32, 0.42, 0.32), "sack": Vector3(0.32, 0.25, 0.78)}


# ------------------------------------------------------------------ hands
## His hand to that place, as far as his arm reaches.
static func hand(p: Dictionary, s: String, to: Vector3) -> void:
	var arm: Node3D = p.parts["Arm" + s]
	var d: Vector3 = ((p.parts.Hips as Node3D).transform * (p.parts.Torso as Node3D).transform).affine_inverse() * to - arm.position
	var a: float = (p.rest["Fore" + s] as Vector3).length()
	var b: float = float(p.fore) * 0.86
	var l := clampf(d.length(), 0.15, (a + b) * 0.995)
	var bend := PI - acos(clampf((a * a + b * b - l * l) / (2.0 * a * b), -1.0, 1.0))
	var back := acos(clampf((a * a + l * l - b * b) / (2.0 * a * l), -1.0, 1.0))
	arm.basis = Basis(Quaternion(Vector3.DOWN, d.normalized())) * Basis(Vector3.RIGHT, -back)
	(p.parts["Fore" + s] as Node3D).rotation = Vector3(bend, 0, 0)


## Something in his hand (or on another part of him) for as long as he goes on asking for it; put away otherwise (put_away).
static func hold(p: Dictionary, name: String, part: String, at: Vector3, turn := Vector3.ZERO) -> Node3D:
	var kit: Dictionary = p.get_or_add("kit", {})
	if not kit.has(name):
		var n := HandProps.instance(name)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kit[name] = n
	var it: Node3D = kit[name]
	if it.get_parent() != p.parts[part]:
		if it.get_parent(): it.get_parent().remove_child(it)
		(p.parts[part] as Node3D).add_child(it)
	it.position = at
	it.rotation = turn
	it.visible = true
	p.get_or_add("kit_on", {})[name] = true
	return it


## Stage 2.41: something before him, where his hands are about it (in his own space, whichever way he bends).
static func before(p: Dictionary, name: String, at: Vector3, turn := Vector3.ZERO) -> Node3D:
	var it := hold(p, name, "Torso", Vector3.ZERO)
	it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis.from_euler(turn), at)
	return it


## The same, held level however the arm is.
static func level(p: Dictionary, name: String, part: String, at: Vector3, drop := 0.0, turn := Vector3.ZERO) -> Node3D:
	var it := hold(p, name, part, at)
	var up := Basis.from_euler(turn)
	var node: Node3D = p.node
	it.global_transform = Transform3D(node.global_basis * up, (p.parts[part] as Node3D).global_transform * at - Vector3(0, drop * float(p.scale), 0))
	return it


static func grip(p: Dictionary) -> Vector3:
	return Vector3(0, -float(p.fore) * 0.86, -0.015)


static func put_away(p: Dictionary) -> void:
	if not p.has("kit"): return
	var on: Dictionary = p.get("kit_on", {})
	for k: String in p.kit: (p.kit[k] as Node3D).visible = on.has(k)
	on.clear()


## Stage 2.38: what the fingers do in each of these: his left hand, his right, and how far each is turned (CharacterRig.HANDS).
const FINGERS := {
	"hammer": ["top", "grip"], "mallet": ["top", "grip"], "low": ["top", "grip"], "saw": ["top", "grip"], "knead": ["fist", "fist", 1.4, 1.4], "throw_pot": ["cup", "cup"],
	"weave": ["pinch", "pinch"], "twist": ["rope", "rope"], "sew": ["pinch", "pinch"], "mend": ["pinch", "pinch"], "write": ["under", "pinch"], "lean": ["top", "top"], "wipe": ["grip", "grip"], "wares": ["cup", "cup", 0.9, 0.9],
	"cry": ["cup", "flat"], "pick": ["easy", "pinch"], "think": ["cup", "point", 0.3, 0.0], "hips": ["hip", "hip"], "behind": ["cup", "cup"], "clasp": ["cup", "cup"], "brow": ["hip", "brow"], "speak": ["easy", "wave"],
	"sweep": ["grip", "grip", 0.5, 0.5], "draw": ["rope", "rope"], "dip": ["side", "side"], "scrub": ["grip", "grip", 1.3, 1.3], "fish": ["grip", "grip", 0.4, 0.4], "guard": ["easy", "grip"], "toss": ["under", "under"], "hop": ["easy", "easy"],
}


static func fingers(p: Dictionary, what: String) -> void:
	if not FINGERS.has(what): return
	var f: Array = FINGERS[what]
	CharacterRig.hand(p, "L", f[0], f[2] if f.size() > 2 else INF)
	CharacterRig.hand(p, "R", f[1], f[3] if f.size() > 2 else INF)


# ------------------------------------------------------------------ on the way somewhere
## What he has with him as he goes; after the walk's own posture.
static func bear(p: Dictionary, what: String, t: float) -> void:
	match what:
		"basket", "washing":
			var a: Node3D = p.parts.ArmL
			a.rotation = Vector3(0.10, -0.15, -0.16)
			(p.parts.ForeL as Node3D).rotation = Vector3(1.55, 0, 0)
			if what == "basket": level(p, what, "ForeL", Vector3(0, -float(p.fore) * 0.55, 0), 0.345, Vector3(0, 0.3, 0.03 * sin(t * 5.0)))
			else: level(p, what, "Torso", Vector3(-0.27, -0.10, -0.10), 0.0)
			CharacterRig.hand(p, "L", "grip")
		"jar":
			if p.sex == "W":                                          # on her head, one hand up to it
				var top := crown(p)
				level(p, "jar", "Head", Vector3(0, top, 0.01))
				(p.parts.Head as Node3D).rotation = Vector3.ZERO
				hand(p, "R", (p.parts.Hips as Node3D).transform * (p.parts.Torso as Node3D).transform * ((p.parts.Head as Node3D).position + Vector3(0.13, top + 0.07, -0.02)))
				CharacterRig.hand(p, "R", "side")
			else:                                                     # on his shoulder
				var sh: Vector3 = (p.parts.ArmR as Node3D).position
				hold(p, "jar", "Torso", sh + Vector3(0.05, 0.05, 0.05), Vector3(0.15, 0, -0.22))
				hand(p, "R", (p.parts.Hips as Node3D).transform * (p.parts.Torso as Node3D).transform * (sh + Vector3(0.10, 0.26, -0.12)))
				CharacterRig.hand(p, "R", "cup")
		"halberd":
			var up := 0.03 * sin(t * 3.0)
			(p.parts.ArmR as Node3D).rotation = Vector3(0.42 + up, 0, 0.20)
			(p.parts.ForeR as Node3D).rotation = Vector3(1.15, 0, 0)
			level(p, "halberd", "ForeR", grip(p), 0.0, Vector3(-0.10, 0, -0.05))
			CharacterRig.hand(p, "R", "grip")
		"tray":
			var c := Vector3(0, 1.02, -0.34)
			hand(p, "L", c + Vector3(-0.15, -0.02, 0.05))
			hand(p, "R", c + Vector3(0.15, -0.02, 0.05))
			CharacterRig.hand(p, "LR", "under")
			var it := hold(p, "tray", "Torso", Vector3.ZERO)
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis.IDENTITY, c)


## How high the top of his head (or of what he wears on it) is over the neck.
static func crown(p: Dictionary) -> float:
	if not p.has("crown"): p.crown = 0.245 * float(p.g)
	return p.crown


# ------------------------------------------------------------------ loads
## Where a load is when he has it up: in his arms, or a sack on the shoulder (in his trunk's space).
static func laden_at(p: Dictionary, kind: String) -> Transform3D:
	var size: Vector3 = LOADS[kind]
	if kind == "sack":
		var sh: Vector3 = (p.parts.ArmR as Node3D).position
		return Transform3D(Basis.from_euler(Vector3(-0.10, 0.06, -0.10)), sh + Vector3(0.035, 0.055, -0.03))
	return Transform3D(Basis.IDENTITY, Vector3(0, -0.12 if kind == "crate" else -0.15, -(0.135 + size.z * 0.5)))


static func _trunk(p: Dictionary) -> Transform3D:
	return (p.parts.Hips as Node3D).transform * (p.parts.Torso as Node3D).transform


## His hands on it, wherever it is (x: the load in his own space), `k` of the way there from where they are.
static func grasp(p: Dictionary, kind: String, x: Transform3D, shoulder: bool) -> void:
	var size: Vector3 = LOADS[kind]
	if shoulder:
		hand(p, "R", x * Vector3(0.10, 0.10, -0.33))
		CharacterRig.hand(p, "R", "cup")
		return
	var h := 0.07 if kind == "crate" else 0.13
	hand(p, "L", x * Vector3(-size.x * 0.5 - 0.015, h, -0.02))
	hand(p, "R", x * Vector3(size.x * 0.5 + 0.015, h, -0.02))
	CharacterRig.hand(p, "LR", "side" if kind == "crate" else "cup")


## On his way with it.
static func carry(p: Dictionary, load_: Node3D, kind: String) -> void:
	var x := _trunk(p) * laden_at(p, kind)
	if kind == "sack": (p.parts.Head as Node3D).rotation += Vector3(-0.06, 0.12, 0.16)
	grasp(p, kind, x, kind == "sack")
	load_.global_transform = (p.node as Node3D).global_transform * x


## Taking it up from the ground before him (u 0 .. 1), or setting it down (1 .. 0): down on his haunches, his hands to it, and up with it.
static func lift(p: Dictionary, load_: Node3D, kind: String, ground: Transform3D, u: float, t: float) -> void:
	var down := smoothstep(0.0, 0.40, u) * (1.0 - smoothstep(0.52, 1.0, u))
	CharacterRig.pose(p, Vector3(0.1, 0, 0.1), Vector3(0.1, 0, -0.1), 1.25 * down, 1.05 * down, Vector3(-0.62 * down - 0.02, 0, 0), Vector3(0.10 * down, 0, 0), 0.0, -1.95 * down, -2.0 * down, 0.2, 0.2)
	var node: Node3D = p.node
	var low := node.global_transform.affine_inverse() * ground
	var up := _trunk(p) * laden_at(p, kind)
	var k := smoothstep(0.50, 0.95, u)
	var mid := up
	if kind == "sack":                                                # (by way of his chest)
		var chest := _trunk(p) * Transform3D(Basis(Vector3.UP, 1.2), Vector3(0, 0.12, -0.30))
		mid = low.interpolate_with(chest, smoothstep(0.50, 0.76, u)) if u < 0.76 else chest.interpolate_with(up, smoothstep(0.76, 1.0, u))
	else: mid = low.interpolate_with(up, k)
	load_.global_transform = node.global_transform * mid
	var on := smoothstep(0.12, 0.38, u)
	var was: Array = ["ArmL", "ForeL", "ArmR", "ForeR"].map(func(e: String) -> Quaternion: return (p.parts[e] as Node3D).quaternion)
	grasp(p, kind, mid, false)
	if kind == "sack" and u > 0.80:
		var both: Array = ["ArmL", "ForeL"].map(func(e: String) -> Quaternion: return (p.parts[e] as Node3D).quaternion)
		var off := smoothstep(0.80, 1.0, u)
		(p.parts.ArmL as Node3D).quaternion = (both[0] as Quaternion).slerp(was[0], off)
		(p.parts.ForeL as Node3D).quaternion = (both[1] as Quaternion).slerp(was[1], off)
		grasp(p, kind, mid, true)
	if on < 1.0:
		for i in 4:
			var n: Node3D = p.parts[["ArmL", "ForeL", "ArmR", "ForeR"][i]]
			n.quaternion = (was[i] as Quaternion).slerp(n.quaternion.normalized(), on)


# ------------------------------------------------------------------ at work, and at leisure
## A few of these go on by themselves at a table or a bench some 0.9 high before him.
static func act(p: Dictionary, what: String, t: float, talk := 0.0) -> void:
	var r := Vector3.ZERO
	var look := Vector3(-0.05, sin(t * 0.45) * 0.3, 0)
	var hang_l := Vector3(0.08, 0, 0.12)
	var hang_r := Vector3(0.08 + talk * 0.3, 0, -0.12)
	if what == "behind" and p.look.wear.get("over", {}).get("id", "") in CharacterRig.CLOAKS: what = "clasp"
	match what:
		"hammer", "mallet":
			var c := fposmod(t * 1.15, 1.0)
			var hit := smoothstep(0.0, 0.62, c) * (1.0 - smoothstep(0.66, 0.76, c))
			if fposmod(t * 0.115, 1.0) > 0.78: hit = 0.0                 # (a look at what he has done)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.30 + 0.10 * hit, 0.05, 0), Vector3(-0.28, 0, 0), 0.03)
			hand(p, "L", Vector3(-0.10, 0.93, -0.46))
			hand(p, "R", Vector3(0.12, 1.02, -0.44).lerp(Vector3(0.24, 1.46, -0.20), hit))
			hold(p, "mallet", "ForeR", grip(p), Vector3(-PI * 0.5 - 0.35, 0, 0))
		"low":                                                            # down on one knee, at something low
			var c := fposmod(t * 1.2, 1.0)
			CharacterRig.kneel_pose(p, smoothstep(0.0, 0.6, c) * (1.0 - smoothstep(0.64, 0.74, c)))
			hold(p, "mallet", "ForeR", grip(p), Vector3(-PI * 0.5 - 0.2, 0, 0))
		"saw":
			var s := sin(t * 5.2)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.42 - 0.05 * s, 0.10 * s, 0), Vector3(-0.15, 0, 0), 0.05)
			hand(p, "L", Vector3(-0.16, 0.88, -0.42))
			hand(p, "R", Vector3(0.13, 0.98 + 0.03 * s, -0.24 - 0.13 * s))
			level(p, "saw", "ForeR", grip(p), 0.0, Vector3(-0.35, 0.05, 0))
		"knead":
			var s := sin(t * 3.4)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.4, 0.4, Vector3(-0.34 - 0.10 * s, 0, 0), Vector3(-0.22, 0.1 * sin(t * 0.4), 0), 0.02)
			hand(p, "L", Vector3(-0.10, 0.95 - 0.03 * s, -0.36 - 0.07 * s))
			hand(p, "R", Vector3(0.10, 0.95 + 0.02 * s, -0.36 - 0.05 * s))
			before(p, "dough", Vector3(0, 0.875, -0.40 - 0.05 * s), Vector3(0, 0.2 * s, 0)).scale = Vector3(1.0 + 0.07 * s, 1.0 - 0.10 * s, 1.0 + 0.10 * s)
		"throw_pot":
			var a := t * 2.6
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.4, 0.4, Vector3(-0.30, 0, 0), Vector3(-0.28, 0, 0), 0.02)
			var up := 0.05 * sin(t * 0.8)
			hand(p, "L", Vector3(-0.09 + 0.01 * cos(a), 1.0 + up, -0.40 + 0.01 * sin(a)))
			hand(p, "R", Vector3(0.09 + 0.01 * cos(a), 1.0 + up, -0.40 + 0.01 * sin(a)))
			before(p, "pot", Vector3(0, 0.90, -0.42), Vector3(0, a * 2.0, 0)).scale = Vector3(1.0, 1.0 + up, 1.0)
		"weave", "twist":
			var s := sin(t * 2.2)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.4, 0.4, Vector3(-0.16, 0.16 * s, 0), Vector3(-0.15, 0.1 * s, 0))
			hand(p, "L", Vector3(-0.10 + 0.16 * minf(s, 0.0), 1.08, -0.42))
			hand(p, "R", Vector3(0.10 + 0.16 * maxf(s, 0.0), 1.08, -0.42))
			before(p, "cloth" if what == "weave" else "cord", Vector3(0.08 * s, 1.06, -0.45), Vector3(0, 0, 0) if what == "weave" else Vector3(t * 2.0, 0, 0))
		"sew", "mend":                                                    # a needle through, and drawn out
			var c := fposmod(t * 0.55, 1.0)
			var out := smoothstep(0.25, 0.7, c) * (1.0 - smoothstep(0.85, 1.0, c))
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.4, 0.4, Vector3(-0.12, 0, 0), Vector3(-0.30, 0.06, 0))
			var at := Vector3(-0.05, 1.16 if what == "sew" else 1.24, -0.32 if what == "sew" else -0.40)
			hand(p, "L", at + Vector3(-0.05, 0, 0))
			hand(p, "R", at + Vector3(0.05, 0.02, 0.02) + Vector3(0.22, 0.10, 0.12) * out)
			hold(p, "needle", "ForeR", grip(p), Vector3(0, 0.6, 0))
			var work: String = "netting" if what == "mend" else p.get("goods", "cloth")
			before(p, work if work in ["netting", "shoe"] else "cloth", at + Vector3(0.0, 0.0 if work == "shoe" else -0.02, -0.03), Vector3(0.25, -0.15, 0))
		"write":
			var w := fposmod(t * 0.21, 1.0)
			var dip := smoothstep(0.80, 0.86, w) * (1.0 - smoothstep(0.93, 1.0, w))
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.4, 0.4, Vector3(-0.24, 0, 0), Vector3(-0.32, 0.08, 0))
			hand(p, "L", Vector3(-0.10, 0.95, -0.36))
			before(p, "ledger", Vector3(-0.02, 0.985, -0.40), Vector3(0.22, 0, 0))
			hand(p, "R", Vector3(-0.02 + 0.13 * fposmod(w * 5.0, 1.0) + 0.004 * sin(t * 21.0), 1.045 + 0.006 * sin(t * 17.0), -0.37).lerp(Vector3(0.28, 1.09, -0.42), dip))
			level(p, "quill", "ForeR", grip(p), -0.01, Vector3(0, -0.5, -0.2))
		"lean":                                                           # both hands on the counter
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.17, sin(t * 0.3) * 0.08, 0), look + Vector3(0.12, 0, 0), 0.01)
			hand(p, "L", Vector3(-0.30, 1.0, -0.33))
			hand(p, "R", Vector3(0.30, 1.0 + 0.16 * talk, -0.33))
		"wipe":                                                           # a mug, dried round and round
			var a := t * 3.0
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.4, 0.4, Vector3(-0.05, 0, 0), look + Vector3(-0.15, 0, 0))
			hand(p, "L", Vector3(-0.05, 1.10, -0.31))
			hand(p, "R", Vector3(0.06 + 0.03 * cos(a), 1.12 + 0.02 * sin(a), -0.32))
			level(p, "mug", "ForeL", grip(p), -0.03, Vector3(0.3, 0, 0.2))
			level(p, "rag", "ForeR", grip(p), 0.0, Vector3(0.1 * cos(a), 0.5, 0.1 * sin(a)))
		"wares":                                                          # setting his goods to rights
			var c := t * 0.42
			var k := sin(c * TAU)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.4, 0.4, Vector3(-0.22 - 0.10 * absf(k), 0.18 * k, 0), Vector3(-0.22, 0.25 * k, 0))
			var at := Vector3(-0.17 * k, 1.0 + 0.10 * (1.0 - k * k), -0.43 + 0.02 * absf(k))          # (Stage 2.41: one thing in both hands, from here to there; they had gone about with nothing)
			var thing: String = p.get("goods", "parcel")
			var wide: float = {"pot": 0.095, "loaf": 0.115, "shoe": 0.05}.get(thing, 0.105)
			hand(p, "L", at + Vector3(-wide - 0.012, 0, 0.02))
			hand(p, "R", at + Vector3(wide + 0.012, 0, 0.02))
			before(p, thing, at - Vector3(0, 0.09 if thing == "pot" else 0.0, 0))
		"cry":                                                            # crying them
			var w := maxf(0.0, sin(t * 1.4))
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(0.02, 0.2 * sin(t * 0.5), 0), Vector3(0.10, 0.4 * sin(t * 0.5), 0))
			hand(p, "L", Vector3(-0.12, 1.47, -0.22))
			hand(p, "R", Vector3(0.38, 1.20 + 0.25 * w, -0.30))
		"pick":                                                           # at a stall: a hand out to this and that
			var c := fposmod(t * 0.16, 1.0)
			var out := smoothstep(0.05, 0.2, c) * (1.0 - smoothstep(0.45, 0.6, c))
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.4, Vector3(-0.05 - 0.20 * out, 0, 0), Vector3(-0.22, 0.3 * sin(t * 0.37), 0))
			hand(p, "R", Vector3(0.20, 0.86, -0.12).lerp(Vector3(0.14 + 0.10 * sin(t * 0.33), 1.0, -0.50), out))
			if out <= 0.02: arms_r(p, hang_r, 0.3)
		"think":                                                          # a hand to his chin
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.4, Vector3.ZERO, Vector3(-0.12, sin(t * 0.3) * 0.2, 0.04))
			hand(p, "L", Vector3(0.05, 1.06, -0.20))
			hand(p, "R", Vector3(0.045, 1.36, -0.17))
		"hips":                                                           # hands on his hips
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(0.03, sin(t * 0.3) * 0.08, 0), look)
			akimbo(p, "L")
			akimbo(p, "R")
		"clasp":
			CharacterRig.stand_pose(p, t, Vector3(0.18, 0, 0.32), Vector3(0.18, 0, -0.32), 1.25, 1.25, Vector3(0, sin(t * 0.3) * 0.1, 0), look)
		"behind":                                                         # hands behind his back
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(0.05, sin(t * 0.3) * 0.08, 0), look)
			hand(p, "L", Vector3(-0.04, 0.95, 0.19))
			hand(p, "R", Vector3(0.05, 0.93, 0.20))
		"brow":                                                           # the back of a hand over his brow, and his breath back
			var c := smoothstep(-0.3, 0.4, sin(t * 0.9))
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.06, 0, 0), Vector3(-0.10, 0, 0))
			akimbo(p, "L")
			if c > 0.02: hand(p, "R", Vector3(0.26, 0.9, -0.05).lerp(Vector3(0.10 + 0.05 * sin(t * 2.2), 1.56, -0.17), c))
		"speak":                                                          # among others, with the word
			var a := sin(t * 2.1)
			var b := sin(t * 1.3 + 1.0)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.03, 0.10 * b, 0), Vector3(0.03 * a, 0.2 * b, 0))
			hand(p, "R", Vector3(0.24, 1.06 + 0.12 * maxf(0.0, a), -0.30 - 0.06 * b))
			if int(p.id) % 2 == 0: hand(p, "L", Vector3(-0.24, 1.04 + 0.10 * maxf(0.0, b), -0.28))
		"sweep":
			var s := sin(t * 2.4)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.20, 0.22 * s, 0), Vector3(-0.25, 0.1 * s, 0), 0.02)
			var foot := Vector3(0.42 * s, 0.05, -0.62 + 0.06 * absf(s))
			var top := Vector3(-0.02 + 0.04 * s, 1.30, -0.20)
			var d := (top - foot).normalized()
			hand(p, "L", foot + d * 1.24)
			hand(p, "R", foot + d * 0.90)
			var it := hold(p, "broom", "Torso", Vector3.ZERO)
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis(Quaternion(Vector3.UP, d)), foot + d * 1.02)
		"draw":                                                           # water, from the well or the basin
			var c := t * 1.7
			var k := sin(c)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.28 - 0.05 * k, 0, 0), Vector3(-0.28, 0, 0), 0.02)
			hand(p, "L", Vector3(-0.05, 1.12 + 0.13 * k, -0.44))
			hand(p, "R", Vector3(0.05, 1.12 - 0.13 * k, -0.42))
			var it := hold(p, "jar", "Torso", Vector3.ZERO)
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis.IDENTITY, Vector3(0.44, 0.0, -0.16))
			before(p, "bucket", Vector3(0, 1.12 - 0.10 * absf(k), -0.44))
		"dip":                                                            # (Stage 2.41) at a fountain: a pail put down into the basin, and up with it
			var k := smoothstep(-0.4, 0.4, sin(t * 0.9))
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.12 - 0.34 * k, 0, 0), Vector3(-0.28, 0, 0), 0.02)
			var c := Vector3(0, 1.02 - 0.14 * k, -0.36 - 0.18 * k)
			hand(p, "L", c + Vector3(-0.12, 0, 0))
			hand(p, "R", c + Vector3(0.12, 0, 0))
			before(p, "pail", c, Vector3(-0.5 * k, 0, 0))
			var it := hold(p, "jar", "Torso", Vector3.ZERO)
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis.IDENTITY, Vector3(0.44, 0.0, -0.16))
		"scrub":
			var s := sin(t * 4.4)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.50 - 0.05 * s, 0, 0), Vector3(-0.10, 0.1 * sin(t * 0.5), 0), 0.04)
			hand(p, "L", Vector3(-0.09, 0.86, -0.46 - 0.10 * s))
			hand(p, "R", Vector3(0.09, 0.86, -0.46 + 0.10 * s))
			before(p, "linen", Vector3(0, 0.84, -0.49), Vector3(0.12 * s, 0.35 * s, 0))
			var it := hold(p, "washing", "Torso", Vector3.ZERO)
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.50, 0.0, -0.05))
		"fish":
			var tug := maxf(0.0, sin(t * 0.7) - 0.93) * 6.0
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(0.02 + 0.2 * tug, 0, 0), Vector3(-0.15, 0.15 * sin(t * 0.3), 0))
			var c := Vector3(0.10, 1.02 + 0.10 * tug, -0.30)
			hand(p, "R", c)
			hand(p, "L", c + Vector3(-0.06, -0.10, 0.16))
			var it := hold(p, "rod", "Torso", Vector3.ZERO)
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis(Vector3.RIGHT, 0.25 * tug), c)
		"guard":                                                          # his weapon grounded beside him
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.15, 0.3, Vector3(0.02, 0, 0), Vector3(0.02, 0.45 * sin(t * 0.23), 0))
			var c := Vector3(0.33, 1.08, -0.16)
			hand(p, "R", c)
			var it := hold(p, "halberd", "Torso", Vector3.ZERO)
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis.IDENTITY, Vector3(0.33, 1.05, -0.16))
		"toss":                                                           # a ball, up and caught again
			var c := fposmod(t * 0.85, 1.0)
			var fly := clampf((c - 0.25) / 0.6, 0.0, 1.0)
			var y := 0.62 * 4.0 * fly * (1.0 - fly)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.4, 0.4, Vector3(0.04 * y, 0, 0), Vector3(-0.12 + 0.55 * y, 0, 0), 0.03 * (1.0 - fly))
			var give := 0.10 * sin(clampf(c / 0.25, 0.0, 1.0) * PI)
			var at := Vector3(0, 1.05 - give, -0.30)
			hand(p, "L", at + Vector3(-0.08, -0.03, 0))
			hand(p, "R", at + Vector3(0.08, -0.03, 0))
			var it := hold(p, "ball", "Torso", Vector3.ZERO)
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis.IDENTITY, at + Vector3(0, 0.05 + y, 0))
		"hop":
			var h := absf(sin(t * 4.2))
			CharacterRig.pose(p, Vector3(0.3 + 0.6 * h, 0, -0.35 - 0.3 * h), Vector3(0.3 + 0.6 * h, 0, 0.35 + 0.3 * h), 0.25, 0.9, Vector3(-0.04, 0, 0), Vector3(0.05, 0.3 * sin(t), 0), 0.0, -0.4 * (1.0 - h) - 0.15, -1.5, 0.6, 0.6)
			(p.parts.Hips as Node3D).position.y += 0.17 * h
		_:
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.2, 0.2 + talk, Vector3(0, sin(t * 0.3) * 0.1, 0), look)
	fingers(p, what)


static func arms_r(p: Dictionary, a: Vector3, elbow: float) -> void:
	(p.parts.ArmR as Node3D).rotation = CharacterRig._hold(p, a, 1.0, elbow)
	(p.parts.ForeR as Node3D).rotation = Vector3(elbow, 0, 0)


## A hand on his hip, the elbow out.
static func akimbo(p: Dictionary, s: String) -> void:
	var e := -1.0 if s == "L" else 1.0
	(p.parts["Arm" + s] as Node3D).basis = Basis(Vector3.BACK, e * 0.72) * Basis(Vector3.UP, e * 1.25) * Basis(Vector3.RIGHT, -0.10)
	(p.parts["Fore" + s] as Node3D).rotation = Vector3(1.55, 0, 0)


## Seated: a mug to his lips now and then, hands in the lap in church.
static func seated(p: Dictionary, what: String, t: float, talk := 0.0) -> void:
	CharacterRig.sit_pose(p, t, talk)
	match what:
		"drink":
			var c := fposmod(t * 0.075, 1.0)
			var up := smoothstep(0.0, 0.10, c) * (1.0 - smoothstep(0.20, 0.30, c))
			var rest := Vector3(0.17, 0.72, -0.34)
			hand(p, "R", rest.lerp(Vector3(0.03, 1.02, -0.19), up))
			(p.parts.Head as Node3D).rotation.x += 0.22 * up
			level(p, "mug", "ForeR", grip(p), -0.03, Vector3(-0.9 * smoothstep(0.7, 1.0, up), -0.4, 0))
			CharacterRig.hand(p, "R", "grip")
		"pray":
			(p.parts.Head as Node3D).rotation = Vector3(-0.38, 0, 0)
			(p.parts.Torso as Node3D).rotation.x = -0.12
			hand(p, "L", Vector3(-0.025, 0.80, -0.24))
			hand(p, "R", Vector3(0.025, 0.80, -0.24))
			CharacterRig.hand(p, "LR", "flat")
