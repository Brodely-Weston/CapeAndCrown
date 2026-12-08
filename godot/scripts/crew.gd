extends Node3D
## Placeholder crew aboard a ship: the captain (the player) at the wheel and sailors doing simple deck
## work. Characters come from assets/models/crew.glb as jointed rigid parts animated procedurally here.
## Positions are in the ship model's local space (Godot axes: +X starboard, -Z toward the bow).

const CREW_SCENE := preload("res://assets/models/crew.glb")

const MAIN_DECK := 1.25
const TOLDA_DECK := 2.55

# job, start (x, z), end (x, z) for walkers, facing (rad) for stationary jobs
const STATIONS := [
	{"job": "swab", "a": Vector2(-0.95, 2.3), "b": Vector2(-0.95, -1.7)},
	{"job": "haul", "a": Vector2(0.3, -1.9), "face": 0.0},
	{"job": "lookout", "a": Vector2(0.0, -7.3), "face": 0.0},
	{"job": "carry", "a": Vector2(0.85, -4.1), "b": Vector2(0.85, -1.0)},
	{"job": "repair", "a": Vector2(1.95, 0.6), "face": -PI / 2.0},
	{"job": "coil", "a": Vector2(-0.9, 8.0), "face": PI},
]
const SHIRTS := [Color(0.92, 0.9, 0.84), Color(0.62, 0.30, 0.25), Color(0.30, 0.42, 0.55), Color(0.80, 0.72, 0.50), Color(0.45, 0.55, 0.40), Color(0.85, 0.85, 0.88)]
const PANTS := [Color(0.36, 0.38, 0.48), Color(0.45, 0.36, 0.26), Color(0.30, 0.30, 0.32), Color(0.55, 0.50, 0.40)]
const HAIRS := [Color(0.32, 0.20, 0.12), Color(0.12, 0.10, 0.10), Color(0.60, 0.38, 0.18), Color(0.80, 0.66, 0.40), Color(0.45, 0.16, 0.10)]
const SKINS := [Color(0.93, 0.78, 0.64), Color(0.82, 0.62, 0.46), Color(0.96, 0.84, 0.74), Color(0.66, 0.46, 0.32)]
const BANDANAS := [Color(0.72, 0.16, 0.14), Color(0.20, 0.35, 0.62), Color(0.85, 0.75, 0.40)]

var ship: Node3D
var captain: Dictionary = {}
var sailors: Array = []
var _t := 0.0


static func deck_height(z: float) -> float:
	var t := (-z + 9.0) / 18.0     # 0 = stern, 1 = bow (caravel hull parameter)
	if t < 0.28:
		return TOLDA_DECK
	return MAIN_DECK + 0.12 * pow(maxf(0.0, t - 0.6) / 0.4, 2.0)


func setup(s: Node3D) -> void:
	ship = s
	var model := get_parent()
	# captain at the helm
	var stand := model.find_child("HelmStand", true, false) as Node3D
	var pos := Vector3(0, TOLDA_DECK, 7.4)
	if stand:
		pos = model.to_local(stand.global_position)
	captain = _spawn("Captain", "C")
	captain.node.position = pos
	# sailors
	var rng := RandomNumberGenerator.new()
	rng.seed = 1502
	for i in STATIONS.size():
		var st: Dictionary = STATIONS[i]
		var m := _spawn("Sailor", "S")
		m["job"] = st.job
		m["a"] = st.a
		m["b"] = st.get("b", st.a)
		m["phase"] = rng.randf() * TAU
		m["dir"] = 1.0
		m["u"] = rng.randf()
		m["face"] = st.get("face", 0.0)
		m["node"].position = Vector3(st.a.x, deck_height(st.a.y), st.a.y)
		_dress(m, rng)
		if st.job == "swab":
			_attach(m, "Mop", "ArmR", Vector3(0, -0.6, 0.0), Vector3(0.0, 0, 0))
		elif st.job == "repair":
			_attach(m, "Hammer", "ArmR", Vector3(0, -0.6, -0.02), Vector3(-1.2, 0, 0))
		elif st.job == "carry":
			m["crate"] = _attach(m, "Crate_Small", "Torso", Vector3(0, 0.22, -0.18), Vector3.ZERO)
		sailors.append(m)


