class_name Decor
## Small town decor (Stage 1.31), built from primitive shapes with vertex colours and drawn with the toon shader:
## garden walls and fences for yards, wells, market stalls, a Portuguese pelourinho (the pillory-column that marked a
## town's charter) or a market cross, kitchen-garden plots, woodpiles, haystacks, carts, water jars and barrels.
## Local axes as the props: +Z is the front, lengths run along X. multimesh(name, xforms) instances one.

const WOOD := Color(0.45, 0.32, 0.2)
const DARK_WOOD := Color(0.3, 0.21, 0.13)
const STONE := Color(0.68, 0.65, 0.6)
const WHITEWASH := Color(0.94, 0.92, 0.87)
const TERRACOTTA := Color(0.74, 0.42, 0.27)
const SOIL := Color(0.36, 0.26, 0.17)
const GREEN := Color(0.36, 0.52, 0.24)
const STRAW := Color(0.82, 0.7, 0.38)

static var _meshes := {}
static var _mat: Material


## Footprint half extents (x, z) of each piece, for the town's overlap checks.
const SIZE := {
	"fence": Vector2(2.1, 0.15), "wall_white": Vector2(2.1, 0.3), "wall_stone": Vector2(2.1, 0.3),
	"well": Vector2(1.1, 1.1), "stall_red": Vector2(1.6, 1.0), "stall_ochre": Vector2(1.6, 1.0), "stall_blue": Vector2(1.6, 1.0),
	"pelourinho": Vector2(1.3, 1.3), "cross": Vector2(1.3, 1.3), "plot": Vector2(2.1, 1.6), "woodpile": Vector2(1.3, 0.6),
	"haystack": Vector2(1.6, 1.6), "cart": Vector2(1.5, 1.0), "jars": Vector2(0.9, 0.7), "barrels": Vector2(0.9, 0.8),
}


static func mesh(name: String) -> ArrayMesh:
	if not _meshes.has(name):
		_meshes[name] = _build(name)
	return _meshes[name]


static func material() -> Material:
	if _mat == null:
		_mat = ToonMaterials.make(Color(1, 1, 1), true, true)
	return _mat


static func multimesh(name: String, xforms: Array) -> MultiMeshInstance3D:
	if Props.record != null: Props.record.append([name, xforms.duplicate(), []])      # (a town's blueprint: see Props.record)
	var centre := Vector3.ZERO
	for t: Transform3D in xforms: centre += t.origin
	centre /= maxf(1.0, xforms.size())
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh(name)
	mm.instance_count = xforms.size()
	for k in xforms.size():
		var t: Transform3D = xforms[k]
		t.origin -= centre
		mm.set_instance_transform(k, t)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if Props.record != null: mmi.set_meta("prop", name)
	mmi.material_override = material()
	mmi.position = centre
	return mmi


