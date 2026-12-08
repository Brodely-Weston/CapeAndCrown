class_name CharacterRig
## Shared helpers for the placeholder anime characters in crew.glb (rigid jointed parts, posed procedurally).
## Characters face -Z in Godot. Arms hang along -Y from the shoulder; rotation.x > 0 swings a limb forward.

const CREW_SCENE := preload("res://assets/models/crew.glb")
const PARTS := ["Hips", "Torso", "Head", "ArmL", "ArmR", "LegL", "LegR"]

const SHIRTS := [Color(0.92, 0.9, 0.84), Color(0.62, 0.30, 0.25), Color(0.30, 0.42, 0.55), Color(0.80, 0.72, 0.50), Color(0.45, 0.55, 0.40), Color(0.85, 0.85, 0.88), Color(0.55, 0.35, 0.55), Color(0.78, 0.55, 0.30)]
const PANTS := [Color(0.36, 0.38, 0.48), Color(0.45, 0.36, 0.26), Color(0.30, 0.30, 0.32), Color(0.55, 0.50, 0.40), Color(0.25, 0.30, 0.25)]
const HAIRS := [Color(0.32, 0.20, 0.12), Color(0.12, 0.10, 0.10), Color(0.60, 0.38, 0.18), Color(0.80, 0.66, 0.40), Color(0.45, 0.16, 0.10), Color(0.55, 0.55, 0.58)]
const SKINS := [Color(0.93, 0.78, 0.64), Color(0.82, 0.62, 0.46), Color(0.96, 0.84, 0.74), Color(0.66, 0.46, 0.32)]
const BANDANAS := [Color(0.72, 0.16, 0.14), Color(0.20, 0.35, 0.62), Color(0.85, 0.75, 0.40)]


## Instance "Captain" (prefix C) or "Sailor" (prefix S) from crew.glb. The returned node has no parent yet.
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
	return {"node": node, "parts": parts, "rest": rest, "prefix": prefix, "phase": 0.0}


static func pose(m: Dictionary, arm_l: Vector3, arm_r: Vector3, leg_l := 0.0, leg_r := 0.0, torso := Vector3.ZERO, head := Vector3.ZERO, bob := 0.0) -> void:
	var P: Dictionary = m.parts
	P.ArmL.rotation = arm_l
	P.ArmR.rotation = arm_r
	P.LegL.rotation = Vector3(leg_l, 0, 0)
	P.LegR.rotation = Vector3(leg_r, 0, 0)
	P.Torso.rotation = torso
	P.Head.rotation = head
	P.Hips.position = m.rest.Hips + Vector3(0, bob, 0)


## Walk/run cycle. phase advances with distance travelled; amount 0 = standing, 1 = full stride.
static func walk_pose(m: Dictionary, phase: float, amount: float, t: float, run := false) -> void:
	var s := sin(phase)
	var stride := (0.75 if run else 0.5) * amount
	var arm := (0.6 if run else 0.35) * amount
	var breathe := sin(t * 1.7) * 0.012 * (1.0 - amount)
	var lean := (0.12 if run else 0.03) * amount
	pose(m, Vector3(-s * arm, 0, 0.06 + (0.25 if run else 0.0) * amount), Vector3(s * arm, 0, -0.06 - (0.25 if run else 0.0) * amount),
		s * stride, -s * stride, Vector3(-lean, 0, 0), Vector3(lean * 0.5, 0, 0), absf(cos(phase)) * 0.04 * amount + breathe - 0.02 * amount)


static func sit_pose(m: Dictionary, t: float, talk := 0.0) -> void:
	var gest := sin(t * 2.3) * 0.25 * talk
	pose(m, Vector3(0.55 + gest, 0, 0.12), Vector3(0.6 - gest * 0.6, 0, -0.12), 1.45, 1.45, Vector3(0.05, 0, 0), Vector3(-0.05 + sin(t * 0.7) * 0.05, sin(t * 0.4) * 0.3, 0), -0.43)


## Recolour a sailor so townsfolk look different from one another.
static func dress(m: Dictionary, rng: RandomNumberGenerator, bandana_chance := 0.5) -> void:
	var pick := {"CrewShirt": SHIRTS, "CrewPants": PANTS, "CrewHair": HAIRS, "CrewBandana": BANDANAS, "CrewSkin": SKINS}
	var chosen := {}
	for key in pick:
		chosen[key] = pick[key][rng.randi() % pick[key].size()]
	for mi in m.node.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_material(i)
			if src and chosen.has(src.resource_name):
				var mat := (mi.get_surface_override_material(i) as ShaderMaterial).duplicate() as ShaderMaterial
				mat.set_shader_parameter("albedo", chosen[src.resource_name])
				mi.set_surface_override_material(i, mat)
	var bandana := m.node.find_child("S_Bandana", true, false) as Node3D
	if bandana:
		bandana.visible = rng.randf() < bandana_chance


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