func _spawn(root_name: String, prefix: String) -> Dictionary:
	var inst: Node = CREW_SCENE.instantiate()
	var node := inst.find_child(root_name, true, false) as Node3D
	node.get_parent().remove_child(node)
	inst.free()
	node.owner = null
	add_child(node)
	ToonMaterials.apply(node)
	var parts := {}
	for p in ["Hips", "Torso", "Head", "ArmL", "ArmR", "LegL", "LegR"]:
		parts[p] = node.find_child(prefix + "_" + p, true, false)
	var rest := {}
	for p in parts:
		rest[p] = parts[p].position
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return {"node": node, "parts": parts, "rest": rest, "prefix": prefix}


## Give each sailor their own shirt, trousers, hair, skin and (sometimes) bandana colours.
func _dress(m: Dictionary, rng: RandomNumberGenerator) -> void:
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
		bandana.visible = rng.randf() < 0.5


func _attach(m: Dictionary, prop: String, part: String, offset: Vector3, rot: Vector3) -> Node3D:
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


func _process(delta: float) -> void:
	if ship == null:
		return
	_t += delta
	_animate_captain(delta)
	for m in sailors:
		_animate_sailor(m, delta)


func _pose(m: Dictionary, arm_l: Vector3, arm_r: Vector3, leg_l := 0.0, leg_r := 0.0, torso := Vector3.ZERO, head := Vector3.ZERO, bob := 0.0) -> void:
	var P: Dictionary = m.parts
	P.ArmL.rotation = arm_l
	P.ArmR.rotation = arm_r
	P.LegL.rotation = Vector3(leg_l, 0, 0)
	P.LegR.rotation = Vector3(leg_r, 0, 0)
	P.Torso.rotation = torso
	P.Head.rotation = head
	P.Hips.position = m.rest.Hips + Vector3(0, bob, 0)


## Aim a rigid arm (which hangs along -Y at rest) at a point given in the model's space.
func _aim_arm(m: Dictionary, part: String, target_model: Vector3) -> void:
	var arm: Node3D = m.parts[part]
	var parent: Node3D = arm.get_parent()
	var local_target := parent.to_local(get_parent().to_global(target_model)) - arm.position
	if local_target.length() < 0.01:
		return
	arm.basis = Basis(Quaternion(Vector3.DOWN, local_target.normalized()))


func _animate_captain(delta: float) -> void:
	var breathe := sin(_t * 1.6) * 0.02
	var look := sin(_t * 0.35) * 0.45 + sin(_t * 0.9) * 0.1
	var tiller: Node3D = ship.get("tiller")
	var model := get_parent() as Node3D
	if tiller == null:
		_pose(captain, Vector3(0.1, 0, 0.1), Vector3(0.1, 0, -0.1), 0.0, 0.0, Vector3.ZERO, Vector3(0, look, 0), breathe)
		return
	# the helmsman stands beside the tiller's end and steps sideways as it swings
	var grip_end := model.to_local(tiller.to_global(Vector3(0.0, -0.18, -2.55)))
	var grip_mid := model.to_local(tiller.to_global(Vector3(0.0, -0.15, -2.2)))
	# stand on the inboard side of the tiller so the helmsman stays on deck when it is hard over
	var side := -1.0 if grip_end.x > 0.15 else 1.0
	captain["side"] = lerpf(captain.get("side", side), side, minf(1.0, delta * 2.0))
	var stand := grip_end + Vector3(0.5 * captain.side, 0.0, 0.18)
	stand.x = clampf(stand.x, -1.25, 1.25)
	stand.y = deck_height(stand.z)
	var node: Node3D = captain.node
	var step := node.position.distance_to(stand)
	node.position = node.position.lerp(stand, minf(1.0, delta * 6.0))
	node.rotation.y = lerp_angle(node.rotation.y, 0.18, minf(1.0, delta * 3.0))
	captain["walk"] = captain.get("walk", 0.0) + step * 9.0
	var s := sin(captain.walk) * clampf(step * 20.0, 0.0, 0.35)
	_pose(captain, Vector3.ZERO, Vector3.ZERO, s, -s, Vector3(0.08, -0.15, 0), Vector3(-0.05, look, 0), breathe * 0.5)
	_aim_arm(captain, "ArmL", grip_end)
	_aim_arm(captain, "ArmR", grip_mid)


