class_name CharacterRig
## Shared helpers for the placeholder anime characters in crew.glb (rigid jointed parts, posed procedurally).
## Characters face -Z in Godot. Arms hang along -Y from the shoulder; rotation.x > 0 swings a limb forward,
## while for the torso and head rotation.x > 0 leans back / looks up (< 0 leans forward / looks down).
## Models (root name / part prefix): Sailor S, Captain C, and the townsfolk Townsman M, Woman W, Boy B, Girl G.
## Townsfolk have a <P>_Skirt (standing) and <P>_SkirtSit (draped over the thighs) that swap when they sit,
## so the legs never pass through a skirt or tunic. Legs bend at the knee (<P>_Shin* under <P>_Leg*).
## Faces are drawn by shaders/face.gdshader: randomised per person, with blinking and expressions.

const CREW_SCENE := preload("res://assets/models/crew.glb")
const PARTS := ["Hips", "Torso", "Head", "ArmL", "ArmR", "LegL", "LegR", "ShinL", "ShinR"]

## How far each body type holds its arms away from its sides (radians), so hands clear skirts, coats and
## thighs, and how long a stride it takes relative to a man in hose (skirts take shorter steps).
const ARM_OUT := {"S": 0.2, "C": 0.26, "M": 0.32, "B": 0.32, "W": 0.4, "G": 0.4}
const STRIDE := {"S": 1.0, "C": 0.55, "M": 1.0, "B": 1.0, "W": 0.55, "G": 0.55}

# sailors (ship crew and stevedores)
const SHIRTS := [Color(0.92, 0.9, 0.84), Color(0.62, 0.30, 0.25), Color(0.30, 0.42, 0.55), Color(0.80, 0.72, 0.50), Color(0.45, 0.55, 0.40), Color(0.85, 0.85, 0.88), Color(0.55, 0.35, 0.55), Color(0.78, 0.55, 0.30)]
const PANTS := [Color(0.36, 0.38, 0.48), Color(0.45, 0.36, 0.26), Color(0.30, 0.30, 0.32), Color(0.55, 0.50, 0.40), Color(0.25, 0.30, 0.25)]
const HAIRS := [Color(0.32, 0.20, 0.12), Color(0.12, 0.10, 0.10), Color(0.60, 0.38, 0.18), Color(0.80, 0.66, 0.40), Color(0.45, 0.16, 0.10), Color(0.55, 0.55, 0.58)]
const SKINS := [Color(0.93, 0.78, 0.64), Color(0.82, 0.62, 0.46), Color(0.96, 0.84, 0.74), Color(0.66, 0.46, 0.32)]
const BANDANAS := [Color(0.72, 0.16, 0.14), Color(0.20, 0.35, 0.62), Color(0.85, 0.75, 0.40)]
# Lisbon townsfolk c. 1502: wool in madder red, russet, woad blue, weld/ochre, green and undyed browns and greys;
# black for the better-off; white or cream linen; kerchiefs mostly white.
const T_TUNIC := [Color(0.55, 0.30, 0.20), Color(0.45, 0.32, 0.20), Color(0.28, 0.36, 0.50), Color(0.32, 0.42, 0.28), Color(0.50, 0.48, 0.44), Color(0.70, 0.55, 0.30), Color(0.18, 0.17, 0.18)]
const T_HOSE := [Color(0.30, 0.25, 0.22), Color(0.20, 0.22, 0.30), Color(0.45, 0.20, 0.18), Color(0.35, 0.35, 0.32), Color(0.25, 0.30, 0.22)]
const T_CAP := [Color(0.20, 0.18, 0.18), Color(0.55, 0.15, 0.13), Color(0.30, 0.32, 0.45), Color(0.45, 0.35, 0.22)]
const T_SKIRT := [Color(0.62, 0.18, 0.15), Color(0.45, 0.30, 0.20), Color(0.25, 0.32, 0.52), Color(0.30, 0.42, 0.30), Color(0.72, 0.55, 0.28), Color(0.22, 0.20, 0.24), Color(0.52, 0.40, 0.30)]
const T_BODICE := [Color(0.22, 0.20, 0.24), Color(0.40, 0.24, 0.18), Color(0.55, 0.16, 0.14), Color(0.30, 0.30, 0.36), Color(0.36, 0.30, 0.22)]
const T_KERCHIEF := [Color(0.95, 0.94, 0.90), Color(0.93, 0.89, 0.78), Color(0.95, 0.94, 0.90), Color(0.80, 0.84, 0.90), Color(0.70, 0.30, 0.22)]
const T_RIBBON := [Color(0.80, 0.20, 0.25), Color(0.25, 0.40, 0.70), Color(0.90, 0.75, 0.30), Color(0.40, 0.60, 0.35)]
const T_SHOES := [Color(0.30, 0.20, 0.12), Color(0.22, 0.15, 0.10), Color(0.40, 0.28, 0.16)]


