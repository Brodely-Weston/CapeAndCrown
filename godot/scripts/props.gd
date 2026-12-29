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
	for n: String in ["Wall", "Tower", "Tower_Square"]: _in_brick(n)


## Stage 2.58: the town walls of the Hanse and the Low Countries, the same pieces laid in brick ("Wall_Brick", "Tower_Brick", "Tower_Square_Brick").
const BRICK := "res://assets/towns/cultures/textures/brickdark"

static func _in_brick(n: String) -> void:
	var raw := (_meshes[n] as ArrayMesh).duplicate() as ArrayMesh
	for i in raw.get_surface_count(): raw.surface_set_material(i, _src[n][i])
	var m := brick(raw)
	var src: Array = []
	for i in m.get_surface_count():
		src.append(m.surface_get_material(i))
		m.surface_set_material(i, ToonMaterials.convert_material(src[i]))
	var nm := n + "_Brick"
	_meshes[nm] = m
	_src[nm] = src
	_names[m] = nm
	_offsets[nm] = _offsets[n]
	_boxes[nm] = _boxes[n]


## A mesh (with its materials as imported) laid in brick where it was of stone.
static func brick(from: Mesh) -> ArrayMesh:
	var m := ArrayMesh.new()
	for i in from.get_surface_count():
		var a := from.surface_get_arrays(i)
		var was: Material = from.surface_get_material(i)
		if was.resource_name in ["Stone", "Paving"]:
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			for k in uv.size(): uv[k] *= 1.75
			a[Mesh.ARRAY_TEX_UV] = uv
			if _brick == null:
				_brick = StandardMaterial3D.new()
				_brick.resource_name = "BrickDark"
				_brick.albedo_texture = load(BRICK + ".webp")
				_brick.normal_enabled = true
				_brick.normal_texture = load(BRICK + "_n.webp")
				_brick.normal_scale = 0.7
			was = _brick
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(i, was)
	return m

static var _brick: StandardMaterial3D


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
