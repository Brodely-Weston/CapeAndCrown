class_name Props
## Loads props.glb once and hands out cel-shaded meshes by object name (for MultiMesh instancing).

const NAMES := ["House_A", "House_B", "House_C", "House_D", "House_Flat_A", "House_Flat_B", "Church", "Minaret",
	"Tower", "Wall", "Warehouse", "Windmill", "Windmill_Sails", "Quay", "Pier", "Cargo",
	"Tree_StonePine", "Tree_Cypress", "Tree_Olive", "Tree_Palm", "Tree_Oak", "Tree_Fir", "Bush", "Rock_A", "Rock_B",
	"Cottage_A", "Cottage_B", "House_Tall", "Chapel", "Castle_Keep", "Tower_Square", "Boat_Beach", "SaltPan", "Terrace",
	# the North (Stage 1.23)
	"House_Tudor_A", "House_Tudor_B", "Cottage_Thatch", "House_French_A", "House_French_B", "House_Dutch_A", "House_Dutch_B",
	"House_Hanse", "House_Scots_A", "House_Scots_B", "House_Nordic_A", "House_Nordic_B", "Church_Gothic", "Church_Brick",
	"Warehouse_North",
	# East Asia (Stage 1.46)
	"House_China_A", "House_China_B", "House_Japan_A", "House_Japan_B", "House_Korea_A", "House_Korea_B", "Pagoda",
	"House_Russia_A", "House_Russia_B", "Church_Wooden",
	"House_Fale_A", "House_Fale_B", "House_Hale_A", "House_Hale_B", "Marae",
	"House_Plank_A", "House_Plank_B", "Totem_Pole", "House_Dome_A", "House_Dome_B", "Pyramid_Step", "Batey",
	"Longhouse", "Longhouse_Bark", "House_Cone_A", "House_Cone_B",
	# Lisbon's Paço da Ribeira (Stage 1.79)
	"Palace"]

static var _meshes := {}
static var _offsets := {}
static var _boxes := {}          # name -> AABB in the prop's own space (for footprints)
static var _src := {}            # name -> the glTF materials of its surfaces, as imported (Stage 1.55: for TownLod)
static var _names := {}          # mesh -> prop name


static func _load() -> void:
	var scene: Node = load("res://assets/models/props.glb").instantiate()
	for n in NAMES:
		var mi := scene.find_child(n, true, false) as MeshInstance3D
		if mi == null:
			push_warning("props.glb is missing " + n)
			continue
		var m: ArrayMesh = mi.mesh.duplicate()
		var src: Array = []
		for i in m.get_surface_count():
			src.append(m.surface_get_material(i))
			m.surface_set_material(i, ToonMaterials.convert_material(m.surface_get_material(i)))
		_meshes[n] = m
		_src[n] = src
		_names[m] = n
		_offsets[n] = mi.transform
		_boxes[n] = mi.transform * mi.mesh.get_aabb()
	scene.free()
	for n: String in ["Wall", "Tower", "Tower_Square"]: for of: String in FACED: _in_brick(n, of)


## Stage 2.58: the town walls of the Hanse and the Low Countries, the same pieces laid in brick ("Wall_Brick", "Tower_Brick", "Tower_Square_Brick").
## Stage 2.73: and those of China, in grey brick ("_Grey"), and of Japan ("_Eaves"): white plaster, with a tiled roof on posts over the walk along the top and over each tower.
const FACED := ["_Brick", "_Grey", "_Eaves", "_Pale", "_Rag"]
const LOW := ["_Pale", "_Rag"]                # (Stage 2.74: a palisade, a low wall of coral rag: pieces of their own, and no towers)
const FACE := {"_Brick": ["BrickDark", "brickdark", 1.75], "_Grey": ["BrickGrey", "brickgrey", 1.75], "_Eaves": ["Limewash", "limewash", 0.7], "tiles": ["TileGrey", "tilegrey", 1.0], "_Pale": ["PaleWood", "woodgrey", 1.0], "_Rag": ["CoralRag", "coralrag", 1.0]}

## "Wall_Grey" -> "Wall"
static func bare(name: String) -> String:
	for of: String in FACED: if name.ends_with(of): return name.trim_suffix(of)
	return name


static func _in_brick(n: String, of: String) -> void:
	var raw := (_meshes[n] as ArrayMesh).duplicate() as ArrayMesh
	for i in raw.get_surface_count(): raw.surface_set_material(i, _src[n][i])
	var m := brick(raw, of)
	var src: Array = []
	for i in m.get_surface_count():
		src.append(m.surface_get_material(i))
		m.surface_set_material(i, ToonMaterials.convert_material(src[i]))
	var nm := n + of
	_meshes[nm] = m
	_src[nm] = src
	_names[m] = nm
	_offsets[nm] = _offsets[n]
	_boxes[nm] = _boxes[n] if not (of in LOW and n == "Wall") else _offsets[n] * m.get_aabb()