## Instance a character from crew.glb (see the model list above). The returned node has no parent yet.
static func spawn(root_name: String, prefix: String) -> Dictionary:
	var inst: Node = CREW_SCENE.instantiate()
	var node := inst.find_child(root_name, true, false) as Node3D
	node.get_parent().remove_child(node)
	inst.free()
	node.owner = null
	ToonMaterials.apply(node)
	var parts := {}
	var rest := {}
	for p in PARTS:
		parts[p] = node.find_child(prefix + "_" + p, true, false)
		rest[p] = parts[p].position
	var m := {"node": node, "parts": parts, "rest": rest, "prefix": prefix, "phase": 0.0,
		"arm_out": ARM_OUT.get(prefix, 0.2), "stride": STRIDE.get(prefix, 1.0),
		"hip_z": float(rest.Hips.y + rest.LegL.y),          # height of the leg joints when standing
		"thigh": -float(rest.ShinL.y),                     # hip-to-knee length
		"blink_t": randf_range(0.5, 4.0), "blink_a": 1.0, "face": null,
		"skirt": node.find_child(prefix + "_Skirt", true, false), "skirt_sit": node.find_child(prefix + "_SkirtSit", true, false)}
	if m.skirt_sit:
		(m.skirt_sit as Node3D).visible = false
	# each character gets its own copy of the face material, so faces can differ and animate separately
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src and src.resource_name.ends_with("Face"):
				var fm := (mi.get_surface_override_material(i) as ShaderMaterial).duplicate() as ShaderMaterial
				mi.set_surface_override_material(i, fm)
				m.face = fm
	return m


static func pose(m: Dictionary, arm_l: Vector3, arm_r: Vector3, leg_l := 0.0, leg_r := 0.0, torso := Vector3.ZERO, head := Vector3.ZERO, bob := 0.0, knee_l := 0.0, knee_r := 0.0) -> void:
	var P: Dictionary = m.parts
	var out: float = m.arm_out
	P.ArmL.rotation = arm_l - Vector3(0, 0, out)
	P.ArmR.rotation = arm_r + Vector3(0, 0, out)
	P.LegL.rotation = Vector3(leg_l, 0, 0)
	P.LegR.rotation = Vector3(leg_r, 0, 0)
	P.ShinL.rotation = Vector3(knee_l, 0, 0)            # negative bends the knee
	P.ShinR.rotation = Vector3(knee_r, 0, 0)
	P.Torso.rotation = torso
	P.Head.rotation = head
	P.Hips.position = m.rest.Hips + Vector3(0, bob, 0)
	if m.skirt_sit:
		var sitting := minf(leg_l, leg_r) > 1.0
		(m.skirt as Node3D).visible = not sitting
		(m.skirt_sit as Node3D).visible = sitting


## Height of the leg joints above the ground for a thigh angle a (forward from straight down) and a knee bend b.
static func hip_height(m: Dictionary, a: float, b: float) -> float:
	var thigh: float = m.thigh
	var shin: float = float(m.hip_z) - thigh
	return thigh * cos(a) + shin * cos(a + b)


