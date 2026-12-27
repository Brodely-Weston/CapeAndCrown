class_name TownLod
## Stage 1.55: a town's far version. Seen from more than a kilometre off, a town's buildings are drawn as one merged
## mesh of plain blocks -- each building's walls a box in their own colour (and the house's tint), a pitched roof a
## gable over them -- in one draw call with no outline pass, instead of every house in full with its doors,
## shutters and trim. Small things (cargo, boats drawn up on the beach, windmill sails, market stalls) are not
## drawn past a few hundred metres at all.

const PROXY_DIST := 1000.0      # buildings drawn in full nearer than this, as blocks beyond
const DETAIL_DIST := 600.0      # small things not drawn beyond this
const FADE := 80.0
const SWAP := 40.0              # Stage 2.41: and changed over this much farther out than in, so as not to waver
const BUILDINGS := ["House", "Cottage", "Church", "Chapel", "Minaret", "Tower", "Wall", "Warehouse", "Castle", "Pagoda",
	"Marae", "Pyramid", "Windmill", "Longhouse", "Palace",
	"Sea_Row", "Sea_Shop", "Sea_Works", "Sea_Hall", "Sea_Chapel"]      # (Stage 2.29: a walkable town's own buildings, SeaTown)
const DETAILS := ["Cargo", "Boat_Beach", "Windmill_Sails", "Totem_Pole"]
const ROOFS := ["RoofTile", "RoofTileGreen", "RoofTileDark", "Thatch", "Slate", "RoofGrey", "Shingle", "Turf"]
## surfaces left out of the blocks: the small dark bits (doors, shutters, ironwork, trim, windows)
const SKIP := ["Dark", "Door", "ShutterGreen", "ShutterBlue", "Iron", "Trim", "Canvas", "Glass", "Window"]

static var _parts := {}          # prop name -> [[AABB, Color, tinted, roof], ...]
static var _tex := {}            # texture -> its average colour
static var _mat: ShaderMaterial


static func is_building(name: String) -> bool:
	if name == "" or name == "Windmill_Sails" or "_Side" in name:
		return false
	for b: String in BUILDINGS:
		if name.begins_with(b): return true
	return false


static func is_detail(name: String) -> bool:
	return name in DETAILS or (name.begins_with("Sea_") and ("_Side" in name or not is_building(name)))


## Give a freshly built town (its holder node, not yet in the tree) its far version and its detail ranges.
## Returns the triangles [in full, in the far version] of its buildings.
static func dress(holder: Node3D, centre: Vector3) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var full_tris := 0
	var near: Array = []
	var linear := RenderingServer.get_current_rendering_method() != "gl_compatibility"
	for n in holder.get_children():
		if n is MultiMeshInstance3D:
			var mmi := n as MultiMeshInstance3D
			var mm := mmi.multimesh
			var name := Props.name_of(mm.mesh)
			if is_detail(name) or (name == "" and n.get_meta("detail", true)):
				_range(mmi, 0.0, DETAIL_DIST)
			elif is_building(name):
				near.append(mmi)
				var parts := _parts_of(name)
				for k in mm.instance_count:
					var xf := mmi.transform * mm.get_instance_transform(k)
					xf.origin -= centre
					var tint := mm.get_instance_color(k) if mm.use_colors else Color(1, 1, 1)
					var shade := tint.linear_to_srgb()
					for pt: Array in parts:
						var c: Color = pt[1]
						if pt[2]: c = Color(c.r * tint.r, c.g * tint.g, c.b * tint.b) if linear else Color(c.r * shade.r, c.g * shade.g, c.b * shade.b)
						if pt[3]: _gable(verts, norms, cols, xf, pt[0], c)
						else: _box(verts, norms, cols, xf, pt[0], c)
				for i in mm.mesh.get_surface_count():
					full_tris += mm.mesh.surface_get_array_index_len(i) / 3 * mm.instance_count
		elif n is MeshInstance3D and (n as MeshInstance3D).mesh == Props.mesh("Windmill_Sails"):
			_range(n, 0.0, DETAIL_DIST)
	if verts.is_empty():
		return [0, 0]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "FarTown"
	mi.mesh = mesh
	mi.material_override = _material()
	mi.position = centre
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	holder.set_meta("lod", [near, mi, centre])
	holder.set_meta("lod_near", true)
	mi.visible = false
	return [full_tris, verts.size() / 3]


