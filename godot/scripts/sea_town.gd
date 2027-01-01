class_name SeaTown
## Stage 2.29: a town that can be walked in, as the open world shows it. Until now the sea had a town of its own there, laid out by rule
## from the port's seed, while the one ashore had been drawn street by street (Stage 2.26), and the two had only their quay, walls and
## palace in common. Now what is seen from the ship is the town one walks into: the same buildings in the same places at the same heights,
## the same streets and squares, the same ground.
##   note()    puts a walkable town down in figures (tools/towns/bake_sea_town.gd keeps them in data/sea_towns/<port>.res)
##   raise()   builds it for the sea: light models (assets/towns/sea_<kit>.glb: nothing but what shows from outside), drawn many at a time
## The land there is the town's own graded ground, so the terrain is lowered under it (terrain.gd: pits).

const DIR := "res://data/sea_towns/%s.res"
const LIKE := {"tree": "Sea_orange_tree", "stall": "Sea_stall_cloth", "boat": "Sea_boat_upturned", "timber": "Sea_timber_stack", "planks": "Sea_plank_stack", "garden": "Sea_kitchen_garden", "net_rack": "Sea_net_rack", "well": "Sea_wellhead"}
const DEEP := 7.0                      # how far the terrain is lowered beneath (more than any street was dug into it)

static var _kept := {}


static func has(pid: String) -> bool:
	return ResourceLoader.exists(DIR % pid)


static func data(pid: String) -> Dictionary:
	if not _kept.has(pid): _kept[pid] = (load(DIR % pid) as Resource).get_meta("town")
	return _kept[pid]


# ------------------------------------------------------------------ noting it down
static func note(town: TownWalk) -> Dictionary:
	var plan := town.plan
	var o := plan.origin
	var kit: String = plan.layout.spec.kit
	Props.add_kit(kit)
	var items := {}                    # model -> [[transforms], [tints]]
	var put := func(name: String, x: Transform3D, tint: Color) -> void:
		if not items.has(name): items[name] = [[], []]
		items[name][0].append(x)
		items[name][1].append(tint)
	for b in plan.buildings:
		var name: String = ("Sea_" + b.type) if b.meta.has("kit") else b.type
		var x: Transform3D = b.xf
		x.origin.y = b.y
		put.call(name, x, b.tint)
		for e: Array in [["L", Vector2(-1, 0)], ["R", Vector2(1, 0)], ["B", Vector2(0, -1)]]:
			var side_ := "%s_Side%s" % [name, e[0]]
			if Props.mesh(side_) != null and TownWalk.side_open(plan, b, e[1]): put.call(side_, x, b.tint)      # (windows where no other house stands against it)
	var n := plan.buildings.size()
	for it in plan.bp.items:                     # the walls, and the mills on the hill
		if TownPlan.meta().buildings.has(it[0]) or it[0] == "Cargo": continue
		for x: Transform3D in it[1]:
			x.origin -= Vector3(o.x, 0, o.y)
			x.origin.y += plan.raised(Vector2(x.origin.x, x.origin.z))
			put.call(it[0], x, Color(1, 1, 1))
	var pieces := 0
	for p in town.pieces:
		if TownThings.is_thing(p[0]):                    # (Stage 2.34: a culture's own, by the nearest the sea's kit has, made as big)
			var t := TownThings.info(p[0])
			var like: String = LIKE.get(t["for"][0], "")
			if like == "" or Props.mesh(like) == null: continue
			var was: AABB = Props.mesh(like).get_aabb()
			var at: Transform3D = p[1].transform
			at.basis = at.basis.scaled_local(Vector3(float(t.w) / was.size.x, float(t.h) / was.size.y, float(t.d) / was.size.z))
			put.call(like, at, Color(1, 1, 1))
			pieces += 1
			continue
		if Props.mesh("Sea_" + p[0]) == null: continue
		put.call("Sea_" + p[0], p[1].transform, Color(1, 1, 1))
		pieces += 1
	# the ground, every few metres; under the quay's deck and before it, out of sight
	var step := 3 if plan.canals == null else 2
	var w := (plan.nx - 1) / step + 1
	var d := (plan.nz - 1) / step + 1
	var h := PackedFloat32Array()
	h.resize(w * d)
	for j in d:
		for i in w:
			var q := Vector2(plan.ox + i * step, plan.oz + j * step)
			var y := plan.h[j * step * plan.nx + i * step]
			if not plan.quay.is_empty():
				var u: Array = plan.quay_at(q)
				if u[1] < 1.0 and u[0] < plan.quay_w - 1.0 and u[0] > -8.0:
					y = minf(y, 0.6 if u[0] > 3.5 else -1.2)
			h[j * w + i] = y
	# lanes that go on outside the wall
	var lanes: Array = []
	for ln in plan.bp.ground[0]:
		var run: Array = []
		for q: Vector2 in ln[0]:
			if plan.inside_outline(q - o):
				if run.size() > 1: lanes.append([run, ln[1], ln[2]])
				run = []
			else: run.append(q)
		if run.size() > 1: lanes.append([run, ln[1], ln[2]])
	return {"pid": plan.pid, "kit": kit, "origin": o, "items": items, "count": n, "pieces": pieces, "ox": plan.ox, "oz": plan.oz, "w": w, "d": d, "step": step, "h": h,
		"lanes": lanes, "north": plan.bp.ground[3], "turn": atan2(plan.side.y, plan.side.x), "outline": plan.outline, "green": true, "map_a": _half(plan.streets.map_a.get_image(), true), "map_b": _half(plan.streets.map_b.get_image(), false),
		"map_rect": plan.streets.rect(), "canals": plan.canals.mesh(false) if plan.canals else null, "walks": WaterWalks.mesh(plan)}


