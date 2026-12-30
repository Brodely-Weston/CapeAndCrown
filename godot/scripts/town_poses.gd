class_name TownPoses
extends RefCounted
## Stage 2.36: what the townsfolk do with their hands, and what they hold in them (scripts/hand_props.gd). Townsfolk decides what somebody is about ("doing");
## here he is given the posture for it. Places are in his own measure: his feet at 0, -Z before him, some 1.7 high.

const LOADS := {"crate": Vector3(0.44, 0.32, 0.32), "keg": Vector3(0.32, 0.42, 0.32), "sack": Vector3(0.32, 0.25, 0.78), "washing": Vector3(0.43, 0.17, 0.43)}


# ------------------------------------------------------------------ hands
## His hand to that place, as far as his arm reaches.
static func hand(p: Dictionary, s: String, to: Vector3, pole := Vector3(0.30, -1.0, 0.25)) -> void:
	Limbs.place(p, s, _trunk(p).affine_inverse() * to, Vector3(pole.x * (-1.0 if s == "L" else 1.0), pole.y, pole.z))


## A place by his face, wherever he has it: from the middle of the head at the height of the chin, in the head's own space (its size reckoned in), given in his own.
static func at_face(p: Dictionary, at: Vector3) -> Vector3:
	return _trunk(p) * ((p.parts.Head as Node3D).transform * (at * float(p.g)))


## Something in his hand (or on another part of him) for as long as he goes on asking for it; put away otherwise (put_away).
static func hold(p: Dictionary, name: String, part: String, at: Vector3, turn := Vector3.ZERO) -> Node3D:
	var kit: Dictionary = p.get_or_add("in_hand", {})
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
	p.get_or_add("in_hand_on", {})[name] = true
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


## Stage 2.62: a tool in his right hand, its head pointing that way in his own space (it had been fixed square to his forearm, and at the top of a blow went into his face).
static func tool(p: Dictionary, name: String, to: Vector3) -> void:
	var it := hold(p, name, "ForeR", grip(p))
	it.global_basis = (p.node as Node3D).global_basis * Basis(Quaternion(Vector3.UP, to.normalized()))


static func grip(p: Dictionary) -> Vector3:
	return Vector3(0, -float(p.fore) * 0.86, -0.015)


## Stage 2.46: what is held in both hands: those are not to be pushed off it by a wall or a neighbour (Limbs.hold: p.busy).
const BOTH := ["mop", "broom", "crate", "dough", "pot", "cloth", "cord", "netting", "shoe", "ledger", "parcel", "loaf", "bucket", "pail", "linen", "rod", "tray", "coil", "basket", "washing"]

static func put_away(p: Dictionary) -> void:
	if not p.has("in_hand"): return
	var on: Dictionary = p.get("in_hand_on", {})
	for k: String in p.in_hand: (p.in_hand[k] as Node3D).visible = on.has(k)
	p.busy = "LR" if on.keys().any(func(k: String) -> bool: return k in BOTH) else ""
	on.clear()


