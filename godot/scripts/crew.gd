extends Node3D
## The crew aboard a ship: the captain (the player) at the helm, sailors doing deck work and, on oared hulls,
## a rower at every oar. Characters come from assets/models/crew.glb via CharacterRig (jointed parts with knees,
## elbows, animated faces). Positions are in the ship model's local space (Godot axes: +X starboard, -Z toward the bow).
## Each model built by tools/blender/build_ships.py carries markers: Crew_<job>_<n>[_A|_B] stations, a DeckProfile
## (deck height every 0.25 m), Rower_<L|R>_<n> seats and Oar_<L|R>_<n> oars with an OarGrip. The light caravel
## (build_caravel.py) has none, so it keeps the hand-placed stations below.

const MAIN_DECK := 1.25
const TOLDA_DECK := 2.55

# caravel: job, start (x, z), end (x, z) for walkers, facing (rad) for stationary jobs
const STATIONS := [
	{"job": "swab", "a": Vector2(-0.95, 2.3), "b": Vector2(-0.95, -1.7)},
	{"job": "haul", "a": Vector2(0.3, -1.9), "face": 0.0},
	{"job": "lookout", "a": Vector2(0.0, -7.3), "face": 0.0},
	{"job": "carry", "a": Vector2(0.85, -4.1), "b": Vector2(0.85, -1.0)},
	{"job": "repair", "a": Vector2(1.95, 0.6), "face": -PI / 2.0},
	{"job": "coil", "a": Vector2(-0.9, 8.0), "face": PI},
]

var ship: Object          # the player's Ship, or an NPC hull description (npc_ships.gd Hull)
var captain: Dictionary = {}
var sailors: Array = []
var rowers: Array = []
var _t := 0.0
var _row_phase := 0.0
var _deck: PackedFloat32Array = PackedFloat32Array()   # deck heights from DeckProfile, every _deck_dz metres from _deck_z0
var _deck_z0 := 0.0
var _deck_dz := 0.25
var _grip: Node3D
var _stand_home := Vector3.ZERO
var opts := {}            # NPC crews: {"captain": [root, prefix], "sailor": [root, prefix], "rowers": bool, "parrot": bool, "merchant": bool, "seed": int}
var parrot: Dictionary = {}
var manning := 1.0        # share of the ship's full complement aboard (see set_manning)
const FULL_DECK := 5      # a ship showing this many people or fewer always shows them all


func deck_height(z: float) -> float:
	if not _deck.is_empty():
		var i := clampi(roundi((z - _deck_z0) / _deck_dz), 0, _deck.size() - 1)
		return _deck[i]
	var t := (-z + 9.0) / 18.0     # 0 = stern, 1 = bow (caravel hull parameter)
	if t < 0.28:
		return TOLDA_DECK
	return MAIN_DECK + 0.12 * pow(maxf(0.0, t - 0.6) / 0.4, 2.0)


func _model_pos(n: Node3D) -> Vector3:
	return (get_parent() as Node3D).to_local(n.global_position)


func _read_deck_profile(model: Node3D) -> void:
	var dp := model.find_child("DeckProfile", true, false)
	if dp == null:
		return
	var pts: Array = []
	for c: Node3D in dp.get_children():
		var p := _model_pos(c)
		pts.append(Vector2(p.z, p.y))
	if pts.size() < 2:
		return
	pts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	_deck_z0 = pts[0].x
	_deck_dz = (pts[-1].x - pts[0].x) / float(pts.size() - 1)
	_deck.resize(pts.size())
	for i in pts.size():
		_deck[i] = pts[i].y


## Crew stations from the model's Crew_* markers (falls back to the caravel's hand-placed list).
func _read_stations(model: Node3D) -> Array:
	var found := {}
	var model_basis_inv := model.global_basis.orthonormalized().inverse()
	for e: Node3D in model.find_children("Crew_*", "", true, false):
		var parts := String(e.name).split("_")
		if parts.size() < 3:
			continue
		var key := parts[1] + "_" + parts[2]
		var st: Dictionary = found.get(key, {"job": parts[1], "n": int(parts[2])})
		var p := _model_pos(e)
		if parts.size() >= 4 and parts[3] == "B":
			st["b"] = Vector2(p.x, p.z)
		else:
			st["a"] = Vector2(p.x, p.z)
			st["face"] = (model_basis_inv * e.global_basis.orthonormalized()).get_euler().y
		found[key] = st
	if found.is_empty():
		return STATIONS
	var list := found.values()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.n < b.n)
	return list


