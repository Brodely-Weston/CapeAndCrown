class_name TownGround
## The ground of a town (Stage 1.30): one mesh draped over the terrain with the ground_overlay shader —
##   worn    a patch of trodden, half-bare ground under the built-up area, fading out into the fields
##   lanes   beaten-earth lanes and streets (or cobbled ones), soft-edged, following the town's own lanes
##   squares a market square by the harbour, a church square, a plaza: earth or cobbles
## What is paved follows the place and period: by 1500 the main streets and squares of the big trading towns
## (Lisbon, Seville, Barcelona, Valencia, Antwerp, Hamburg, London) had some cobbling; smaller towns, villages and
## the Barbary towns kept beaten earth.

const LIFT := 0.22          # above the terrain, against the gap between the drawn mesh and the height samples

static var _mats := {}


static func material(north: bool) -> ShaderMaterial:
	if _mats.has(north):
		return _mats[north]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ground_overlay.gdshader")
	m.set_shader_parameter("tex_dirt", load("res://assets/textures/terrain_dirt.png"))
	m.set_shader_parameter("tex_rock", load("res://assets/textures/terrain_rock.png"))
	m.set_shader_parameter("tex_noise", load("res://assets/textures/foam_noise.png"))
	m.set_shader_parameter("earth_tint", Vector3(0.82, 0.74, 0.62) if north else Vector3(1.04, 0.95, 0.80))
	m.set_shader_parameter("stone_tint", Vector3(0.78, 0.76, 0.74) if north else Vector3(0.92, 0.87, 0.78))
	m.set_shader_parameter("shade_softness", 0.35)
	m.set_shader_parameter("wrap", 0.05)
	m.set_shader_parameter("rim_amount", 0.0)
	m.render_priority = -1
	_mats[north] = m
	return m


## lanes: [[points, width, paving 0..1], ...];  squares: [[centre, radius, paving], ...];  worn: [centre, radius]
## The mesh being built (packed arrays live in an object so appends land in place).
class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()
	var o := Vector2.ZERO

	var land := DrawnGround.new()              # (Stage 2.29: laid on the ground as it is drawn, or a hillside showed through it in patches)

	func add(p: Vector2, col: Color, h: float) -> int:
		var e := 2.5
		n.append(Vector3(land.at(Vector2(p.x - e, p.y)) - land.at(Vector2(p.x + e, p.y)), 2.0 * e, land.at(Vector2(p.x, p.y - e)) - land.at(Vector2(p.x, p.y + e))).normalized())
		v.append(Vector3(p.x - o.x, h + LIFT, p.y - o.y))
		c.append(col)
		return v.size() - 1

	func quad(a: int, b: int, cc: int, d: int) -> void:
		i.append_array([a, cc, b, a, d, cc])


static func build(lanes: Array, squares: Array, worn: Array, north: bool) -> MeshInstance3D:
	var g := Buf.new()
	g.o = worn[0]
	if float(worn[1]) > 0.0:
		_patch(g, worn[0], float(worn[1]))
	for sq in squares:
		_disc(g, sq[0], float(sq[1]), float(sq[2]))
	for ln in lanes:
		_strip(g, ln[0], float(ln[1]), float(ln[2]))
	var mi := MeshInstance3D.new()
	if g.i.is_empty():
		return mi
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = g.v
	arr[Mesh.ARRAY_NORMAL] = g.n
	arr[Mesh.ARRAY_COLOR] = g.c
	arr[Mesh.ARRAY_INDEX] = g.i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = m
	mi.material_override = material(north)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(g.o.x, 0.0, g.o.y)
	return mi


## Two rows of vertex indices joined into quads.
static func _join(g: Buf, a: Array, b: Array) -> void:
	for k in a.size() - 1:
		g.quad(a[k], a[k + 1], b[k + 1], b[k])