## A mesh (with its materials as imported) laid in brick where it was of stone.
static func brick(from: Mesh, of := "_Brick") -> ArrayMesh:
	var m := ArrayMesh.new()
	if of in LOW and from.get_aabb().size.x > 11.0 and from.get_aabb().size.z < 4.0: return _low(of)
	if of in LOW: of = "_Brick"                                   # (it has no towers; whoever asks for one gets some)
	for i in from.get_surface_count():
		var a := from.surface_get_arrays(i)
		var was: Material = from.surface_get_material(i)
		if was.resource_name == "Stone" or was.resource_name == "Paving" and of != "_Eaves":
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			for k in uv.size(): uv[k] *= float(FACE[of][2])
			a[Mesh.ARRAY_TEX_UV] = uv
			was = _face(of)
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(i, was)
	if of == "_Eaves": _eaves(m)
	return m


static func _face(of: String) -> StandardMaterial3D:
	if not _faces.has(of):
		var b := StandardMaterial3D.new()
		b.resource_name = FACE[of][0]
		b.albedo_texture = load("res://assets/towns/cultures/textures/%s.webp" % FACE[of][1])
		b.normal_enabled = true
		b.normal_texture = load("res://assets/towns/cultures/textures/%s_n.webp" % FACE[of][1])
		b.normal_scale = 0.7
		_faces[of] = b
	return _faces[of]