## Stage 2.38: what the fingers do in each of these: his left hand, his right, and how far each is turned (CharacterRig.HANDS).
const FINGERS := {
	"hammer": ["top", "grip"], "mallet": ["top", "grip"], "low": ["top", "grip"], "saw": ["top", "grip"], "knead": ["fist", "fist", 1.4, 1.4], "throw_pot": ["cup", "cup"],
	"weave": ["pinch", "pinch"], "twist": ["rope", "rope"], "sew": ["pinch", "pinch"], "mend": ["pinch", "pinch"], "write": ["under", "pinch"], "lean": ["top", "top"], "wipe": ["grip", "grip"], "wares": ["cup", "cup", 0.9, 0.9],
	"cry": ["cup", "flat"], "pick": ["easy", "pinch"], "think": ["under", "chin"], "hips": ["hip", "hip"], "behind": ["cup", "cup"], "clasp": ["cup", "cup", 0.9, 0.9], "swab": ["grip", "grip", 0.5, 0.5], "lookout": ["easy", "brow"], "repair": ["pinch", "grip"], "coil": ["grip", "rope"], "load": ["side", "side"], "brow": ["hip", "brow"], "speak": ["easy", "wave"],
	"sweep": ["grip", "grip", 0.5, 0.5], "draw": ["rope", "rope"], "dip": ["side", "side"], "scrub": ["grip", "grip", 1.3, 1.3], "fish": ["grip", "grip", 0.4, 0.4], "guard": ["easy", "grip"], "toss": ["under", "under"], "hop": ["easy", "easy"],
	"yawn": ["easy", "flat"], "stretch": ["fist", "fist"], "slump": ["easy", "easy"], "fidget": ["pinch", "pinch"], "gaze": ["cup", "cup"], "kick": ["cup", "cup"], "dance": ["fist", "fist"],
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
		"basket":                                                         # (Stage 2.62: by its handle, at his side and clear of his skirts; it had hung in the air about his forearm)
			var out := maxf(float(p.girth.z) + 0.125, 0.345 if p.sex == "W" else 0.315)
			var at := Vector3(-out, 0.815 + 0.006 * sin(t * 6.0), -0.05 + 0.015 * sin(t * 3.0))
			hand(p, "L", at, Vector3(0.6, -0.2, 1.0))
			CharacterRig.hand(p, "L", "grip")
			before(p, "basket", (p.node as Node3D).global_transform.affine_inverse() * ((p.parts.ForeL as Node3D).global_transform * grip(p)) - Vector3(0, 0.340, 0), Vector3(0, PI * 0.5, 0.05 * sin(t * 3.0))).scale = Vector3(1.08, 1.0, 0.66)
		"washing":                                                        # (.. and this before him, in both hands)
			var x := _trunk(p) * laden_at(p, what)
			before(p, what, Vector3.ZERO).global_transform = (p.node as Node3D).global_transform * x
			grasp(p, what, x, false)
		"jar":
			if p.sex == "W":                                          # on her head, one hand up to it
				var top := crown(p)
				level(p, "jar", "Head", Vector3(0, top, 0.01))
				(p.parts.Head as Node3D).rotation = Vector3.ZERO
				hand(p, "R", (p.parts.Hips as Node3D).transform * (p.parts.Torso as Node3D).transform * ((p.parts.Head as Node3D).position + Vector3(0.13, top + 0.07, -0.02)))
				CharacterRig.hand(p, "R", "side")
			else:                                                     # on his shoulder
				var sh: Vector3 = (p.parts.ArmR as Node3D).position
				hold(p, "jar", "Torso", sh + Vector3(0.075, 0.05, 0.05), Vector3(0.15, 0, -0.26))
				hand(p, "R", (p.parts.Hips as Node3D).transform * (p.parts.Torso as Node3D).transform * (sh + Vector3(0.150, 0.20, -0.125)))
				CharacterRig.hand(p, "R", "cup")
		"halberd":
			var up := 0.03 * sin(t * 3.0)
			(p.parts.ArmR as Node3D).rotation = Vector3(0.42 + up, 0, 0.20)
			(p.parts.ForeR as Node3D).rotation = Vector3(1.15, 0, 0)
			Limbs.own(p)
			var h := level(p, "halberd", "ForeR", grip(p), 0.0, Vector3(-0.10, 0, -0.05))
			var low: float = ((p.node as Node3D).global_transform.affine_inverse() * (h.global_transform * Vector3(0, -1.05, 0))).y
			h.global_position += h.global_basis.y * maxf(0.0, 0.06 - low)                             # (clear of the ground: held so much lower down)
			CharacterRig.hand(p, "R", "grip")
		"lantern":                                                        # (Stage 2.65: before him, to see by)
			(p.parts.ArmL as Node3D).rotation = Vector3(0.62 + 0.03 * sin(t * 3.0), 0, -0.22)
			(p.parts.ForeL as Node3D).rotation = Vector3(0.72, 0, 0)
			Limbs.own(p)
			var it := level(p, "lantern", "ForeL", grip(p), 0.0, Vector3(0.05 * sin(t * 3.0), 0, 0.04 * sin(t * 2.3)))
			CharacterRig.hand(p, "L", "grip")
			if it.get_child_count() == 0:
				var o := OmniLight3D.new()
				o.light_color = Color(1.0, 0.74, 0.42)
				o.light_energy = 1.1
				o.omni_range = 7.0
				o.distance_fade_enabled = true
				o.distance_fade_begin = 45.0
				o.distance_fade_length = 15.0
				o.position.y = -0.2
				it.add_child(o)
		"tray":
			var c := Vector3(0, 1.02, -0.34)
			hand(p, "L", c + Vector3(-0.15, -0.052, 0.05))
			hand(p, "R", c + Vector3(0.15, -0.052, 0.05))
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


# ------------------------------------------------------------------ on board (Stage 2.46: these are the sailors' own; scripts/crew.gd. The mop had hung from an upper arm, and went through the deck)
## The mop in both his hands and its head on the planks, whatever his legs are doing. deck: how much higher the deck is where the mop is than under his feet.
static func swab(p: Dictionary, t: float, deck := 0.0) -> void:
	var s := sin(t * 1.5)                                                 # (an unhurried sweep, about once every four seconds)
	(p.parts.Torso as Node3D).rotation = Vector3(-0.22, -0.22 * s, 0)
	(p.parts.Head as Node3D).rotation = Vector3(-0.24, -0.08 * s, 0)
	var foot := Vector3(0.34 * s, deck, -0.80 + 0.07 * absf(s))
	var top := Vector3(0.03 + 0.05 * s, 1.30, -0.27)
	var d := (top - foot).normalized()
	hand(p, "L", foot + d * 1.18)
	hand(p, "R", foot + d * 0.84)
	CharacterRig.hand(p, "LR", "grip", 0.5)
	before(p, "mop", foot).global_transform = (p.node as Node3D).global_transform * Transform3D(Basis(Quaternion(Vector3.UP, d)), foot)
	before(p, "swab", foot, Vector3(0, 0.5 * s, 0))


## A chest in his arms, as the stevedores have theirs.
static func load_up(p: Dictionary) -> void:
	var x := _trunk(p) * laden_at(p, "crate")
	hold(p, "crate", "Torso", Vector3.ZERO).global_transform = (p.node as Node3D).global_transform * x
	grasp(p, "crate", x, false)


# ------------------------------------------------------------------ at work, and at leisure
## A few of these go on by themselves at a table or a bench some 0.9 high before him.
static func act(p: Dictionary, what: String, t: float, talk := 0.0) -> void:
	var r := Vector3.ZERO
	var look := Vector3(-0.05, sin(t * 0.45) * 0.3, 0)
	var hang_l := Vector3(0.08, 0, 0.12)
	var hang_r := Vector3(0.08 + talk * 0.3, 0, -0.12)
	if what in ["behind", "hips", "gaze", "kick"] and p.look.wear.get("over", {}).get("id", "") in CharacterRig.CLOAKS: what = "clasp"
	match what:
		"hammer", "mallet":
			var c := fposmod(t * 1.15, 1.0)
			var hit := smoothstep(0.0, 0.62, c) * (1.0 - smoothstep(0.66, 0.76, c))
			if fposmod(t * 0.115, 1.0) > 0.78: hit = 0.0                 # (a look at what he has done)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.30 + 0.10 * hit, 0.05, 0), Vector3(-0.28, 0, 0), 0.03)
			hand(p, "L", Vector3(-0.10, 0.93, -0.46))
			hand(p, "R", Vector3(0.12, 1.02, -0.44).lerp(Vector3(0.29, 1.40, -0.24), hit))
			tool(p, "mallet", Vector3(-0.12, -0.05, -1.0).lerp(Vector3(0.10, 1.0, -0.12), hit))
		"low", "repair":                                                  # down on one knee, driving a nail into something low before him
			var c := fposmod(t * (1.2 if what == "low" else 0.55), 1.0)
			var up := smoothstep(0.0, 0.6, c) * (1.0 - smoothstep(0.64, 0.74, c))
			CharacterRig.kneel_pose(p, 0.0)
			(p.parts.Torso as Node3D).rotation = Vector3(-0.42 + 0.12 * up, 0.10 + 0.12 * up, 0)
			(p.parts.Head as Node3D).rotation = Vector3(-0.22, -0.08, 0)
			var nail := Vector3(-0.02, 0.52, -0.50)
			hand(p, "L", nail + Vector3(-0.05, 0, 0.02), Vector3(0.9, -0.5, 0.3))
			hand(p, "R", Vector3(0.10, 0.60, -0.36).lerp(Vector3(0.27, 0.94, -0.26), up), Vector3(0.9, -0.6, 0.4))
			tool(p, "mallet" if what == "low" else "hammer", Vector3(-0.35, -0.12, -1.0).lerp(Vector3(0.10, 1.0, -0.25), up))
		"swab":
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3)
			swab(p, t)
		"haul":                                                           # hand over hand on a halyard: up to a new hold, open, and down with it to the chest, shut (a pull about every 3.5 s)
			var c := t * 1.8
			var l := 0.5 + 0.5 * sin(c)
			var q := 0.5 + 0.5 * sin(c + PI)
			CharacterRig.pose(p, hang_l, hang_r, 0.25, -0.15, Vector3(-0.10 + 0.04 * sin(c * 2.0), 0.10 * sin(c), 0), Vector3(0.22, 0, 0), 0.0, -0.25, -0.1)
			var line := Vector3(0, 0, -0.285)
			hand(p, "L", line + Vector3(-0.015, 1.12 + 0.62 * l, 0.02 - 0.02 * l), Vector3(0.7, -1.0, 0.1))
			hand(p, "R", line + Vector3(0.015, 1.12 + 0.62 * q, 0.02 - 0.02 * q), Vector3(0.7, -1.0, 0.1))
			CharacterRig.hand(p, "L", "rope" if cos(c) < 0.0 else "cup")
			CharacterRig.hand(p, "R", "rope" if cos(c) > 0.0 else "cup")
		"lookout":                                                        # shading his eyes
			var scan := sin(t * 0.5) * 0.7
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.2, 0.2, Vector3(0, scan * 0.3, 0), Vector3(-0.02, scan * 0.6, 0))
			hand(p, "R", at_face(p, Vector3(0.075, 0.175, -0.150)), Vector3(1.0, -0.45, 0.0))
		"coil":                                                           # the coil on his left hand, the right laying one turn after another on it
			var a := t * 1.6
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.14, 0.08 * sin(a), 0), Vector3(-0.30, 0.10, 0), 0.02)
			var c := Vector3(-0.09, 1.08, -0.36)
			hand(p, "L", c)
			var at := c + Vector3(0.14 + 0.13 * cos(a), -0.08 + 0.17 * sin(a), 0.02)
			hand(p, "R", at)
			before(p, "coil", c, Vector3(0, 0.25, 0))
			var it := before(p, "bight", c)                               # (what is being laid on, from hand to hand)
			var d := at - c
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis(Quaternion(Vector3.DOWN, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1)), c)
		"load":                                                           # a chest of something, before him
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3)
			load_up(p)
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
			before(p, "cloth" if what == "weave" else "cord", Vector3(0.08 * s, 1.06, -0.45), Vector3(0, 0, 0) if what == "weave" else Vector3(0.12 * sin(t * 2.0), 0, 0))
		"sew", "mend":                                                    # a needle through, and drawn out
			var c := fposmod(t * 0.55, 1.0)
			var out := smoothstep(0.25, 0.7, c) * (1.0 - smoothstep(0.85, 1.0, c))
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.4, 0.4, Vector3(-0.12, 0, 0), Vector3(-0.30, 0.06, 0))
			var at := Vector3(-0.05, 1.16 if what == "sew" else 1.24, -0.32 if what == "sew" else -0.40)
			hand(p, "L", at + Vector3(-0.05, 0, 0))
			hand(p, "R", at + Vector3(0.05, 0.02, 0.02) + Vector3(0.22, 0.10, 0.12) * out)
			hold(p, "needle" if what == "mend" else "thread", "ForeR", grip(p), Vector3(0, 0.6, 0))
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
			hand(p, "L", at_face(p, Vector3(-0.115, 0.010, -0.165)), Vector3(0.8, -1.0, 0.1))
			hand(p, "R", Vector3(0.38, 1.20 + 0.25 * w, -0.30))
		"pick":                                                           # at a stall: a hand out to this and that
			var c := fposmod(t * 0.16, 1.0)
			var out := smoothstep(0.05, 0.2, c) * (1.0 - smoothstep(0.45, 0.6, c))
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.4, Vector3(-0.05 - 0.20 * out, 0, 0), Vector3(-0.22, 0.3 * sin(t * 0.37), 0))
			hand(p, "R", Vector3(0.20, 0.86, -0.12).lerp(Vector3(0.14 + 0.10 * sin(t * 0.33), 1.0, -0.50), out))
			if out <= 0.02: arms_r(p, hang_r, 0.3)
		"think":                                                          # a hand to his chin
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.4, Vector3.ZERO, Vector3(-0.12, sin(t * 0.3) * 0.2, 0.04))
			hand(p, "R", at_face(p, Vector3(0.015, -0.040, -0.165)), Vector3(0.35, -1.0, -0.25))
			var e := _trunk(p) * ((p.parts.ArmR as Node3D).transform * (p.parts.ForeR as Node3D).position)       # (and the other under that elbow)
			hand(p, "L", e + Vector3(-0.035, -0.045, -0.045))
		"hips":                                                           # hands on his hips
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(0.03, sin(t * 0.3) * 0.08, 0), look)
			akimbo(p, "L")
			akimbo(p, "R")
		"clasp":
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(0, sin(t * 0.3) * 0.1, 0), look)
			var c := _trunk(p) * Vector3(0, -0.03, -(float(p.girth.w) + 0.055))                          # (one in the other, before his belt)
			hand(p, "L", c + Vector3(-0.030, -0.012, -0.012))
			hand(p, "R", c + Vector3(0.030, 0.012, 0.0))
		"behind":                                                         # hands behind his back
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(0.05, sin(t * 0.3) * 0.08, 0), look)
			hand(p, "L", _trunk(p) * Vector3(-0.03, -0.09, float(p.girth.w) + 0.055), Vector3(0.8, -0.3, 0.9))
			hand(p, "R", _trunk(p) * Vector3(0.04, -0.11, float(p.girth.w) + 0.075), Vector3(0.8, -0.3, 0.9))
		"brow":                                                           # the back of a hand over his brow, and his breath back
			var c := smoothstep(-0.3, 0.4, sin(t * 0.9))
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.06, 0, 0), Vector3(-0.10, 0, 0))
			akimbo(p, "L")
			if c > 0.02: hand(p, "R", Vector3(0.26, 0.9, -0.05).lerp(at_face(p, Vector3(0.045 + 0.05 * sin(t * 2.2), 0.150, -0.155)), c), Vector3(1.0, -0.7, 0.0))
		"speak":                                                          # among others, with the word
			var a := sin(t * 2.1)
			var b := sin(t * 1.3 + 1.0)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.03, 0.10 * b, 0), Vector3(0.03 * a, 0.2 * b, 0))
			hand(p, "R", Vector3(0.24, 1.06 + 0.12 * maxf(0.0, a), -0.30 - 0.06 * b))
			if int(p.id) % 2 == 0: hand(p, "L", Vector3(-0.24, 1.04 + 0.10 * maxf(0.0, b), -0.28))
		"sweep":
			var s := sin(t * 2.4)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.20, -0.22 * s, 0), Vector3(-0.25, -0.1 * s, 0), 0.02)
			var foot := Vector3(0.42 * s, 0.05, -0.70 + 0.06 * absf(s))
			var top := Vector3(0.03 + 0.05 * s, 1.31, -0.27)
			var d := (top - foot).normalized()
			hand(p, "L", foot + d * 1.24)
			hand(p, "R", foot + d * 0.90)
			var it := hold(p, "broom", "Torso", Vector3.ZERO)
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis(Quaternion(Vector3.UP, d)), foot + d * 1.02)
		"draw":                                                           # water, from the well or the basin
			var c := t * 1.7
			var k := sin(c)
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(-0.28 - 0.05 * k, 0, 0), Vector3(-0.28, 0, 0), 0.02)
			hand(p, "L", Vector3(-0.02, 1.12 + 0.13 * k, -0.38))
			hand(p, "R", Vector3(0.02, 1.12 - 0.13 * k, -0.37))
			var it := hold(p, "jar", "Torso", Vector3.ZERO)
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis.IDENTITY, Vector3(0.44, 0.0, -0.16))
			before(p, "bucket", Vector3(0, 1.12 - 0.10 * absf(k), -0.385))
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
			var c := Vector3(0, 0.86, -0.47 - 0.05 * s)
			var turn := Basis(Vector3.UP, 0.45 * s)                       # (an end in each hand)
			hand(p, "L", c + turn * Vector3(-0.125, 0.015, 0.0))
			hand(p, "R", c + turn * Vector3(0.125, 0.015, 0.0))
			before(p, "linen", c, Vector3(0, 0.45 * s, 0))
			var it := hold(p, "washing", "Torso", Vector3.ZERO)
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.50, 0.0, -0.05))
		"fish":
			var tug := maxf(0.0, sin(t * 0.7) - 0.93) * 6.0
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.3, 0.3, Vector3(0.02 + 0.2 * tug, 0, 0), Vector3(-0.15, 0.15 * sin(t * 0.3), 0))
			var c := Vector3(maxf(0.19, float(p.girth.z) + 0.03), 0.98 + 0.10 * tug, -0.27)               # (Stage 2.62: its butt goes by his hip, not into his belly)
			hand(p, "R", c)
			var rod := Basis(Vector3.UP, 0.42) * Basis(Vector3.RIGHT, 0.25 * tug)
			hand(p, "L", c + rod * Vector3(0, 0.127, -0.168))
			var it := hold(p, "rod", "Torso", Vector3.ZERO)
			it.global_transform = (p.node as Node3D).global_transform * Transform3D(rod, c)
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
		# ---- Stage 2.54: what people do with themselves by what sort of people they are (scripts/personality.gd)
		"yawn":                                                           # a hand to his mouth, the head going back, and then for a while only heavy lids
			var c := fposmod(t * 0.13, 1.0)
			var y := smoothstep(0.0, 0.14, c) * (1.0 - smoothstep(0.30, 0.42, c))
			CharacterRig.stand_pose(p, t * 0.7, hang_l, hang_r, 0.15, 0.2, Vector3(-0.08 + 0.12 * y, 0, 0), Vector3(-0.16 + 0.36 * y, 0.10 * sin(t * 0.3), 0.05), 0.02)
			hand(p, "R", Vector3(0.24, 0.72, -0.02).lerp(at_face(p, Vector3(0.02, 0.035, -0.155)), y), Vector3(0.8, -1.0, 0.1))
			if y > 0.4: p["gape"] = y
		"stretch":                                                        # both arms up over his head, and down again
			var c := fposmod(t * 0.11, 1.0)
			var y := smoothstep(0.05, 0.25, c) * (1.0 - smoothstep(0.45, 0.62, c))
			CharacterRig.stand_pose(p, t, Vector3(0.08 + 2.75 * y, 0, 0.12 + 0.18 * y), Vector3(0.08 + 2.75 * y, 0, -0.12 - 0.18 * y), 0.2 + 0.35 * y, 0.2 + 0.35 * y, Vector3(0.13 * y, 0.12 * sin(t * 1.3) * y, 0.06 * sin(t * 0.9) * y), Vector3(0.16 * y, 0, 0))
		"slump":                                                          # everything hanging: head, shoulders, arms
			var s := sin(t * 0.5)
			CharacterRig.stand_pose(p, t * 0.6, Vector3(0.20 + 0.03 * s, 0, 0.06), Vector3(0.20 - 0.03 * s, 0, -0.06), 0.05, 0.05, Vector3(-0.17 - 0.02 * s, 0, 0.02 * s), Vector3(-0.27, 0.16 * sin(t * 0.21), 0.04), 0.03)
		"sulk":                                                           # .. and arms folded over it, looking at the ground
			_folded(p, t, Vector3(-0.14, 0, 0), Vector3(-0.34, 0.25 * sin(t * 0.17), 0))
		"crossed":
			_folded(p, t, Vector3(0.03, 0, 0), Vector3(0.0, 0.40 * sin(t * 0.27), 0))
		"lean_back":                                                      # arms folded, weight back on his heels, the head on one side
			_folded(p, t, Vector3(0.09, 0.08 * sin(t * 0.3), 0), Vector3(0.05, 0.22, 0.12))
		"fidget":                                                         # his fingers at each other, a look this way, a look that way
			var s := sin(t * 3.1)
			var dart := signf(sin(t * 0.43)) * smoothstep(0.2, 0.6, absf(sin(t * 0.43)))
			CharacterRig.stand_pose(p, t * 1.4, hang_l, hang_r, 0.4, 0.4, Vector3(-0.07, 0.10 * dart, 0), Vector3(-0.10, 0.55 * dart, 0))
			hand(p, "L", Vector3(-0.030 + 0.015 * s, 0.98 + 0.010 * s, -0.235))
			hand(p, "R", Vector3(0.030 + 0.015 * s, 0.985 - 0.012 * s, -0.250))
		"gaze":                                                           # looking up at the gulls and the clouds
			CharacterRig.stand_pose(p, t * 0.8, hang_l, hang_r, 0.15, 0.15, Vector3(0.05, 0.12 * sin(t * 0.2), 0), Vector3(0.30 + 0.05 * sin(t * 0.33), 0.55 * sin(t * 0.17), 0.05))
			hand(p, "L", Vector3(-0.05, 0.93, 0.19 + _broad(p)), Vector3(0.8, -0.4, 0.8))
			hand(p, "R", Vector3(0.05, 0.95, 0.20 + _broad(p)), Vector3(0.8, -0.4, 0.8))
		"wave":                                                           # to somebody across the street, and then he looks after him
			var c := fposmod(t * 0.16, 1.0)
			var y := smoothstep(0.0, 0.08, c) * (1.0 - smoothstep(0.34, 0.44, c))
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.2, 0.2, Vector3(0.02 * y, -0.08 * y, -0.04 * y), Vector3(0.06 * y, 0.25 * sin(t * 0.4), 0))
			hand(p, "R", Vector3(0.24, 0.76, -0.03).lerp(Vector3(0.44 + 0.08 * sin(t * 7.5), 1.62, -0.14), y), Vector3(1.0, -0.9, 0.2))
			if y > 0.5: CharacterRig.hand(p, "R", "flat")
		"dance":                                                          # to a tune in his own head: from foot to foot, the elbows going with it
			var b := t * 3.4
			var s := sin(b)
			CharacterRig.stand_pose(p, t, Vector3(0.55 + 0.25 * s, 0, 0.32), Vector3(0.55 - 0.25 * s, 0, -0.32), 1.25, 1.25, Vector3(-0.03, 0.17 * s, 0.05 * s), Vector3(0.05, -0.12 * s, 0.07 * sin(b * 0.5)), 0.018 + 0.022 * absf(cos(b)))
			(p.parts.Hips as Node3D).rotation.z += 0.055 * s
			(p.parts.Hips as Node3D).position.x += 0.028 * s
		"bounce":                                                         # he can't stand still: up on his toes and down again
			var b := absf(sin(t * 3.0)) * (0.45 + 0.55 * smoothstep(-0.2, 0.3, sin(t * 0.7)))
			CharacterRig.stand_pose(p, t, Vector3(0.12 + 0.20 * b, 0, 0.16), Vector3(0.12 + 0.20 * b, 0, -0.16), 0.4 + 0.3 * b, 0.4 + 0.3 * b, Vector3(-0.02, 0.10 * sin(t * 1.1), 0), Vector3(0.05, 0.40 * sin(t * 0.9), 0), 0.03 * (1.0 - b))
			(p.parts.Hips as Node3D).position.y += 0.030 * b
		"kick":                                                           # hands behind him, kicking at a stone that isn't there
			var c := fposmod(t * 0.42, 1.0)
			var k := sin(clampf((c - 0.1) / 0.45, 0.0, 1.0) * PI)
			CharacterRig.pose(p, hang_l, hang_r, 0.0, 0.50 * k - 0.05, Vector3(-0.06, 0.10 * sin(t * 0.4), 0), Vector3(-0.30, 0.15 * sin(t * 0.4), 0), 0.0, -0.05, -0.30 * k - 0.05)
			hand(p, "L", Vector3(-0.05, 0.93, 0.19 + _broad(p)), Vector3(0.8, -0.4, 0.8))
			hand(p, "R", Vector3(0.05, 0.95, 0.20 + _broad(p)), Vector3(0.8, -0.4, 0.8))
		"hop":
			var h := absf(sin(t * 4.2))
			CharacterRig.pose(p, Vector3(0.3 + 0.6 * h, 0, -0.35 - 0.3 * h), Vector3(0.3 + 0.6 * h, 0, 0.35 + 0.3 * h), 0.25, 0.9, Vector3(-0.04, 0, 0), Vector3(0.05, 0.3 * sin(t), 0), 0.0, -0.4 * (1.0 - h) - 0.15, -1.5, 0.6, 0.6)
			(p.parts.Hips as Node3D).position.y += 0.17 * h
		_:
			CharacterRig.stand_pose(p, t, hang_l, hang_r, 0.2, 0.2 + talk, Vector3(0, sin(t * 0.3) * 0.1, 0), look)
	fingers(p, what)