## A map at a metre to the pixel; distances (metres, -4 .. 4) as bytes.
static func _half(src: Image, metres: bool) -> Image:
	var w := src.get_width() / 2
	var d := src.get_height() / 2
	var im := Image.create(w, d, false, Image.FORMAT_RGBA8)
	for j in d:
		for i in w:
			var c := (src.get_pixel(i * 2, j * 2) + src.get_pixel(i * 2 + 1, j * 2) + src.get_pixel(i * 2, j * 2 + 1) + src.get_pixel(i * 2 + 1, j * 2 + 1)) * 0.25
			if metres: c = Color(c.r / 8.0 + 0.5, c.g / 8.0 + 0.5, c.b / 8.0 + 0.5, c.a / 8.0 + 0.5)
			im.set_pixel(i, j, c)
	return im


# ------------------------------------------------------------------ raising it
## What the terrain leaves to the town: [the ground it covers (world), how deep to lower the terrain there].
static func pit(pid: String) -> Array:
	var d := data(pid)
	return [Rect2(d.origin + Vector2(d.ox, d.oz), Vector2((d.w - 1) * d.step, (d.d - 1) * d.step)), DEEP]


## Everything of it, into `into` (world coordinates). Returns the windmills' sails, to be turned.
static func raise(pid: String, into: Node3D, terrain_mat: Material) -> Array:
	var d := data(pid)
	Props.add_kit(d.kit)
	var at := Vector3(d.origin.x, 0, d.origin.y)
	var sails: Array = []
	for name: String in d.items:
		var xs: Array = (d.items[name][0] as Array).map(func(x: Transform3D) -> Transform3D: return Transform3D(x.basis, x.origin + at))
		var tints: Array = (d.items[name][1] as Array).map(func(c: Color) -> Color: return c.srgb_to_linear())
		var plain := tints.all(func(c: Color) -> bool: return c == Color(1, 1, 1))
		into.add_child(Props.multimesh(name, xs, [] if plain else tints))
		if name == "Windmill":
			for x: Transform3D in xs:
				var mi := MeshInstance3D.new()
				mi.mesh = Props.mesh("Windmill_Sails")
				mi.transform = x * Props.local_transform("Windmill_Sails")
				into.add_child(mi)
				sails.append(mi)
	_ground(d, into, terrain_mat)
	if d.get("canals") != null:
		var mi := MeshInstance3D.new()
		mi.mesh = d.canals
		mi.material_override = Harbours.material()
		mi.position = at
		into.add_child(mi)
	if d.get("walks") != null:                               # (Stage 2.71)
		var wm := MeshInstance3D.new()
		wm.mesh = d.walks
		wm.material_override = Harbours.material()
		wm.position = at
		into.add_child(wm)
	return sails


static func _ground(d: Dictionary, into: Node3D, terrain_mat: Material) -> void:
	var w: int = d.w
	var n_: int = d.d
	var st: float = d.step
	var h: PackedFloat32Array = d.h
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	v.resize(w * n_)
	n.resize(w * n_)
	for j in n_:
		for i in w:
			var k := j * w + i
			v[k] = Vector3(i * st, h[k], j * st)
			n[k] = Vector3(h[k - 1 if i > 0 else k] - h[k + 1 if i < w - 1 else k], 2.0 * st, h[k - w if j > 0 else k] - h[k + w if j < n_ - 1 else k]).normalized()
	for j in n_ - 1:
		for i in w - 1:
			var a := j * w + i
			ix.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var o: Vector2 = d.origin
	for street in [false, true]:                      # the country's own ground, and over it what the town laid on it
		if not street and terrain_mat == null: continue
		var mi := MeshInstance3D.new()
		mi.name = "SeaStreets" if street else "SeaGround"
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(o.x + d.ox, 0, o.y + d.oz)
		mi.visibility_range_end = 20000.0             # (it stands in for the terrain: as long as the town is there, so is this)
		mi.material_override = _streets(d) if street else terrain_mat
		into.add_child(mi)


static func _streets(d: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/town_street.gdshader")
	m.set_shader_parameter("street_map_a", ImageTexture.create_from_image(d.map_a))
	m.set_shader_parameter("street_map_b", ImageTexture.create_from_image(d.map_b))
	m.set_shader_parameter("packed_map", true)
	m.set_shader_parameter("streets", load("res://assets/towns/ground/streets.webp"))
	m.set_shader_parameter("streets_n", load("res://assets/towns/ground/streets_n.webp"))
	m.set_shader_parameter("tex_noise", load("res://assets/textures/foam_noise.png"))
	var r: Vector4 = d.map_rect
	m.set_shader_parameter("map_rect", Vector4(r.x + d.origin.x, r.y + d.origin.y, r.z, r.w))
	m.set_shader_parameter("turn", d.turn)
	m.set_shader_parameter("only", -1)
	if not d.has("green") and not d.kit in TownStreets.RAINED_ON and not TownStreets.WILDS.has(d.kit): m.set_shader_parameter("lush", TownStreets.lush(d.kit))
	m.set_shader_parameter("sand", 0.85 if d.kit in TownStreets.SANDY else 0.0)
	m.set_shader_parameter("shade_softness", 0.35)
	m.set_shader_parameter("wrap", 0.05)
	m.set_shader_parameter("rim_amount", 0.0)
	m.render_priority = -1
	return m


## Inside the town's edge?
static func inside(pid: String, q: Vector2) -> bool:
	var d := data(pid)
	return Geometry2D.is_point_in_polygon(q - (d.origin as Vector2), d.outline)