# ------------------------------------------------------------------ the pieces
static func _build(name: String) -> ArrayMesh:
	var b := _Builder.new()
	match name:
		"fence":
			for x: float in [-2.0, -0.67, 0.67, 2.0]:
				b.box(Vector3(0.12, 1.15, 0.12), Vector3(x, 0.55, 0), DARK_WOOD)
			for y: float in [0.45, 0.88]:
				b.box(Vector3(4.1, 0.08, 0.06), Vector3(0, y, 0.05), WOOD)
		"wall_white", "wall_stone":
			var c := WHITEWASH if name == "wall_white" else STONE
			b.box(Vector3(4.2, 1.2, 0.5), Vector3(0, 0.5, 0), c)
			b.box(Vector3(4.2, 0.12, 0.62), Vector3(0, 1.12, 0), c.darkened(0.12) if name == "wall_white" else c.darkened(0.2))
		"plinth_stone", "plinth_earth":           # (Stage 2.29: a metre each way, its top at 0: Towns._lay_plinths stretches it)
			var c := ToonMaterials.in_mesh(Color(0.56, 0.53, 0.47) if name == "plinth_stone" else Color(0.50, 0.42, 0.30))
			b.box(Vector3(1.0, 1.0, 1.0), Vector3(0, -0.5, 0), c)
			if name == "plinth_stone": b.box(Vector3(1.03, 0.10, 1.03), Vector3(0, -0.055, 0), c.lightened(0.12))
		"well":
			b.cyl(1.0, 0.9, Vector3(0, 0.35, 0), STONE, 12)
			b.cyl(0.78, 0.05, Vector3(0, 0.81, 0), Color(0.15, 0.17, 0.2), 12)
			for x: float in [-0.85, 0.85]:
				b.box(Vector3(0.14, 2.2, 0.14), Vector3(x, 1.4, 0), DARK_WOOD)
			b.box(Vector3(1.9, 0.12, 0.12), Vector3(0, 2.4, 0), DARK_WOOD)
			b.box(Vector3(0.3, 0.32, 0.3), Vector3(0.25, 1.6, 0), WOOD)
			b.prism(Vector3(2.3, 0.6, 1.0), Vector3(0, 2.75, 0), TERRACOTTA)
		"stall_red", "stall_ochre", "stall_blue":
			var cloth: Color = {"stall_red": Color(0.7, 0.24, 0.18), "stall_ochre": Color(0.85, 0.64, 0.28), "stall_blue": Color(0.3, 0.42, 0.62)}[name]
			b.box(Vector3(2.8, 0.12, 1.3), Vector3(0, 0.85, 0), WOOD)
			b.box(Vector3(2.6, 0.75, 1.1), Vector3(0, 0.4, 0), DARK_WOOD)
			for x: float in [-1.35, 1.35]:
				for z: float in [-0.6, 0.6]:
					b.box(Vector3(0.1, 2.3, 0.1), Vector3(x, 1.15, z), DARK_WOOD)
			b.prism(Vector3(3.2, 0.5, 1.8), Vector3(0, 2.5, 0), cloth)
			b.box(Vector3(0.5, 0.3, 0.4), Vector3(-0.8, 1.06, 0.1), Color(0.55, 0.4, 0.22))
			b.box(Vector3(0.45, 0.25, 0.45), Vector3(0.1, 1.04, -0.1), Color(0.78, 0.6, 0.3))
			b.cyl(0.22, 0.3, Vector3(0.8, 1.06, 0.15), TERRACOTTA, 8)
		"pelourinho":
			b.cyl(1.25, 0.3, Vector3(0, 0.15, 0), STONE, 8)
			b.cyl(0.9, 0.3, Vector3(0, 0.45, 0), STONE, 8)
			b.cyl(0.22, 3.4, Vector3(0, 2.3, 0), STONE.lightened(0.1), 8)
			b.box(Vector3(0.7, 0.3, 0.7), Vector3(0, 4.1, 0), STONE)
			b.cyl(0.18, 0.4, Vector3(0, 4.45, 0), STONE.darkened(0.1), 8)
		"cross":
			b.cyl(1.25, 0.3, Vector3(0, 0.15, 0), STONE, 8)
			b.cyl(0.9, 0.3, Vector3(0, 0.45, 0), STONE, 8)
			b.box(Vector3(0.36, 3.2, 0.36), Vector3(0, 2.2, 0), STONE)
			b.box(Vector3(1.3, 0.3, 0.3), Vector3(0, 3.3, 0), STONE)
		"plot":
			b.box(Vector3(4.2, 0.2, 3.2), Vector3(0, 0.1, 0), SOIL)
			for z: float in [-1.1, -0.37, 0.37, 1.1]:
				b.box(Vector3(3.8, 0.3, 0.32), Vector3(0, 0.3, z), GREEN)
		"woodpile":
			b.box(Vector3(2.4, 1.0, 1.0), Vector3(0, 0.5, 0), Color(0.5, 0.36, 0.22))
			b.box(Vector3(2.5, 0.08, 1.1), Vector3(0, 1.04, 0), DARK_WOOD)
			b.box(Vector3(2.42, 0.9, 0.04), Vector3(0, 0.48, 0.5), Color(0.72, 0.58, 0.38))
		"haystack":
			b.cone(1.6, 2.8, Vector3(0, 1.4, 0), STRAW, 10)
			b.box(Vector3(0.1, 0.8, 0.1), Vector3(0, 3.0, 0), DARK_WOOD)
		"cart":
			b.box(Vector3(2.4, 0.15, 1.4), Vector3(0, 0.85, 0), WOOD)
			for z: float in [-0.68, 0.68]:
				b.box(Vector3(2.4, 0.45, 0.08), Vector3(0, 1.1, z), WOOD)
				b.wheel(0.55, 0.12, Vector3(0.1, 0.55, z * 1.12), DARK_WOOD)
				b.box(Vector3(1.6, 0.08, 0.08), Vector3(-1.9, 0.75, z * 0.6), DARK_WOOD)
		"jars":
			for o: Vector3 in [Vector3(-0.4, 0, 0), Vector3(0.3, 0, -0.2), Vector3(0.25, 0, 0.4)]:
				b.cyl(0.3, 0.85, o + Vector3(0, 0.42, 0), TERRACOTTA, 10)
				b.cyl(0.16, 0.12, o + Vector3(0, 0.9, 0), TERRACOTTA.darkened(0.15), 8)
		"barrels":
			for o: Vector3 in [Vector3(-0.45, 0, 0), Vector3(0.45, 0, 0.1), Vector3(0, 0, -0.5)]:
				b.cyl(0.4, 0.9, o + Vector3(0, 0.45, 0), Color(0.52, 0.36, 0.2), 10)
				b.cyl(0.42, 0.06, o + Vector3(0, 0.75, 0), Color(0.25, 0.22, 0.2), 10)
	return b.commit()


## Collects primitive shapes, moved into place and painted, into one mesh.
class _Builder:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()

	func _add(prim: PrimitiveMesh, xf: Transform3D, col: Color) -> void:
		var arr := prim.get_mesh_arrays()
		var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var pi: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var base := v.size()
		for k in pv.size():
			v.append(xf * pv[k])
			n.append((xf.basis * pn[k]).normalized())
			c.append(col)
		for k in pi.size():
			idx.append(base + pi[k])

	func box(size: Vector3, at: Vector3, col: Color) -> void:
		var m := BoxMesh.new()
		m.size = size
		_add(m, Transform3D(Basis(), at), col)

	func cyl(r: float, h: float, at: Vector3, col: Color, sides := 10) -> void:
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r
		m.height = h
		m.radial_segments = sides
		m.rings = 1
		_add(m, Transform3D(Basis(), at), col)

	func cone(r: float, h: float, at: Vector3, col: Color, sides := 10) -> void:
		var m := CylinderMesh.new()
		m.top_radius = 0.15
		m.bottom_radius = r
		m.height = h
		m.radial_segments = sides
		m.rings = 2
		_add(m, Transform3D(Basis(), at), col)

	func wheel(r: float, w: float, at: Vector3, col: Color) -> void:
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r
		m.height = w
		m.radial_segments = 12
		m.rings = 1
		_add(m, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), at), col)

	func prism(size: Vector3, at: Vector3, col: Color) -> void:
		var m := PrismMesh.new()
		m.size = size
		_add(m, Transform3D(Basis(), at), col)

	func commit() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m