## Walk/run cycle. phase advances with distance travelled; amount 0 = standing, 1 = full stride.
## Each knee bends while its leg swings forward and straightens as the foot lands.
static func walk_pose(m: Dictionary, phase: float, amount: float, t: float, run := false) -> void:
	var s := sin(phase)
	var c := cos(phase)
	var k: float = m.stride
	var stride := (0.75 if run else 0.5) * amount * k
	var arm := (0.6 if run else 0.35) * amount
	var breathe := sin(t * 1.7) * 0.012 * (1.0 - amount)
	var lean := (0.12 if run else 0.03) * amount
	var bend := (1.1 if run else 0.65) * amount * k
	pose(m, Vector3(-s * arm, 0, 0.06 + (0.25 if run else 0.0) * amount), Vector3(s * arm, 0, -0.06 - (0.25 if run else 0.0) * amount),
		s * stride, -s * stride, Vector3(-lean, 0, 0), Vector3(lean * 0.5, 0, 0), absf(c) * 0.04 * amount * k + breathe - 0.03 * amount,
		-bend * maxf(0.0, c) - 0.08 * amount, -bend * maxf(0.0, -c) - 0.08 * amount)


## Seated on a bench (seat top ~0.49 m): thighs level, knees bent, hands resting on the bench beside the hips.
static func sit_pose(m: Dictionary, t: float, talk := 0.0) -> void:
	var gest := sin(t * 2.3) * 0.25 * talk
	pose(m, Vector3(0.75 + gest, 0, 0.1), Vector3(0.75 - gest * 0.6, 0, -0.1), 1.5, 1.5, Vector3(0.05, 0, 0),
		Vector3(-0.05 + sin(t * 0.7) * 0.05, sin(t * 0.4) * 0.3, 0), 0.51 - float(m.hip_z), -1.5, -1.5)


## Down on one knee (right knee on the ground), e.g. hammering low; hit 0..1 swings the right arm.
static func kneel_pose(m: Dictionary, hit: float) -> void:
	# between the planted front foot and the back knee resting on the ground
	var h := (hip_height(m, 1.45, -1.45) + float(m.thigh) * cos(0.12) + 0.05) * 0.5
	pose(m, Vector3(0.35, 0, 0.25), Vector3(0.2 + hit * 1.4, 0, -0.1), 1.45, -0.12, Vector3(-0.3, 0, 0), Vector3(-0.3, 0, 0),
		h - float(m.hip_z), -1.45, -1.42)


## Squatting on the heels (children at play, looking at something on the ground).
static func crouch_pose(m: Dictionary, t: float) -> void:
	var h := hip_height(m, 1.35, -2.35) + 0.02
	pose(m, Vector3(0.55 + sin(t * 2.0) * 0.1, 0, 0.2), Vector3(0.6, 0, -0.2), 1.35, 1.35, Vector3(-0.45, 0, 0), Vector3(-0.2, sin(t * 0.8) * 0.3, 0),
		h - float(m.hip_z), -2.35, -2.35)


static func _pick(a: Array, rng: RandomNumberGenerator) -> Color:
	return a[rng.randi() % a.size()]


## Recolour a character so townsfolk look different from one another.
static func dress(m: Dictionary, rng: RandomNumberGenerator, hat_chance := 0.5) -> void:
	var chosen := {}
	match m.prefix:
		"S", "C":
			var pal := {"CrewShirt": SHIRTS, "CrewPants": PANTS, "CrewHair": HAIRS, "CrewBandana": BANDANAS, "CrewSkin": SKINS}
			for key in pal:
				chosen[key] = _pick(pal[key], rng)
		_:
			var k: String = m.prefix
			var female := k == "W" or k == "G"
			chosen["Town%sSkin" % k] = _pick(SKINS, rng)
			chosen["Town%sHair" % k] = _pick(HAIRS.slice(0, 5) if k != "M" else HAIRS, rng)
			chosen["Town%sCloth1" % k] = _pick(T_SKIRT if female else T_TUNIC, rng)
			chosen["Town%sCloth2" % k] = _pick(T_BODICE if female else T_HOSE, rng)
			chosen["Town%sCloth3" % k] = _pick({"W": T_KERCHIEF, "G": T_RIBBON}.get(k, T_CAP), rng)
			chosen["Town%sShoes" % k] = _pick(T_SHOES, rng)
	for mi in m.node.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_material(i)
			if src and chosen.has(src.resource_name):
				var mat := (mi.get_surface_override_material(i) as ShaderMaterial).duplicate() as ShaderMaterial
				mat.set_shader_parameter("albedo", chosen[src.resource_name])
				mi.set_surface_override_material(i, mat)
	if m.face:
		for key in chosen:
			if String(key).ends_with("Skin"):
				(m.face as ShaderMaterial).set_shader_parameter("skin", chosen[key])
			elif String(key).ends_with("Hair"):
				(m.face as ShaderMaterial).set_shader_parameter("brow_color", (chosen[key] as Color).darkened(0.45))
	var hat := m.node.find_child(String(m.prefix) + "_Cap", true, false) as Node3D
	if hat == null:
		hat = m.node.find_child("S_Bandana", true, false) as Node3D
	if hat:
		hat.visible = rng.randf() < hat_chance