## A soft-edged strip along a polyline, re-sampled every ~3 m so it hugs the ground.
static func _strip(g: Buf, pts: Array, width: float, paving: float) -> void:
	var dense: Array = []
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := maxi(1, int(ceil(a.distance_to(b) / 3.0)))
		for k in n:
			dense.append(a.lerp(b, float(k) / n))
	dense.append(pts[-1])
	if dense.size() < 2: return
	var hw := width * 0.5
	var offs := [-hw - 1.4, -hw * 0.55, hw * 0.55, hw + 1.4]     # soft verge | worn core | soft verge
	var alph := [0.0, 0.95, 0.95, 0.0]
	var prev: Array = []
	for i in dense.size():
		var p: Vector2 = dense[i]
		var d: Vector2 = ((dense[mini(i + 1, dense.size() - 1)] as Vector2) - (dense[maxi(i - 1, 0)] as Vector2)).normalized()
		var nrm := Vector2(-d.y, d.x)
		var end_fade := minf(1.0, minf(float(i), float(dense.size() - 1 - i)) / 2.0 + 0.35)
		var row: Array = []
		for k in 4:
			var q := p + nrm * float(offs[k])
			var h := g.land.at(q)
			row.append(g.add(q, Color(paving * (1.0 if k in [1, 2] else 0.6), 0.8, 0.0, float(alph[k]) * end_fade * (1.0 if h > 0.9 else 0.0)), h))
		if not prev.is_empty():
			_join(g, prev, row)
		prev = row


## A square: rings round a centre, solid inside and fading at the rim.
static func _disc(g: Buf, c: Vector2, r: float, paving: float) -> void:
	var rings := [0.0, r * 0.5, r, r + 2.5]
	var alph := [1.0, 1.0, 0.95, 0.0]
	var seg := maxi(16, int(TAU * r / 4.0))
	var prev: Array = []
	for ri in rings.size():
		var row: Array = []
		for k in seg + 1:
			var ang := TAU * k / seg
			var q := c + Vector2(cos(ang), sin(ang)) * float(rings[ri])
			var h := g.land.at(q)
			row.append(g.add(q, Color(paving * (1.0 if ri < 3 else 0.5), 0.9, 0.0, float(alph[ri]) * (1.0 if h > 0.9 else 0.0)), h))
		if not prev.is_empty():
			_join(g, prev, row)
		prev = row


## The worn ground under the built-up area, its cover fading out toward the edge: on the drawn ground's own vertices and triangles
## (Stage 2.29), so that it lies on it everywhere.
static func _patch(g: Buf, c: Vector2, r: float) -> void:
	var step: float = World.cell * 0.5
	var i0 := floori((c.x - r - World.x0) / step)
	var j0 := floori((c.y - r - World.z0) / step)
	var n := int(ceil(r * 2.0 / step)) + 1
	var prev: Array = []
	for j in n + 1:
		var row: Array = []
		for i in n + 1:
			var q := Vector2(World.x0 + (i0 + i) * step, World.z0 + (j0 + j) * step)
			if q.distance_to(c) >= r + step * 1.5:
				row.append(-1)
				continue
			var h := g.land.vertex(i0 + i, j0 + j)
			var a := clampf((1.0 - q.distance_to(c) / r) * 1.6, 0.0, 1.0) * 0.5
			g.n.append(g.land.normal(i0 + i, j0 + j))
			g.v.append(Vector3(q.x - g.o.x, h + LIFT * 0.6, q.y - g.o.y))
			g.c.append(Color(0.0, 0.25, 0.0, a if h > 0.9 else 0.0))
			row.append(g.v.size() - 1)
		if not prev.is_empty():
			for k in n:
				if prev[k] < 0 or prev[k + 1] < 0 or row[k] < 0 or row[k + 1] < 0: continue
				g.i.append_array([prev[k], prev[k + 1], row[k], prev[k + 1], row[k + 1], row[k]])
		prev = row