static func _broad(p: Dictionary) -> float: return maxf(0.0, float(p.girth.z) - 0.14)


## Standing with his arms folded on his chest.
static func _folded(p: Dictionary, t: float, torso: Vector3, head: Vector3) -> void:
	CharacterRig.stand_pose(p, t, Vector3(0.4, 0, 0.1), Vector3(0.4, 0, -0.1), 1.6, 1.6, torso, head)
	var br := 0.006 * sin(t * 1.5)
	var out := maxf(0.0, float(p.girth.z) - 0.14) if p.has("girth") else 0.0
	hand(p, "L", Vector3(0.050, 1.13 + br, -0.215 - out), Vector3(1.0, -0.75, -0.15))
	hand(p, "R", Vector3(-0.045, 1.185 + br, -0.245 - out), Vector3(1.0, -0.65, -0.15))
	CharacterRig.hand(p, "LR", "cup")


# ------------------------------------------------------------------ Stage 2.54: jumping and climbing (the captain: player.gd; townsfolk.gd)
## In the air. up: 1 going up .. -1 coming down; `near` the ground his legs reach for it.
static func leap(p: Dictionary, up: float, t: float) -> void:
	var a := clampf(up, -1.0, 1.0)
	var tuck := 1.0 - absf(a) * 0.55
	CharacterRig.pose(p, Vector3(0.55 + 0.45 * a, 0, 0.45 - 0.15 * a), Vector3(0.55 + 0.45 * a, 0, -0.45 + 0.15 * a), 0.80 * tuck, 0.15 * tuck, Vector3(-0.12, 0, 0), Vector3(0.04 + 0.08 * a, 0, 0), 0.0, -0.95 * tuck, -0.95 * tuck, 0.75, 0.75, false)