## Stage 2.74: twelve metres of palisade: trunks set side by side in the ground, sharpened, two rails behind; or of a wall of coral rag, breast-high over a walk along the top. Their foot goes well into the ground; the ground is at about 0.9.
static func _low(of: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := func(p: Array, uv: Array) -> void:
		for k: int in ([0, 1, 2, 0, 2, 3] if p.size() == 4 else [0, 1, 2]):
			st.set_uv(uv[k])
			st.add_vertex(p[k])
	var box := func(lo: Vector3, hi: Vector3, by: float) -> void:
		var c := [Vector3(lo.x, 0, lo.z), Vector3(hi.x, 0, lo.z), Vector3(hi.x, 0, hi.z), Vector3(lo.x, 0, hi.z)]
		for k in 4:
			var a: Vector3 = c[k]
			var b: Vector3 = c[(k + 1) % 4]
			var l := a.distance_to(b)
			face.call([a + Vector3.UP * lo.y, b + Vector3.UP * lo.y, b + Vector3.UP * hi.y, a + Vector3.UP * hi.y], [Vector2(0, -lo.y) * by, Vector2(l, -lo.y) * by, Vector2(l, -hi.y) * by, Vector2(0, -hi.y) * by])
		face.call([c[0] + Vector3.UP * hi.y, c[1] + Vector3.UP * hi.y, c[2] + Vector3.UP * hi.y, c[3] + Vector3.UP * hi.y], [Vector2(lo.x, lo.z) * by, Vector2(hi.x, lo.z) * by, Vector2(hi.x, hi.z) * by, Vector2(lo.x, hi.z) * by])
	if of == "_Rag":
		box.call(Vector3(-6.05, -3.0, -1.1), Vector3(6.05, 3.6, 1.1), 0.33)
		for e: float in [-0.85, 0.85]: box.call(Vector3(-6.05, 3.55, e - 0.25), Vector3(6.05, 4.3, e + 0.25), 0.33)
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = 41
		for i in 40:
			var x := -5.85 + i * 0.3
			var r := rng.randf_range(0.135, 0.165)
			var top := rng.randf_range(3.75, 4.15)
			var z := rng.randf_range(-0.03, 0.03)
			var u := rng.randf()
			for k in 5:
				var a := k * TAU / 5.0 + i
				var b := a + TAU / 5.0
				var p := Vector3(x + cos(a) * r, 0, z + sin(a) * r)
				var q := Vector3(x + cos(b) * r, 0, z + sin(b) * r)
				face.call([p + Vector3.DOWN * 2.5, q + Vector3.DOWN * 2.5, q + Vector3.UP * top, p + Vector3.UP * top], [Vector2(1.2, u + k * 0.1), Vector2(1.2, u + k * 0.1 + 0.1), Vector2(-top * 0.5, u + k * 0.1 + 0.1), Vector2(-top * 0.5, u + k * 0.1)])
				face.call([p + Vector3.UP * top, q + Vector3.UP * top, Vector3(x, top + 0.42, z)], [Vector2(u, 0), Vector2(u + 0.1, 0), Vector2(u + 0.05, 0.2)])
		for y: float in [1.9, 3.2]: box.call(Vector3(-6.0, y - 0.06, 0.13), Vector3(6.0, y + 0.06, 0.25), 0.5)
	st.generate_normals()
	st.generate_tangents()
	var m := st.commit()
	m.surface_set_material(0, _face(of))
	return m


## The roof of tiles over a piece of wall (as long as it is), or, four-sided, over a square tower.
static func _eaves(m: ArrayMesh) -> void:
	var box := m.get_aabb()
	var wall := box.size.x > 11.0 and box.size.z < 4.0
	if not wall and box.end.y < 11.5: return                      # (a tower's lower storeys)
	var tiles := SurfaceTool.new()
	tiles.begin(Mesh.PRIMITIVE_TRIANGLES)
	var posts := SurfaceTool.new()
	posts.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(st: SurfaceTool, p: Array, uv: Array) -> void:
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv[k])
			st.add_vertex(p[k])
	var post := func(x: float, z: float, y0: float, y1: float, r: float) -> void:
		var c := [Vector3(x - r, 0, z - r), Vector3(x + r, 0, z - r), Vector3(x + r, 0, z + r), Vector3(x - r, 0, z + r)]
		for k in 4: quad.call(posts, [c[(k + 1) % 4] + Vector3.UP * y0, c[k] + Vector3.UP * y0, c[k] + Vector3.UP * y1, c[(k + 1) % 4] + Vector3.UP * y1], [Vector2(0, y0), Vector2(r, y0), Vector2(r, y1), Vector2(0, y1)])
	if wall:
		var y := 10.35
		for e: float in [-1.0, 1.0]:
			var a := Vector3(-6.0 * e, y, 1.75 * e)
			var b := Vector3(6.0 * e, y, 1.75 * e)
			var up := Vector3(0, 0.95, -1.75 * e)
			quad.call(tiles, [a, a + up, b + up, b], [Vector2(0, 0), Vector2(0, 1), Vector2(6, 1), Vector2(6, 0)])
			quad.call(tiles, [b, b + up, a + up, a].map(func(v: Vector3) -> Vector3: return v - Vector3.UP * 0.12), [Vector2(0, 0), Vector2(0, 1), Vector2(6, 1), Vector2(6, 0)])
			quad.call(tiles, [a - Vector3.UP * 0.12, a, b, b - Vector3.UP * 0.12], [Vector2(0, 0), Vector2(0, 0.06), Vector2(6, 0.06), Vector2(6, 0)])
			for k in 4: post.call(-4.5 + k * 3.0, e * 1.0, 8.2, y + 0.4, 0.09)
		quad.call(posts, [Vector3(6, y + 0.9, 0.14), Vector3(6, y + 1.12, 0), Vector3(-6, y + 1.12, 0), Vector3(-6, y + 0.9, 0.14)], [Vector2.ZERO, Vector2(0, 1), Vector2(6, 1), Vector2(6, 0)])
		quad.call(posts, [Vector3(-6, y + 0.9, -0.14), Vector3(-6, y + 1.12, 0), Vector3(6, y + 1.12, 0), Vector3(6, y + 0.9, -0.14)], [Vector2.ZERO, Vector2(0, 1), Vector2(6, 1), Vector2(6, 0)])
	else:
		var y := box.end.y + 1.1
		var c := box.get_center()
		var r := box.size.x * 0.5 + 0.75
		var q := [Vector3(c.x - r, y, c.z + r), Vector3(c.x + r, y, c.z + r), Vector3(c.x + r, y, c.z - r), Vector3(c.x - r, y, c.z - r)]
		var h := r * 0.35
		var t := [Vector3(c.x - h, y + 2.1, c.z + h), Vector3(c.x + h, y + 2.1, c.z + h), Vector3(c.x + h, y + 2.1, c.z - h), Vector3(c.x - h, y + 2.1, c.z - h)]
		var top := Vector3(c.x, y + 3.6, c.z)
		for k in 4:
			var n := (k + 1) % 4
			quad.call(tiles, [q[k], t[k], t[n], q[n]], [Vector2(0, 0), Vector2(1.4, 1.6), Vector2(3.0, 1.6), Vector2(4.4, 0)])
			quad.call(tiles, [t[k], top, top, t[n]], [Vector2(1.4, 1.6), Vector2(2.2, 2.6), Vector2(2.2, 2.6), Vector2(3.0, 1.6)])
			quad.call(tiles, [q[n], t[n], t[k], q[k]].map(func(v: Vector3) -> Vector3: return v - Vector3.UP * 0.15), [Vector2(4.4, 0), Vector2(3.0, 1.6), Vector2(1.4, 1.6), Vector2(0, 0)])
			quad.call(tiles, [q[k] - Vector3.UP * 0.15, q[k], q[n], q[n] - Vector3.UP * 0.15], [Vector2(0, 0), Vector2(0, 0.06), Vector2(4, 0.06), Vector2(4, 0)])
			var p := Vector3(c.x + (r - 1.35) * (1 if k in [1, 2] else -1), 0, c.z + (r - 1.35) * (1 if k in [0, 1] else -1))
			post.call(p.x, p.z, box.end.y - 1.0, y + 0.5, 0.14)
	var wood := StandardMaterial3D.new()
	wood.resource_name = "WoodDark"
	wood.albedo_color = Color(0.30, 0.20, 0.13)
	for e: Array in [[tiles, _face("tiles")], [posts, wood]]:
		(e[0] as SurfaceTool).generate_normals()
		(e[0] as SurfaceTool).generate_tangents()
		(e[0] as SurfaceTool).commit(m)
		m.surface_set_material(m.get_surface_count() - 1, e[1])