## Man the ship. `s` is the player's Ship, or for NPC ships any object with type_id, tiller, whipstaff, beam,
## rowing and stamina. `o` picks the outfits (see `opts`); the player's ship takes the defaults.
func setup(s: Object, o := {}) -> void:
	ship = s
	opts = o
	var model := get_parent() as Node3D
	_read_deck_profile(model)
	# captain at the helm
	var stand := model.find_child("HelmStand", true, false) as Node3D
	var pos := Vector3(0, TOLDA_DECK, 7.4)
	if stand:
		pos = _model_pos(stand)
	_stand_home = pos
	var cap_kind: Array = opts.get("captain", ["Captain", "C"])
	var sail_kind: Array = opts.get("sailor", ["Sailor", "S"])
	captain = _spawn(cap_kind[0], cap_kind[1])
	captain.node.position = pos
	_grip = model.find_child("TillerGrip", true, false) as Node3D
	# sailors at their stations
	var rng := RandomNumberGenerator.new()
	rng.seed = 1502 + hash(String(ship.get("type_id"))) % 1000 + int(opts.get("seed", 0))
	if not opts.is_empty():
		CharacterRig.dress(captain, rng, 1.0, opts.get("merchant", false))
		CharacterRig.randomize_face(captain, rng)
	if opts.get("parrot", false):
		# the corsair captain's parrot, on his right shoulder
		var pb := CharacterRig.attach(captain, "Parrot", "Torso", Vector3(0.155, 0.355, 0.015), Vector3(0, -0.2, 0))
		parrot = {"body": pb, "head": pb.find_child("Parrot_Head", true, false), "wl": pb.find_child("Parrot_WingL", true, false),
			"wr": pb.find_child("Parrot_WingR", true, false), "look": 0.0, "look_t": 0.0, "flap": 0.0, "flap_t": randf_range(3.0, 9.0)}
	for st: Dictionary in _read_stations(model):
		if not st.has("a"):
			continue
		var m := _spawn(sail_kind[0], sail_kind[1])
		m["job"] = st.job
		m["a"] = st.a
		m["b"] = st.get("b", st.a)
		m["phase"] = rng.randf() * TAU
		m["dir"] = 1.0
		m["u"] = rng.randf()
		m["yaw"] = st.get("face", 0.0)
		m["node"].position = Vector3(st.a.x, deck_height(st.a.y), st.a.y)
		m["node"].rotation.y = m.yaw
		CharacterRig.dress(m, rng, 0.5)
		CharacterRig.randomize_face(m, rng)
		if st.job == "swab":
			CharacterRig.attach(m, "Mop", "ArmR", Vector3(0, -0.6, 0.0), Vector3(0.0, 0, 0))
		elif st.job == "repair":
			CharacterRig.attach(m, "Hammer", "ArmR", Vector3(0, -0.6, -0.02), Vector3(-1.2, 0, 0))
		elif st.job == "carry":
			m["crate"] = CharacterRig.attach(m, "Crate_Small", "Torso", Vector3(0, 0.22, -0.18), Vector3.ZERO)
		m["rank"] = rng.randf()                            # who stays aboard when the crew is short (lowest first)
		sailors.append(m)
	# a rower on every bench, hands on the loom of his oar
	if not opts.get("rowers", true):
		return
	for seat: Node3D in model.find_children("Rower_*", "", true, false):
		var tag := String(seat.name).substr(6)            # "L_3"
		var oar := model.find_child("Oar_" + tag, true, false) as Node3D
		if oar == null:
			continue
		var m := _spawn(sail_kind[0], sail_kind[1])
		m["job"] = "row"
		m["oar"] = oar
		m["grip"] = oar.find_child("OarGrip_" + tag, true, false)
		m["oar_rest"] = oar.rotation
		var gp: Vector3 = (m.grip as Node3D).position if m.grip else Vector3(-1.5, 0.6, 0)
		m["level"] = atan2(gp.y, -gp.x) + 0.05           # lift that brings the loom level, blade clear of the water
		m["side"] = -1.0 if tag.begins_with("L") else 1.0
		m["phase"] = rng.randf() * TAU
		m["node"].position = _model_pos(seat)
		m["node"].rotation.y = PI                          # rowers face aft
		CharacterRig.dress(m, rng, 0.25)
		CharacterRig.randomize_face(m, rng)
		m["rank"] = rng.randf()
		rowers.append(m)