static func attach(m: Dictionary, prop: String, part: String, offset: Vector3, rot: Vector3) -> Node3D:
	var inst: Node = CREW_SCENE.instantiate()
	var p := inst.find_child(prop, true, false) as Node3D
	p.get_parent().remove_child(p)
	inst.free()
	p.owner = null
	m.parts[part].add_child(p)
	ToonMaterials.apply(p)
	p.position = offset
	p.rotation = rot
	return p


# ------------------------------------------------------------------ faces
const EYE_COLOURS := [Color(0.36, 0.22, 0.12), Color(0.45, 0.30, 0.14), Color(0.55, 0.38, 0.16), Color(0.42, 0.45, 0.20),
	Color(0.30, 0.50, 0.32), Color(0.40, 0.48, 0.58), Color(0.30, 0.52, 0.80), Color(0.25, 0.18, 0.12)]
const ARCHETYPES := {
	"M": ["calm", "calm", "stern", "cheerful", "sleepy", "cool"],
	"S": ["calm", "cheerful", "stern", "genki", "sleepy"],
	"W": ["gentle", "gentle", "cheerful", "cool", "sleepy", "genki"],
	"B": ["genki", "genki", "cheerful", "calm", "cool"],
	"G": ["genki", "gentle", "cheerful", "cheerful"],
	"C": ["calm"],
}


