extends Node3D
## Placeholder crew aboard a ship: the captain (the player) at the helm and sailors doing simple deck
## work. Characters come from assets/models/crew.glb via CharacterRig (jointed parts with knees, animated faces).
## Positions are in the ship model's local space (Godot axes: +X starboard, -Z toward the bow).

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
		m["yaw"] = st.get("face", 0.0)
		m["node"].position = Vector3(st.a.x, deck_height(st.a.y), st.a.y)
		CharacterRig.dress(m, rng, 0.5)
		CharacterRig.randomize_face(m, rng)
		if st.job == "swab":
			CharacterRig.attach(m, "Mop", "ArmR", Vector3(0, -0.6, 0.0), Vector3(0.0, 0, 0))
		elif st.job == "repair":
			CharacterRig.attach(m, "Hammer", "ArmR", Vector3(0, -0.6, -0.02), Vector3(-1.2, 0, 0))
		elif st.job == "carry":
			m["crate"] = CharacterRig.attach(m, "Crate_Small", "Torso", Vector3(0, 0.22, -0.18), Vector3.ZERO)
		sailors.append(m)


func _spawn(root_name: String, prefix: String) -> Dictionary:
	var m := CharacterRig.spawn(root_name, prefix)
	add_child(m.node)
	for mi in m.node.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return m


func _process(delta: float) -> void:
	if ship == null:
		return
	_t += delta
	_animate_captain(delta)
	CharacterRig.face_update(captain, delta, _t)
	CharacterRig.cloth_update(captain)
	for m in sailors:
		_animate_sailor(m, delta)
		CharacterRig.cloth_update(m)
		CharacterRig.face_update(m, delta, _t + float(m.phase), "stern" if m.job == "haul" else "")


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
		CharacterRig.pose(captain, Vector3(0.1, 0, 0.1), Vector3(0.1, 0, -0.1), 0.0, 0.0, Vector3.ZERO, Vector3(0, look, 0), breathe)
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
	CharacterRig.pose(captain, Vector3.ZERO, Vector3.ZERO, s, -s, Vector3(0.08, -0.15, 0), Vector3(-0.05, look, 0), breathe * 0.5, 0.0, 0.0, 0.0, 0.0)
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
			CharacterRig.pose(m, Vector3(0.45, 0, 0.35), Vector3(0.3, 0, 0.1), s * 0.3, -s * 0.3, Vector3(-0.25, sweep, 0), Vector3(-0.2, -sweep * 0.5, 0), absf(s) * 0.015 - 0.05, -0.3 * maxf(0.0, cos(ph)) - 0.15, -0.3 * maxf(0.0, -cos(ph)) - 0.15, 0.6 + sweep * 0.4, 0.9 - sweep * 0.4)
		"carry":
			var ph: float = _walk(m, delta, 0.9)
			var s: float = sin(ph)
			var loaded: bool = m.dir > 0.0
			m.crate.visible = loaded
			if loaded:
				CharacterRig.pose(m, Vector3(0.4, 0, 0.45), Vector3(0.4, 0, -0.45), s * 0.45, -s * 0.45, Vector3(-0.05, 0, 0), Vector3.ZERO, absf(s) * 0.025 - 0.02, -0.5 * maxf(0.0, cos(ph)), -0.5 * maxf(0.0, -cos(ph)), 1.2, 1.2)
			else:
				CharacterRig.pose(m, Vector3(-s * 0.35, 0, 0.05), Vector3(s * 0.35, 0, -0.05), s * 0.5, -s * 0.5, Vector3.ZERO, Vector3(0, sin(t * 0.7) * 0.3, 0), absf(s) * 0.03 - 0.02, -0.55 * maxf(0.0, cos(ph)), -0.55 * maxf(0.0, -cos(ph)))
		"haul":
			m.node.rotation.y = m.yaw
			# hand over hand on a halyard: reach high, then pull down to the chest
			var c: float = t * 1.8
			var l: float = 0.5 + 0.5 * sin(c)
			var r: float = 0.5 + 0.5 * sin(c + PI)
			CharacterRig.pose(m, Vector3(1.3 + l * 1.5, 0, 0.12), Vector3(1.3 + r * 1.5, 0, -0.12), 0.25, -0.15, Vector3(-0.18 + (l + r) * 0.05, 0, 0), Vector3(-0.35, 0, 0), -0.03, -0.25, -0.1, 0.2 + (1.0 - l) * 1.1, 0.2 + (1.0 - r) * 1.1)
		"lookout":
			m.node.rotation.y = m.yaw
			var scan: float = sin(t * 0.5) * 0.7
			CharacterRig.pose(m, Vector3(0.05, 0, 0.08), Vector3(1.5, 0, -0.45), 0.0, 0.0, Vector3(0, scan * 0.3, 0), Vector3(-0.1, scan * 0.6, 0), sin(t * 1.3) * 0.01, 0.0, 0.0, 0.15, 1.9)   # shading his eyes
		"repair":
			m.node.rotation.y = m.yaw
			var hit: float = pow(maxf(0.0, sin(t * 5.0)), 3.0)
			CharacterRig.kneel_pose(m, hit)
		"coil":
			m.node.rotation.y = m.yaw
			var c: float = t * 2.0
			CharacterRig.pose(m, Vector3(0.5 + sin(c) * 0.25, cos(c) * 0.2, 0.2), Vector3(0.5 + sin(c + 1.2) * 0.25, cos(c + 1.2) * 0.2, -0.2), 0.0, 0.0, Vector3(-0.35, 0, 0), Vector3(-0.4, 0, 0), -0.08, -0.25, -0.25, 0.9 + sin(c) * 0.4, 0.9 + sin(c + 1.2) * 0.4)
	m.node.position.y = deck_height(m.node.position.z)
