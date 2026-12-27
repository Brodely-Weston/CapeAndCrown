extends Node3D
## Stage 2.39: the pirates' lairs, drawn (where they are: Lairs, data/lairs.json; the pieces: tools/blender/build_lair.py): built when the camera comes near and gone when it has left. Everything
## stands on the ground as it is there. The boats of whoever is at home lie in the roads as ships of the traffic, not of this.

const SEEN := 2600.0
const FAR := 3000.0

var _built := {}                 # lair id -> Node3D
var _pieces := {}
var _t := 0.0
var _smoke := {}


func _load() -> void:
	var g: Node = (load("res://assets/models/lair.glb") as PackedScene).instantiate()
	ToonMaterials.apply(g)
	for mi: MeshInstance3D in g.find_children("Lair_*", "MeshInstance3D", true, false):
		_pieces[String(mi.name)] = [mi.mesh, range(mi.mesh.get_surface_count()).map(func(i: int) -> Material: return mi.get_surface_override_material(i))]
	g.free()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0: return
	_t = 0.7
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := Vector2(cam.global_position.x, cam.global_position.z)
	for id: String in Lairs.L:
		var d := (Lairs.L[id].at as Vector2).distance_to(c)
		if d < SEEN and not _built.has(id): _built[id] = build(id)
		elif d > FAR and _built.has(id):
			(_built[id] as Node).queue_free()
			_built.erase(id)
	if _built.is_empty() and not _pieces.is_empty(): _pieces = {}


func _put(root: Node3D, what: String, at: Vector2, turn: float, y := NAN, k := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = what
	mi.mesh = _pieces[what][0]
	for i in (_pieces[what][1] as Array).size(): mi.set_surface_override_material(i, _pieces[what][1][i])
	mi.position = Vector3(at.x, World.height_at(at.x, at.y) if is_nan(y) else y, at.y) - root.position
	mi.rotation.y = turn
	mi.scale = Vector3.ONE * k
	mi.visibility_range_end = FAR if what in ["Lair_Tower", "Lair_Hut_A", "Lair_Hut_B", "Lair_Ribs"] else 1100.0
	root.add_child(mi, true)
	return mi


func build(id: String) -> Node3D:
	if _pieces.is_empty(): _load()
	var L: Dictionary = Lairs.L[id]
	var root := Node3D.new()
	root.name = "Lair_" + id
	add_child(root)
	root.position = Vector3(L.at.x, 0.0, L.at.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var f := Vector2(-sin(L.face), -cos(L.face))                     # towards the water
	var r := Vector2(-f.y, f.x)
	var at := func(a: float, b: float) -> Vector2: return (L.at as Vector2) + r * a + f * b
	var dry := func(p: Vector2) -> bool: return World.height_at(p.x, p.y) > 0.5
	var turn := float(L.face)
	# (the pieces' front is +z in the game: turned about, it looks to the water)
	_put(root, "Lair_Fire", at.call(0.0, 0.0), rng.randf() * TAU)
	for h: Array in [["Lair_Hut_A", -13.0, -3.0, 0.25], ["Lair_Hut_B", -5.0, -13.0, 0.0], ["Lair_Hut_A", 7.0, -12.0, -0.15], ["Lair_Hut_B", 14.0, -2.0, -0.4], ["Lair_Hut_B", -20.0, 6.0, 0.6]]:
		var p: Vector2 = at.call(h[1] + rng.randf_range(-1.0, 1.0), h[2] + rng.randf_range(-1.0, 1.0))
		if dry.call(p): _put(root, h[0], p, turn + PI + float(h[3]) + rng.randf_range(-0.1, 0.1))
	var tw: Vector2 = at.call(17.0, -14.0)
	if not dry.call(tw): tw = at.call(3.0, -20.0)
	var tower := _put(root, "Lair_Tower", tw, turn + PI)
	var flag := _put(root, "Lair_Flag", tw, turn + 0.7)
	flag.position.y = tower.position.y + 13.6
	flag.visibility_range_end = 1600.0
	for q: Array in [[4.0, 5.0], [-7.0, 6.0], [10.0, 4.5]]:
		var p: Vector2 = at.call(q[0], q[1])
		if dry.call(p): _put(root, "Lair_Loot", p, rng.randf() * TAU)
	# behind them a palisade, with a gap in it
	for i in 13:
		if i == 6: continue
		var a := deg_to_rad(-100.0 + 200.0 * i / 12.0)
		var p: Vector2 = (L.at as Vector2) - f.rotated(a) * 27.0
		if dry.call(p): _put(root, "Lair_Palisade", p, turn - a, NAN, 1.12)
	# the shore: a jetty, boats turned over, a broken-up prize
	var s: Vector2 = L.shore
	_put(root, "Lair_Jetty", s - f * 3.0, turn + PI, 1.15)
	var along := func(k: float) -> Vector2:                          # (just above the water, so far along)
		for b in range(12, -40, -2):
			var p: Vector2 = s + r * k + f * b
			if World.height_at(p.x, p.y) > 0.45: return p
		return Vector2.INF
	for q: Array in [["Lair_Boat", -9.0, 0.3], ["Lair_Boat", 8.0, -0.2], ["Lair_Boat", -14.0, 0.9], ["Lair_Ribs", 21.0, 0.5]]:
		var p: Vector2 = along.call(q[1])
		if p != Vector2.INF: _put(root, q[0], p, turn + float(q[2]) + rng.randf_range(-0.2, 0.2), World.height_at(p.x, p.y) - (0.12 if q[0] == "Lair_Boat" else 0.35))
	# trees, such as grow there; and smoke
	var smoke := CPUParticles3D.new()
	smoke.amount = 14
	smoke.lifetime = 7.0
	smoke.preprocess = 7.0
	smoke.direction = Vector3(0.25, 1.0, 0.1)
	smoke.spread = 7.0
	smoke.gravity = Vector3(0.25, 0.10, 0.1)
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 1.6
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 1.5
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.3))
	sc.add_point(Vector2(1, 1.0))
	smoke.scale_amount_curve = sc
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.53, 0.5, 0.0))
	g.add_point(0.12, Color(0.55, 0.53, 0.5, 0.38))
	g.set_color(g.get_point_count() - 1, Color(0.7, 0.7, 0.7, 0.0))
	smoke.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = Gradient.new()
	tex.gradient.set_color(0, Color(1, 1, 1, 1))
	tex.gradient.set_color(1, Color(1, 1, 1, 0))
	m.albedo_texture = tex
	q.material = m
	smoke.mesh = q
	smoke.position = Vector3(0.0, World.height_at(L.at.x, L.at.y) + 1.6, 0.0)
	smoke.visibility_range_end = 1400.0
	root.add_child(smoke)
	return root