## Up over an edge that stands `high` metres above where he was. u: 0 his hands on it .. 1 standing on it; at: how far up his feet are (metres).
static func climb(p: Dictionary, u: float, high: float, at: float) -> void:
	var edge := high - at                                                  # where the edge is now, from his feet
	var push := smoothstep(0.35, 0.75, u)
	var over := smoothstep(0.55, 1.0, u)
	var knee := sin(clampf(u, 0.0, 1.0) * PI)
	var leg := smoothstep(0.30, 0.62, u) * (1.0 - over)                    # the left knee comes up onto it, the right leg follows
	CharacterRig.pose(p, Vector3(0.6 * (1.0 - over), 0, 0.2), Vector3(0.6 * (1.0 - over), 0, -0.2), 1.45 * leg + 0.30 * knee * (1.0 - push), 0.55 * sin(clampf((u - 0.55) / 0.45, 0.0, 1.0) * PI) - 0.12 * knee,
		Vector3(-0.15 * knee - 0.42 * push * (1.0 - over), 0.06 * sin(u * 9.0) * (1.0 - over), 0), Vector3(0.22 * knee, 0, 0), 0.0, -1.75 * leg - 0.5 * knee * (1.0 - push), -0.75 * knee, 0.6 * (1.0 - over) + 0.15, 0.6 * (1.0 - over) + 0.15, u >= 0.97)
	if u < 0.86:
		var y := clampf(edge + 0.03, 0.35, 1.95)
		hand(p, "L", Vector3(-0.21, y, -0.40 + 0.20 * push), Vector3(0.9, -0.5 + push, 0.4))
		hand(p, "R", Vector3(0.21, y, -0.40 + 0.20 * push), Vector3(0.9, -0.5 + push, 0.4))
		CharacterRig.hand(p, "LR", "flat")