## Stage 1.71: hold a town at full detail however far off it is seen (the prologue's sweeps, which cross the distance
## where it would change), or give it its ranges back.
static func hold_full(holder: Node3D, on: bool) -> void:
	holder.set_meta("lod_held", on)
	if on: _show(holder, true)
	for n in holder.get_children():
		if n.has_meta("lod_end"):
			(n as GeometryInstance3D).visibility_range_end = 5000.0 if on else float(n.get_meta("lod_end"))


## Stage 2.41: the houses or the blocks, all of a town at once and never both. (They had faded into one another by the engine's ranges: a house half transparent showed its own black
## outline shell and its inside through its walls, and where the two stood in the same place they fought for the pixels.) Asked four times a second (towns.gd).
static func swap(holder: Node3D, from: Vector3) -> void:
	if not holder.has_meta("lod") or holder.get_meta("lod_held", false): return
	var d := from.distance_to(holder.get_meta("lod")[2])
	var now: bool = holder.get_meta("lod_near")
	if d > PROXY_DIST + (SWAP if now else 0.0) == now: _show(holder, not now)


static func _show(holder: Node3D, near: bool) -> void:
	if not holder.has_meta("lod"): return
	var l: Array = holder.get_meta("lod")
	holder.set_meta("lod_near", near)
	for n: Node3D in l[0]: n.visible = near
	(l[1] as Node3D).visible = not near


static func _range(gi: GeometryInstance3D, begin: float, end: float) -> void:
	gi.visibility_range_begin = begin
	gi.visibility_range_end = end
	gi.set_meta("lod_end", end)
	gi.visibility_range_end_margin = FADE
	gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED          # (Stage 2.41: see swap)


static func _material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = ToonMaterials.TOON
		_mat.set_shader_parameter("use_vertex_color", true)
		_mat.set_shader_parameter("albedo", Color(1, 1, 1))
	return _mat


## A prop's blocks: one per surface that counts (walls, roofs, the big timber and stone parts), sized to the surface
## and coloured as it is (its material's colour times its texture's average).
static func _parts_of(name: String) -> Array:
	if _parts.has(name):
		return _parts[name]
	var out: Array = []
	var mesh: Mesh = Props.mesh(name)
	var src: Array = Props.source_materials(name)
	var whole := mesh.get_aabb()
	var vol_min := whole.size.x * whole.size.y * whole.size.z * 0.01
	for i in mesh.get_surface_count():
		var m = src[i] if i < src.size() else null
		var mname: String = m.resource_name if m else ""
		var skip := false
		for s: String in SKIP:
			if mname.begins_with(s): skip = true
		if skip: continue
		var vs: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		if vs.is_empty(): continue
		var bb := AABB(vs[0], Vector3.ZERO)
		for v in vs: bb = bb.expand(v)
		if bb.size.x * bb.size.y * bb.size.z < vol_min and not (mname in ROOFS): continue
		var c := Color(0.8, 0.8, 0.8)
		if m is BaseMaterial3D:
			c = (m as BaseMaterial3D).albedo_color
			var t: Texture2D = (m as BaseMaterial3D).albedo_texture
			if t: c *= _avg(t)
		var col := ToonMaterials.in_mesh(Color(c.r, c.g, c.b))
		if mname in ROOFS:                    # (Stage 2.29: a church's spire has a roof of its own, or one great wedge covered nave and tower)
			for r: AABB in _apart(vs, mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]):
				if r.size.x * r.size.z > 1.5: out.append([r, col, false, true, mname])
		else: out.append([bb, col, mname.begins_with("Plaster"), false, mname])
	# beams and frames ("Wood") would box in plastered or stone walls: kept only where there are no other walls
	var walls := false
	for pt: Array in out:
		if not pt[3] and pt[4] != "Wood": walls = true
	if walls:
		out = out.filter(func(pt): return pt[4] != "Wood")
	# under a pitched roof, the walls and timbers stop at the eaves (their boxes would bury the roof: a house's gable
	# ends, a church's roof timbers); parts wholly above the eaves are left out
	var eaves := INF
	for pt: Array in out:
		if pt[3]: eaves = minf(eaves, (pt[0] as AABB).position.y)
	if eaves < INF:
		var kept: Array = []
		for pt: Array in out:
			var bb: AABB = pt[0]
			if not pt[3] and bb.end.y > eaves + 0.3:
				if bb.position.y > eaves - 1.0:
					continue
				bb.size.y = eaves + 0.3 - bb.position.y
				pt[0] = bb
			kept.append(pt)
		# ... and under a roof that stands higher than the rest (a tower's), its own walls
		var wall: Array = []
		for pt: Array in kept:
			if not pt[3] and (wall.is_empty() or (pt[0] as AABB).get_volume() > (wall[0] as AABB).get_volume()): wall = pt
		if not wall.is_empty():
			for pt: Array in kept.duplicate():
				var r: AABB = pt[0]
				if pt[3] and r.position.y > eaves + 2.5:
					var g := r.grow(-minf(0.4, minf(r.size.x, r.size.z) * 0.2))
					kept.append([AABB(Vector3(g.position.x, 0, g.position.z), Vector3(g.size.x, r.position.y + 0.3, g.size.z)), wall[1], wall[2], false, wall[4]])
		out = kept
	if name == "Palace":                    # its tower stands above the eaves of the rest
		out.append([AABB(Vector3(-15.5, 0, -6.7), Vector3(10.6, 15.2, 13.4)), ToonMaterials.in_mesh(Color(0.80, 0.78, 0.72)), false, false, "Stone"])
	_parts[name] = out
	return out


