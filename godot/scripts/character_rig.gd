class_name CharacterRig
## Shared helpers for the placeholder anime characters in crew.glb (rigid jointed parts, posed procedurally).
## Characters face -Z in Godot. Arms hang along -Y from the shoulder; rotation.x > 0 swings a limb forward.
## Models (root name / part prefix): Sailor S, Captain C, and the townsfolk Townsman M, Woman W, Boy B, Girl G.
## Townsfolk have a <P>_Skirt (standing) and <P>_SkirtSit (draped over the thighs) that swap when they sit,
## so the rigid legs never pass through a skirt or tunic.

const CREW_SCENE := preload("res://assets/models/crew.glb")
const PARTS := ["Hips", "Torso", "Head", "ArmL", "ArmR", "LegL", "LegR"]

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
		"skirt": node.find_child(prefix + "_Skirt", true, false), "skirt_sit": node.find_child(prefix + "_SkirtSit", true, false)}
	if m.skirt_sit:
		(m.skirt_sit as Node3D).visible = false
	return m


static func pose(m: Dictionary, arm_l: Vector3, arm_r: Vector3, leg_l := 0.0, leg_r := 0.0, torso := Vector3.ZERO, head := Vector3.ZERO, bob := 0.0) -> void:
	var P: Dictionary = m.parts
	var out: float = m.arm_out
	P.ArmL.rotation = arm_l - Vector3(0, 0, out)
	P.ArmR.rotation = arm_r + Vector3(0, 0, out)
	P.LegL.rotation = Vector3(leg_l, 0, 0)
	P.LegR.rotation = Vector3(leg_r, 0, 0)
	P.Torso.rotation = torso
	P.Head.rotation = head
	P.Hips.position = m.rest.Hips + Vector3(0, bob, 0)
	if m.skirt_sit:
		var sitting := minf(leg_l, leg_r) > 1.0
		(m.skirt as Node3D).visible = not sitting
		(m.skirt_sit as Node3D).visible = sitting


## Walk/run cycle. phase advances with distance travelled; amount 0 = standing, 1 = full stride.
static func walk_pose(m: Dictionary, phase: float, amount: float, t: float, run := false) -> void:
	var s := sin(phase)
	var stride := (0.75 if run else 0.5) * amount * float(m.stride)
	var arm := (0.6 if run else 0.35) * amount
	var breathe := sin(t * 1.7) * 0.012 * (1.0 - amount)
	var lean := (0.12 if run else 0.03) * amount
	pose(m, Vector3(-s * arm, 0, 0.06 + (0.25 if run else 0.0) * amount), Vector3(s * arm, 0, -0.06 - (0.25 if run else 0.0) * amount),
		s * stride, -s * stride, Vector3(-lean, 0, 0), Vector3(lean * 0.5, 0, 0), absf(cos(phase)) * 0.04 * amount * float(m.stride) + breathe - 0.02 * amount)


## Seated on a bench (seat top ~0.49 m): hands resting on the bench beside the hips, legs forward.
static func sit_pose(m: Dictionary, t: float, talk := 0.0) -> void:
	var gest := sin(t * 2.3) * 0.25 * talk
	pose(m, Vector3(0.75 + gest, 0, 0.1), Vector3(0.75 - gest * 0.6, 0, -0.1), 1.45, 1.45, Vector3(0.05, 0, 0), Vector3(-0.05 + sin(t * 0.7) * 0.05, sin(t * 0.4) * 0.3, 0), 0.49 - float(m.hip_z))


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