static var _faces := {}


## Stage 2.29: a culture's town kit as it is seen from the sea (assets/towns/sea_<kit>.glb), among the props as "Sea_<name>". Its
## materials are the props' own wherever these have one of that name.
static var _kits := {}


static func add_kit(kit: String) -> void:
	if _kits.has(kit): return
	if _meshes.is_empty(): _load()
	_kits[kit] = true
	var own := {}                    # material name -> [as imported, as drawn]
	for n: String in _src:
		for i in _src[n].size():
			var m: Material = _src[n][i]
			if m and not own.has(m.resource_name): own[m.resource_name] = [m, (_meshes[n] as Mesh).surface_get_material(i)]
	var scene: Node = load("res://assets/towns/sea_%s.glb" % kit).instantiate()
	for mi: MeshInstance3D in scene.find_children("Sea_*", "MeshInstance3D", true, false):
		var m: ArrayMesh = mi.mesh.duplicate()
		var src: Array = []
		for i in m.get_surface_count():
			var s := m.surface_get_material(i)
			if not own.has(s.resource_name): own[s.resource_name] = [s, ToonMaterials.convert_material(s)]
			src.append(own[s.resource_name][0])
			m.surface_set_material(i, own[s.resource_name][1])
		var n := String(mi.name)
		_meshes[n] = m
		_src[n] = src
		_names[m] = n
		_offsets[n] = mi.transform
		_boxes[n] = mi.transform * mi.mesh.get_aabb()
	scene.free()


static func mesh(name: String) -> Mesh:
	if _meshes.is_empty():
		_load()
	return _meshes.get(name)


## The prop a mesh from mesh() is ("" for any other mesh).
static func name_of(m: Mesh) -> String:
	if _meshes.is_empty():
		_load()
	return _names.get(m, "")


## The prop's surfaces' materials as imported from props.glb (names, colours, textures).
static func source_materials(name: String) -> Array:
	if _meshes.is_empty():
		_load()
	return _src.get(name, [])


## The prop's own transform inside props.glb (e.g. windmill sails sit at the hub).
static func local_transform(name: String) -> Transform3D:
	if _meshes.is_empty():
		_load()
	return _offsets.get(name, Transform3D.IDENTITY)


## The prop's footprint on the ground (x, z in its own space), from its bounding box.
static func footprint(name: String) -> Rect2:
	if _meshes.is_empty():
		_load()
	var b: AABB = _boxes.get(name, AABB(Vector3(-3, 0, -3), Vector3(6, 6, 6)))
	return Rect2(b.position.x, b.position.z, b.size.x, b.size.z)


## How far below its own floor a prop's walls or footing go (0 or less).
static func bottom(name: String) -> float:
	if _meshes.is_empty():
		_load()
	return (_boxes[name] as AABB).position.y if _boxes.has(name) else 0.0


## Build a MultiMeshInstance3D for a list of transforms (optional per-instance colours).
## Stage 1.78: while `record` is an array, what is laid out is noted there too, as [name, transforms, colours] -- the
## blueprint a walkable town is made from (scripts/town_plan.gd).
static var record = null


static func multimesh(name: String, xforms: Array, colors: Array = [], cast_shadows := true, visible_to := 0.0) -> MultiMeshInstance3D:
	if record != null: record.append([name, xforms.duplicate(), colors.duplicate()])
	# centre the node on its instances so visibility ranges and culling use the right distance
	var centre := Vector3.ZERO
	for t: Transform3D in xforms:
		centre += t.origin
	centre /= maxf(1.0, xforms.size())
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh(name)
	mm.instance_count = xforms.size()
	for k in xforms.size():
		var t: Transform3D = xforms[k]
		t.origin -= centre
		mm.set_instance_transform(k, t)
		if mm.use_colors:
			mm.set_instance_color(k, colors[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if record != null: mmi.set_meta("prop", name)
	mmi.position = centre
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if visible_to > 0.0:
		mmi.visibility_range_end = visible_to
		mmi.visibility_range_end_margin = visible_to * 0.1
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return mmi