## The separate roofs of one surface: its triangles joined where they share a corner, and those joined that lie over one another.
static func _apart(vs: PackedVector3Array, ix: PackedInt32Array) -> Array:
	var at := {}                              # corner -> which group
	var boxes: Array = []
	var into: Array = []
	var top := func(k: int) -> int:
		while into[k] != k: k = into[k]
		return k
	for t in range(0, ix.size() if ix.size() else vs.size(), 3):
		var g := -1
		var box := AABB()
		for e in 3:
			var p: Vector3 = vs[ix[t + e]] if ix.size() else vs[t + e]
			box = AABB(p, Vector3.ZERO) if e == 0 else box.expand(p)
			var k := Vector3i((p * 50.0).round())
			if at.has(k):
				var o: int = top.call(at[k])
				if g < 0: g = o
				elif o != g:
					into[o] = g
					boxes[g] = (boxes[g] as AABB).merge(boxes[o])
			at[k] = g
		if g < 0:
			g = boxes.size()
			boxes.append(box)
			into.append(g)
		else: boxes[g] = (boxes[g] as AABB).merge(box)
		for e in 3: at[Vector3i(((vs[ix[t + e]] if ix.size() else vs[t + e]) * 50.0).round())] = g
	var out: Array = []
	for k in boxes.size(): if into[k] == k: out.append(boxes[k])
	var again := true
	while again:
		again = false
		for i in out.size():
			for j in range(i + 1, out.size()):
				var a: AABB = out[i]
				var b: AABB = out[j]
				var w := minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x)
				var d := minf(a.end.z, b.end.z) - maxf(a.position.z, b.position.z)
				var least := minf(a.size.x * a.size.z, b.size.x * b.size.z)
				if w > -0.05 and d > -0.05 and (least < 1.5 or w * d > least * 0.4) and (a.position.y < b.end.y + 0.5 and b.position.y < a.end.y + 0.5):
					out[i] = a.merge(b)
					out.remove_at(j)
					again = true
					break
			if again: break
	return out


## Stage 1.69: textures whose average is kept only here are let go (see ToonMaterials.prune).
static func prune() -> int:
	# (how many references a key that no one else holds has here is measured, not assumed: a probe put in for the
	# purpose, held once more by its own variable)
	var probe := RefCounted.new()
	_tex[probe] = null
	var base := 0
	for k in _tex.keys():
		if is_same(k, probe): base = k.get_reference_count() - 1
	var gone := 0
	for k in _tex.keys():
		if is_same(k, probe) or not (k is RefCounted): continue
		if k.get_reference_count() <= base + 1:      # (+1: the imported scene's own hold, which goes with it)
			_tex.erase(k)
			gone += 1
	_tex.erase(probe)
	return gone