static func arms_r(p: Dictionary, a: Vector3, elbow: float) -> void:
	(p.parts.ArmR as Node3D).rotation = CharacterRig._hold(p, a, 1.0, elbow)
	(p.parts.ForeR as Node3D).rotation = Vector3(elbow, 0, 0)


## A hand on his hip, the elbow out.
static func akimbo(p: Dictionary, s: String) -> void:
	hand(p, s, _trunk(p) * Vector3((-1.0 if s == "L" else 1.0) * (float(p.girth.z) + 0.012), -0.055, -0.045), Vector3(1.0, -0.1, 0.45))


## Seated: a mug to his lips now and then, hands in the lap in church.
static func seated(p: Dictionary, what: String, t: float, talk := 0.0) -> void:
	CharacterRig.sit_pose(p, t, talk)
	match what:
		"drink":
			var c := fposmod(t * 0.075, 1.0)
			var up := smoothstep(0.0, 0.10, c) * (1.0 - smoothstep(0.20, 0.30, c))
			var rest := Vector3(0.17, 0.72, -0.34)
			hand(p, "R", rest.lerp(at_face(p, Vector3(0.030, -0.010, -0.175)), up), Vector3(0.6, -1.0, 0.0))
			(p.parts.Head as Node3D).rotation.x += 0.22 * up
			level(p, "mug", "ForeR", grip(p), -0.03, Vector3(-0.9 * smoothstep(0.7, 1.0, up), -0.4, 0))
			CharacterRig.hand(p, "R", "grip")
		"pray":
			(p.parts.Head as Node3D).rotation = Vector3(-0.38, 0, 0)
			(p.parts.Torso as Node3D).rotation.x = -0.12
			hand(p, "L", Vector3(-0.025, 0.80, -0.24))
			hand(p, "R", Vector3(0.025, 0.80, -0.24))
			CharacterRig.hand(p, "LR", "flat")