func _walk(m: Dictionary, delta: float, speed: float) -> float:
	var a: Vector2 = m.a
	var b: Vector2 = m.b
	m.u = clampf(m.u + m.dir * speed * delta / maxf(0.1, a.distance_to(b)), 0.0, 1.0)
	if m.u >= 1.0 or m.u <= 0.0:
		m.dir = -m.dir
	var p: Vector2 = a.lerp(b, float(m.u))
	var d: Vector2 = (b - a).normalized() * float(m.dir)
	m.node.position = Vector3(p.x, deck_height(p.y), p.y)
	m.node.rotation.y = lerp_angle(m.node.rotation.y, atan2(-d.x, -d.y), minf(1.0, delta * 6.0))
	m.phase += delta * speed * 7.0
	return m.phase


func _animate_sailor(m: Dictionary, delta: float) -> void:
	var t: float = _t + float(m.phase) * 3.0
	match m.job:
		"swab":
			var ph: float = _walk(m, delta, 0.35)
			var s: float = sin(ph)
			var sweep: float = sin(t * 2.2) * 0.35
			_pose(m, Vector3(0.75, 0, 0.25), Vector3(0.55, 0, -0.1), s * 0.3, -s * 0.3, Vector3(0.25, sweep, 0), Vector3(0.2, -sweep * 0.5, 0), absf(s) * 0.015 - 0.04)
		"carry":
			var ph: float = _walk(m, delta, 0.9)
			var s: float = sin(ph)
			var loaded: bool = m.dir > 0.0
			m.crate.visible = loaded
			if loaded:
				_pose(m, Vector3(1.05, 0, 0.32), Vector3(1.05, 0, -0.32), s * 0.45, -s * 0.45, Vector3(-0.05, 0, 0), Vector3.ZERO, absf(s) * 0.025)
			else:
				_pose(m, Vector3(-s * 0.35, 0, 0.05), Vector3(s * 0.35, 0, -0.05), s * 0.5, -s * 0.5, Vector3.ZERO, Vector3(0, sin(t * 0.7) * 0.3, 0), absf(s) * 0.03)
		"haul":
			m.node.rotation.y = m.face
			# hand over hand on a halyard: reach high, then pull down to the chest
			var c: float = t * 1.8
			var l: float = 0.5 + 0.5 * sin(c)
			var r: float = 0.5 + 0.5 * sin(c + PI)
			_pose(m, Vector3(1.3 + l * 1.5, 0, 0.12), Vector3(1.3 + r * 1.5, 0, -0.12), 0.25, -0.15, Vector3(-0.18 + (l + r) * 0.05, 0, 0), Vector3(-0.35, 0, 0), -0.03)
		"lookout":
			m.node.rotation.y = m.face
			var scan: float = sin(t * 0.5) * 0.7
			_pose(m, Vector3(0.05, 0, 0.08), Vector3(2.55, 0, -0.55), 0.0, 0.0, Vector3(0, scan * 0.3, 0), Vector3(-0.1, scan * 0.6, 0), sin(t * 1.3) * 0.01)
		"repair":
			m.node.rotation.y = m.face
			var hit: float = pow(maxf(0.0, sin(t * 5.0)), 3.0)
			_pose(m, Vector3(1.0, 0, 0.25), Vector3(1.0 + hit * 1.1, 0, -0.1), 0.2, -0.05, Vector3(0.3, 0, 0), Vector3(0.35, 0, 0), -0.06)
		"coil":
			m.node.rotation.y = m.face
			var c: float = t * 2.0
			_pose(m, Vector3(0.9 + sin(c) * 0.35, cos(c) * 0.2, 0.2), Vector3(0.9 + sin(c + 1.2) * 0.35, cos(c + 1.2) * 0.2, -0.2), 0.0, 0.0, Vector3(0.35, 0, 0), Vector3(0.4, 0, 0), -0.05)
	m.node.position.y = deck_height(m.node.position.z)