## Give a character a face of their own, built from common anime looks: genki (big sparkly eyes, open grin,
## maybe a fang), gentle (droopy tareme eyes, long lashes), cool (narrow, upturned tsurime eyes, flat mouth),
## stern (heavy, angled brows), sleepy (half-lidded), cheerful or calm, plus freckles, beauty marks, the odd
## cat mouth or heterochromia. archetype "" picks one to suit the body type.
static func randomize_face(m: Dictionary, rng: RandomNumberGenerator, archetype := "") -> void:
	var f: ShaderMaterial = m.face
	if f == null:
		return
	var k: String = m.prefix
	var female := k == "W" or k == "G"
	var child := k == "B" or k == "G"
	if archetype == "":
		var pool: Array = ARCHETYPES.get(k, ["calm"])
		archetype = pool[rng.randi() % pool.size()]
	var size := 0.9 if k in ["M", "S"] else (1.08 if child else 1.0)
	var ew := 13.0 * size * rng.randf_range(0.95, 1.05)
	var eh := 18.0 * size * rng.randf_range(0.94, 1.06)
	var p := {"eye_sep": rng.randf_range(19.5, 22.5), "eye_y": rng.randf_range(-12.5, -10.5) if k in ["M", "S"] else rng.randf_range(-12.0, -9.5), "eye_tilt": rng.randf_range(-0.04, 0.04),
		"iris_scale": rng.randf_range(0.9, 1.08), "pupil_scale": rng.randf_range(0.85, 1.15), "lid": 0.0,
		"lash": rng.randf_range(0.7, 1.0) if female else (rng.randf_range(0.35, 0.6) if child else rng.randf_range(0.15, 0.4)),
		"wing": 1.0 if female and rng.randf() < 0.7 else 0.0, "sparkle": 0.0, "brow_y": rng.randf_range(-1.5, 1.5),
		"brow_thick": rng.randf_range(0.8, 1.0) if female else rng.randf_range(1.0, 1.35), "brow_tilt": 0.0,
		"mouth_style": 0, "mouth_w": rng.randf_range(0.85, 1.15), "fang": 0.0, "blush": 0.4 if female or child else 0.15,
		"freckles": 1.0 if rng.randf() < (0.25 if child else 0.12) else 0.0,
		"mole": (1.0 if rng.randf() < 0.5 else -1.0) if rng.randf() < 0.12 else 0.0}
	match archetype:
		"genki":
			eh *= 1.08; p.iris_scale *= 1.05; p.sparkle = 1.0; p.blush = 0.5
			p.mouth_style = 3 if rng.randf() < 0.5 else 1
			p.fang = 1.0 if rng.randf() < 0.4 else 0.0
		"cheerful":
			p.sparkle = 1.0 if rng.randf() < 0.5 else 0.0
			p.mouth_style = 0 if rng.randf() < 0.8 else 1
		"gentle":
			p.eye_tilt = -0.12; p.lash += 0.2; p.blush = 0.45; p.mouth_style = 0
		"cool":
			p.eye_tilt = 0.15; eh *= 0.84; p.mouth_style = 2; p.brow_thick *= 0.8; p.blush = 0.08
		"stern":
			p.eye_tilt = 0.1; eh *= 0.78; p.brow_tilt = 0.35; p.brow_thick *= 1.25; p.blush = 0.0
			p.mouth_style = 5 if rng.randf() < 0.4 else 2
		"sleepy":
			p.lid = rng.randf_range(0.3, 0.42); p.eye_tilt = -0.05; p.mouth_style = 2 if rng.randf() < 0.6 else 4
		_:
			p.mouth_style = 0 if rng.randf() < 0.6 else 2
	p["eye_w"] = ew
	p["eye_h"] = eh
	for key in p:
		f.set_shader_parameter(key, p[key])
	var ec: Color = EYE_COLOURS[rng.randi() % EYE_COLOURS.size()]
	f.set_shader_parameter("eye_color", ec)
	f.set_shader_parameter("eye_color2", EYE_COLOURS[rng.randi() % EYE_COLOURS.size()] if rng.randf() < 0.03 else ec)
	m["archetype"] = archetype


## Animate a face: blinking, and a mood — "" neutral, "smile", "happy" (^ ^ eyes), "surprised", "angry",
## "stern", "sad", "sleep" (eyes shut). talking moves the mouth.
static func face_update(m: Dictionary, delta: float, t: float, mood := "", talking := false) -> void:
	var f: ShaderMaterial = m.face
	if f == null:
		return
	m.blink_t -= delta
	if m.blink_t <= 0.0:
		m.blink_t = randf_range(2.0, 6.0) * (0.5 if randf() < 0.2 else 1.0)      # sometimes a double blink
		m.blink_a = 0.0
	m.blink_a += delta
	var b := 0.0
	if mood == "sleep":
		b = 1.0
	elif m.blink_a < 0.16:
		b = 1.0 - absf(m.blink_a / 0.08 - 1.0)
	f.set_shader_parameter("blink", b)
	f.set_shader_parameter("happy", 1.0 if mood == "happy" else 0.0)
	f.set_shader_parameter("surprise", 1.0 if mood == "surprised" else 0.0)
	f.set_shader_parameter("smile", 1.0 if mood in ["happy", "smile"] else 0.0)
	f.set_shader_parameter("brow_mood", {"angry": 1.0, "stern": 0.45, "sad": -0.9, "surprised": -0.3}.get(mood, 0.0))
	var mo := 0.0
	if talking:
		mo = clampf(0.2 + 0.6 * absf(sin(t * 11.0)) * (0.6 + 0.4 * sin(t * 3.7)), 0.0, 1.0)
	f.set_shader_parameter("mouth_open", mo)