static func _avg(t: Texture2D) -> Color:
	if _tex.has(t):
		return _tex[t]
	var img := t.get_image()
	var c := Color(1, 1, 1)
	if img:
		if img.is_compressed(): img.decompress()
		# (Stage 2.29: of the whole of it; brought down to one pixel at a stroke it had been only the few in the middle, a joint between stones)
		img.convert(Image.FORMAT_RGB8)
		img.resize(256, 256, Image.INTERPOLATE_NEAREST)
		img.generate_mipmaps()
		img.resize(4, 4, Image.INTERPOLATE_TRILINEAR)
		var sum := Vector3.ZERO
		for y in 4:
			for x in 4:
				var q := img.get_pixel(x, y)
				sum += Vector3(q.r, q.g, q.b) / 16.0
		c = Color(sum.x, sum.y, sum.z)
	_tex[t] = c
	return c


static func _tri(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	verts.append_array([a, b, c])
	norms.append_array([n, n, n])
	cols.append_array([col, col, col])


static func _quad(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(verts, norms, cols, a, b, c, col)
	_tri(verts, norms, cols, a, c, d, col)


## The block of an AABB (no floor), placed by xf. Faces wound clockwise seen from outside (Godot's front faces).
static func _box(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, xf: Transform3D, bb: AABB, col: Color) -> void:
	var p := bb.position
	var s := bb.size
	var c := [xf * p, xf * (p + Vector3(s.x, 0, 0)), xf * (p + Vector3(s.x, 0, s.z)), xf * (p + Vector3(0, 0, s.z)),
		xf * (p + Vector3(0, s.y, 0)), xf * (p + Vector3(s.x, s.y, 0)), xf * (p + Vector3(s.x, s.y, s.z)), xf * (p + Vector3(0, s.y, s.z))]
	_quad(verts, norms, cols, c[4], c[5], c[6], c[7], col)        # top
	_quad(verts, norms, cols, c[0], c[1], c[5], c[4], col)        # -z
	_quad(verts, norms, cols, c[1], c[2], c[6], c[5], col)        # +x
	_quad(verts, norms, cols, c[2], c[3], c[7], c[6], col)        # +z
	_quad(verts, norms, cols, c[3], c[0], c[4], c[7], col)        # -x


## A pitched roof filling an AABB: the ridge along its longer side at the top, the eaves along the bottom.
static func _gable(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, xf: Transform3D, bb: AABB, col: Color) -> void:
	var p := bb.position
	var s := bb.size
	var lo := p.y
	var hi := p.y + s.y
	if s.x >= s.z:
		var zm := p.z + s.z * 0.5
		var a := xf * Vector3(p.x, lo, p.z)
		var b := xf * Vector3(p.x + s.x, lo, p.z)
		var c := xf * Vector3(p.x + s.x, lo, p.z + s.z)
		var d := xf * Vector3(p.x, lo, p.z + s.z)
		var r0 := xf * Vector3(p.x, hi, zm)
		var r1 := xf * Vector3(p.x + s.x, hi, zm)
		_quad(verts, norms, cols, a, b, r1, r0, col)
		_quad(verts, norms, cols, c, d, r0, r1, col)
		_tri(verts, norms, cols, d, a, r0, col)
		_tri(verts, norms, cols, b, c, r1, col)
	else:
		var xm := p.x + s.x * 0.5
		var a := xf * Vector3(p.x, lo, p.z)
		var b := xf * Vector3(p.x + s.x, lo, p.z)
		var c := xf * Vector3(p.x + s.x, lo, p.z + s.z)
		var d := xf * Vector3(p.x, lo, p.z + s.z)
		var r0 := xf * Vector3(xm, hi, p.z)
		var r1 := xf * Vector3(xm, hi, p.z + s.z)
		_quad(verts, norms, cols, b, c, r1, r0, col)
		_quad(verts, norms, cols, d, a, r0, r1, col)
		_tri(verts, norms, cols, a, b, r0, col)
		_tri(verts, norms, cols, c, d, r1, col)