## Show as many of the people aboard as the ship's crew can fill: with half her complement, half the sailors and
## half the rowers (on benches picked at random along the ship). The captain is always aboard; a small ship
## (FULL_DECK people or fewer) always shows everyone.
func set_manning(frac: float) -> void:
	manning = clampf(frac, 0.0, 1.0)
	var total := 1 + sailors.size() + rowers.size()
	var keep_s := sailors.size()
	var keep_r := rowers.size()
	if total > FULL_DECK:
		var keep := clampi(roundi(total * manning), 1, total) - 1
		keep_r = mini(roundi(rowers.size() * manning), keep)
		keep_s = mini(keep - keep_r, sailors.size())
		keep_r = mini(keep - keep_s, rowers.size())
	for group: Array in [[sailors, keep_s], [rowers, keep_r]]:
		var list: Array = (group[0] as Array).duplicate()
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.rank) < float(b.rank))
		for k in list.size():
			var m: Dictionary = list[k]
			m.aboard = k < int(group[1])
			(m.node as Node3D).visible = m.aboard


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
	if not parrot.is_empty():
		_animate_parrot(delta)
	CharacterRig.face_update(captain, delta, _t)
	CharacterRig.cloth_update(captain)
	for m in sailors:
		if not m.get("aboard", true): continue
		_animate_sailor(m, delta)
		CharacterRig.cloth_update(m)
		CharacterRig.face_update(m, delta, _t + float(m.phase), "stern" if m.job == "haul" else "")
	if not rowers.is_empty():
		_animate_rowers(delta)


## All oars pull together to the stroke; between strokes (or with the oars not manned) they are held level, blades clear.
func _animate_rowers(delta: float) -> void:
	var rowing: bool = ship.get("rowing")
	var stamina: float = ship.get("stamina")
	if rowing:
		_row_phase += delta * lerpf(1.6, 2.6, stamina)
	for m in rowers:
		var oar: Node3D = m.oar
		var rest: Vector3 = m.oar_rest
		var c := cos(_row_phase)
		var s := sin(_row_phase)
		var sweep := 0.0
		var lift: float = m.level                  # oars held level between spells at the oar
		var lean := 0.0
		if not m.get("aboard", true):
			# an empty bench: its oar is held level, out of the stroke
			oar.rotation = oar.rotation.lerp(rest + Vector3(0.0, 0.0, lift), minf(1.0, delta * 10.0))
			continue
		if rowing:
			sweep = -s * 0.38                       # blade forward (toward the bow) on the catch, aft on the drive
			lift = 0.0 if c < 0.0 else 0.16 * c     # buried on the drive, lifted on the recovery
			lean = 0.25 * s                         # the rower leans forward to the catch, back on the pull
		var target := rest + Vector3(0.0, sweep * m.side, lift)
		oar.rotation = oar.rotation.lerp(target, minf(1.0, delta * 10.0))
		CharacterRig.sit_pose(m, _t + float(m.phase))
		var P: Dictionary = m.parts
		P.Torso.rotation = Vector3(0.05 - lean, 0, 0)
		P.Head.rotation = Vector3(lean * 0.5, 0, 0)
		P.ForeL.rotation = Vector3.ZERO
		P.ForeR.rotation = Vector3.ZERO
		if m.grip:
			var g := _model_pos(m.grip)
			var axis := ((get_parent() as Node3D).global_basis.orthonormalized().inverse() * oar.global_basis.orthonormalized().x)
			var across: Vector3 = axis * 0.16 * float(m.side)
			_aim_arm(m, "ArmL", g + across)
			_aim_arm(m, "ArmR", g - across)
		CharacterRig.face_update(m, delta, _t + float(m.phase), "stern" if rowing else "")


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
	var whip: Node3D = ship.get("whipstaff")
	var model := get_parent() as Node3D
	var node: Node3D = captain.node
	if whip:
		# whipstaff: stand behind the lever and work it from side to side with both hands
		var top := _model_pos(whip) + (model.global_basis.orthonormalized().inverse() * whip.global_basis.orthonormalized()) * Vector3(0, 1.3, 0)
		var stand_w := Vector3(lerpf(_stand_home.x, top.x * 0.6, 0.5), _stand_home.y, _stand_home.z)
		node.position = node.position.lerp(stand_w, minf(1.0, delta * 4.0))
		node.rotation.y = lerp_angle(node.rotation.y, 0.0, minf(1.0, delta * 3.0))
		CharacterRig.pose(captain, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, Vector3(-0.1, 0, 0), Vector3(-0.05, look * 0.6, 0), breathe * 0.5, 0.0, 0.0, 0.0, 0.0)
		_aim_arm(captain, "ArmL", top + Vector3(-0.07, 0.05, 0))
		_aim_arm(captain, "ArmR", top + Vector3(0.07, -0.08, 0))
		return
	if tiller == null:
		CharacterRig.pose(captain, Vector3(0.1, 0, 0.1), Vector3(0.1, 0, -0.1), 0.0, 0.0, Vector3.ZERO, Vector3(0, look, 0), breathe)
		return
	# the helmsman stands beside the tiller's end and steps sideways as it swings
	var end_local := Vector3(0.0, -0.18, -2.55)
	if _grip:
		end_local = _grip.position
	var grip_end := model.to_local(tiller.to_global(end_local))
	var grip_mid := model.to_local(tiller.to_global(end_local + Vector3(0.0, 0.03, 0.35)))
	# stand on the inboard side of the tiller so the helmsman stays on deck when it is hard over
	var side := -1.0 if grip_end.x > 0.15 else 1.0
	captain["side"] = lerpf(captain.get("side", side), side, minf(1.0, delta * 2.0))
	var stand := grip_end + Vector3(0.5 * captain.side, 0.0, 0.18)
	var half := clampf(ship.get("beam") * 0.25, 0.6, 1.25)
	stand.x = clampf(stand.x, -half, half)
	stand.y = deck_height(stand.z)
	var step := node.position.distance_to(stand)
	node.position = node.position.lerp(stand, minf(1.0, delta * 6.0))
	node.rotation.y = lerp_angle(node.rotation.y, 0.18, minf(1.0, delta * 3.0))
	captain["walk"] = captain.get("walk", 0.0) + step * 9.0
	var s := sin(captain.walk) * clampf(step * 20.0, 0.0, 0.35)
	CharacterRig.pose(captain, Vector3.ZERO, Vector3.ZERO, s, -s, Vector3(0.08, -0.15, 0), Vector3(-0.05, look, 0), breathe * 0.5, 0.0, 0.0, 0.0, 0.0)
	_aim_arm(captain, "ArmL", grip_end)
	_aim_arm(captain, "ArmR", grip_mid)


