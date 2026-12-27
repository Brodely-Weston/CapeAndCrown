class_name TownSolids
## Stage 2.36: what of the things about a town is really in one's way: their outlines (data/town_solids.json, tools/towns/build_solids.py), stood up as walls as
## high as they are. There used to be a box round each, half as large again as the thing itself: an invisible wall round a heap of barrels.

static var _data := {}
static var _made := {}                 # name -> [[height, outline, [convex parts]]...]


static func has(name: String) -> bool:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_solids.json"))
	return _data.has(name)


static func of(name: String) -> Array:
	if not _made.has(name):
		var out: Array = []
		for e: Array in (_data[name] if has(name) else []):
			var p := PackedVector2Array()
			for i in range(0, (e[1] as Array).size(), 2): p.append(Vector2(e[1][i], e[1][i + 1]))
			var parts := Geometry2D.decompose_polygon_in_convex(p)
			if parts.is_empty(): parts = [Geometry2D.convex_hull(p)]
			out.append([float(e[0]), p, parts])
		_made[name] = out
	return _made[name]


## Its walls and top as faces, for the ways that are laid round it. (least: tall enough that nobody plans a way over it.)
static func faces(name: String, least := 1.0) -> PackedVector3Array:
	var f := PackedVector3Array()
	for e: Array in of(name):
		var y := maxf(e[0], least)
		for q: PackedVector2Array in e[2]:
			var c := q if Geometry2D.is_polygon_clockwise(q) else _back(q)
			for i in range(1, c.size() - 1): f.append_array([_v(c[0], y), _v(c[i + 1], y), _v(c[i], y)])
		var o: PackedVector2Array = e[1]
		for i in o.size():
			var a := o[i]
			var b := o[(i + 1) % o.size()]
			f.append_array([_v(a, -0.25), _v(b, -0.25), _v(b, y), _v(a, -0.25), _v(b, y), _v(a, y)])
	return f


## Put its shapes on a body. x: where it stands (with its size).
static func stand(body: CollisionObject3D, name: String, x: Transform3D) -> void:
	var s := x.basis.get_scale()
	var at := Transform3D(x.basis.orthonormalized(), x.origin)
	for e: Array in of(name):
		for k in (e[2] as Array).size():
			var key := "%s/%s/%d %.2v" % [name, e[0], k, s]
			if not _shapes.has(key):
				var pts := PackedVector3Array()
				for q: Vector2 in e[2][k]: pts.append_array([Vector3(q.x, -0.25, q.y) * s, Vector3(q.x, e[0], q.y) * s])
				var sh := ConvexPolygonShape3D.new()
				sh.points = pts
				_shapes[key] = sh
			var cs := CollisionShape3D.new()
			cs.shape = _shapes[key]
			cs.transform = at
			body.add_child(cs)
static var _shapes := {}


## How far a place is from it (0: in it), on the ground; x: as above.
static func away(name: String, x: Transform3D, q: Vector2) -> float:
	var l := x.affine_inverse() * Vector3(q.x, x.origin.y, q.y)
	var p := Vector2(l.x, l.z)
	var d := INF
	for e: Array in of(name):
		var o: PackedVector2Array = e[1]
		if Geometry2D.is_point_in_polygon(p, o): return 0.0
		for i in o.size(): d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, o[i], o[(i + 1) % o.size()])))
	return d * x.basis.get_scale().x


static func _v(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)
static func _back(q: PackedVector2Array) -> PackedVector2Array:
	var r := q.duplicate()
	r.reverse()
	return r