# ------------------------------------------------------------------ Stage 2.64: on the floor
## Sitting on a carpet or a cushion with his legs crossed before him (what: "drink" from a small bowl, "talk" with his hands ...). His seat is where he stands.
static func on_floor(p: Dictionary, what: String, t: float, talk := 0.0) -> void:
	var P: Dictionary = p.parts
	var g: float = p.g
	var sway := sin(t * 0.31 + float(p.get("id", 0))) * 0.03
	CharacterRig.pose(p, Vector3(0.35, 0, 0.25), Vector3(0.35, 0, -0.25), 0.0, 0.0, Vector3(-0.07 + 0.012 * sin(t * 1.5), sway, 0), Vector3(-0.02 + sin(t * 0.7) * 0.04, sin(t * 0.4 + float(p.get("id", 0))) * 0.28, 0), 0.0, -1.0, -1.0, 1.0, 1.0, false)
	P.Hips.position = Vector3(0, 0.115 * g - (p.rest.LegR as Vector3).y, 0.05)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var s: String = "LR"[i]
		var first := i == 0                                                   # (one shin before the other)
		(P["Leg" + s] as Node3D).basis = Basis(Vector3.UP, -side * (0.92 if first else 0.86)) * Basis(Vector3.RIGHT, 1.50) * Basis(Vector3.UP, -side * 1.25)
		(P["Shin" + s] as Node3D).rotation = Vector3(-2.18 if first else -2.36, 0, 0)
		(P["Foot" + s] as Node3D).rotation = Vector3(-0.85, 0, 0)
	var lap := func(s: String, x: float, y: float, z: float) -> void: hand(p, s, Vector3(x, y, z), Vector3(1.0, -0.35, 0.2))
	var gest := maxf(0.0, sin(t * 2.3)) * talk
	lap.call("L", -0.20 * g, 0.26 * g, -0.27 * g)
	lap.call("R", 0.20 * g, (0.26 + 0.16 * gest) * g, (-0.27 - 0.06 * gest) * g)
	CharacterRig.hand(p, "LR", "cup")
	if what == "drink":
		var c := fposmod(t * 0.07, 1.0)
		var up := smoothstep(0.0, 0.10, c) * (1.0 - smoothstep(0.20, 0.30, c))
		hand(p, "R", Vector3(0.15, 0.34, -0.33).lerp(at_face(p, Vector3(0.030, -0.010, -0.175)), up), Vector3(0.6, -1.0, 0.0))
		(P.Head as Node3D).rotation.x += 0.20 * up
		level(p, "bowl", "ForeR", grip(p), -0.02, Vector3(-0.8 * smoothstep(0.7, 1.0, up), 0, 0))
		CharacterRig.hand(p, "R", "cup")