## The parrot bobs, cocks its head this way and that in sudden jerks, and now and then flaps to keep its balance.
func _animate_parrot(delta: float) -> void:
	var P := parrot
	P.look_t = float(P.look_t) - delta
	if float(P.look_t) <= 0.0:
		P.look_t = randf_range(0.4, 2.2)
		P.look = randf_range(-1.1, 1.1)
		P.tilt = randf_range(-0.35, 0.35)
	var head: Node3D = P.head
	head.rotation.y = lerp_angle(head.rotation.y, float(P.look), minf(1.0, delta * 14.0))
	head.rotation.z = lerp_angle(head.rotation.z, float(P.get("tilt", 0.0)), minf(1.0, delta * 10.0))
	head.rotation.x = sin(_t * 3.1) * 0.08
	P.flap_t = float(P.flap_t) - delta
	if float(P.flap_t) <= 0.0:
		P.flap_t = randf_range(4.0, 11.0)
		P.flap = 1.2
	P.flap = maxf(0.0, float(P.flap) - delta)
	var beat := sin(_t * 28.0) * 0.9 * minf(1.0, float(P.flap)) if float(P.flap) > 0.0 else 0.0
	(P.wl as Node3D).rotation.z = -0.15 - maxf(0.0, beat) - (0.5 if float(P.flap) > 0.0 else 0.0)
	(P.wr as Node3D).rotation.z = 0.15 + maxf(0.0, beat) + (0.5 if float(P.flap) > 0.0 else 0.0)
	(P.body as Node3D).position.y = 0.355 + absf(sin(_t * 1.6)) * 0.006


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
	if m.job == "idle":
		m.node.rotation.y = m.yaw
		var t0: float = _t + float(m.phase) * 3.0
		CharacterRig.pose(m, Vector3(0.1, 0, 0.05), Vector3(-0.15, 0, -0.05), 0.05, -0.05, Vector3(0, sin(t0 * 0.3) * 0.2, 0), Vector3(0, sin(t0 * 0.45) * 0.5, 0), sin(t0 * 1.5) * 0.01)
		m.node.position.y = deck_height(m.node.position.z)
		return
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