## The prayer of the mosque, all of a row together: [how long (seconds), what]. at: seconds since it began.
const PRAYER := [[14.0, "listen"], [9.0, "stand"], [3.5, "bow"], [2.0, "upright"], [4.0, "down"], [2.5, "knees"], [4.0, "down"], [9.0, "stand"], [3.5, "bow"], [2.0, "upright"], [4.0, "down"], [2.5, "knees"], [4.0, "down"], [9.0, "knees"]]

static func at_prayer(at: float) -> String:
	var all := 0.0
	for e: Array in PRAYER: all += e[0]
	var u := fposmod(at, all)
	for e: Array in PRAYER:
		if u < float(e[0]): return e[1]
		u -= float(e[0])
	return "listen"


static func pray(p: Dictionary, what: String, t: float) -> void:
	var g: float = p.g
	match what:
		"listen": on_floor(p, "", t)
		"stand":
			_folded(p, t, Vector3(-0.03, 0, 0), Vector3(-0.22, 0, 0))
		"upright": CharacterRig.stand_pose(p, t, Vector3(0.05, 0, 0.10), Vector3(0.05, 0, -0.10), 0.12, 0.12, Vector3.ZERO, Vector3(-0.15, 0, 0))
		"bow":
			CharacterRig.pose(p, Vector3(1.2, 0, 0.1), Vector3(1.2, 0, -0.1), 0.24, 0.24, Vector3(-1.40, 0, 0), Vector3(0.30, 0, 0), 0.0, -0.06, -0.06)
			(p.parts.Hips as Node3D).position.z += 0.13 * g
			for s: String in ["L", "R"]: hand(p, s, Vector3((-0.13 if s == "L" else 0.13) * g, 0.50 * g, -0.13 * g), Vector3(1.0, 0.2, 0.3))
			CharacterRig.hand(p, "LR", "flat")
		"knees", "down":
			var low := what == "down"
			CharacterRig.pose(p, Vector3(0.4, 0, 0.1), Vector3(0.4, 0, -0.1), 0.66 if low else 1.38, 0.66 if low else 1.38, Vector3(-2.10 if low else -0.03, 0, 0), Vector3(0.42 if low else -0.20, 0, 0), 0.0, -2.20 if low else -2.80, -2.20 if low else -2.80, 0.6, 0.6)
			for s: String in ["L", "R"]:
				(p.parts["Foot" + s] as Node3D).rotation = Vector3(-1.1, 0, 0)
				var x := -1.0 if s == "L" else 1.0
				if low: hand(p, s, Vector3(0.23 * x * g, 0.03, (p.parts.Hips as Node3D).position.z - 0.62 * g), Vector3(1.0, 0.8, 0.6))
				else: hand(p, s, Vector3(0.11 * x * g, 0.33 * g, -0.30 * g), Vector3(1.0, -0.3, 0.3))
			CharacterRig.hand(p, "LR", "flat", 1.5 if low else 1.4)

