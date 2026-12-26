class_name TownWalls
## Stage 2.34: the wall of a town with a finished plan (data/town_plans: `walls`, [kind, line, closed]; a gate where one stretch ends and the next begins).
## Of the same pieces the open world's walls are made of, so that they look alike from the sea and from the street: stretches of wall stood along the
## line, one a step above the next where the ground climbs, a tower at each end, one either side of a gate and every fifty metres between.

const EACH := 11.0             # metres of wall in one piece
const APART := 50.0            # from tower to tower
const TOWER := 7.0


## What stands there, as the open world lists what it has built: [[model, transforms, tints]] in world coordinates. The gates go into plan.gates: [[where, outward]].
static func items(plan: TownPlan, spec: Dictionary) -> Array:
	var walls: Array = []
	var towers: Array = []
	plan.gates.clear()
	var runs: Array = (spec.get("walls", []) as Array).map(func(w: Array) -> PackedVector2Array: return plan._spec_line(w[1]))
	if runs.is_empty(): return []
	var house := _houses(plan, spec)
	var mid := Vector2.ZERO
	for q in plan._spec_line(spec.outline): mid += q / float((spec.outline as Array).size())
	for i in runs.size():
		var line: PackedVector2Array = runs[i]
		var L := _length(line)
		var stops: Array = []                    # where along it the towers are
		if L > TOWER * 1.5:
			var n := maxi(1, int(round((L - TOWER) / APART)))
			for k in n + 1: stops.append(TOWER * 0.5 + (L - TOWER) * k / n)
		var stood: Array = []
		for s: float in stops:
			for off: float in [0.0, 4.0, -4.0, 8.0, -8.0]:
				if (s == stops[0] and off < 0.0) or (s == stops[-1] and off > 0.0): continue
				var at := _at(line, s + off)
				var t := (_at(line, s + off + 1.5) - _at(line, s + off - 1.5)).normalized()
				var out := t.orthogonal() * (1.0 if t.orthogonal().dot(at - mid) > 0.0 else -1.0)
				if house.any(func(h: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(h, _box(at - out * 0.8, t, 0.5 * TOWER + 1.7)).is_empty()): continue
				towers.append(_stand(plan, at - out * 0.3, atan2(-out.x, -out.y), Vector3.ONE * 0.9, TOWER * 0.45, 0.4))
				stood.append(s + off)
				break
		var n2 := maxi(1, int(round(L / EACH)))
		for k in n2: walls.append(_wall(plan, _at(line, L * k / n2), _at(line, L * (k + 1) / n2)))
		if i > 0:                                # a gate from the last stretch to this
			var a: Vector2 = runs[i - 1][-1]
			if a.distance_to(line[0]) < 14.0:
				walls.append(_wall(plan, a, line[0]))
				var o := (line[0] - a).orthogonal().normalized()
				plan.gates.append([(a + line[0]) * 0.5, o if o.dot(a - mid) > 0.0 else -o])
	return [["Wall", walls, []], ["Tower_Square", towers, []]]


static func _houses(plan: TownPlan, spec: Dictionary) -> Array:
	var o: Array = []
	for b: Array in spec.buildings:
		var m: Dictionary = TownPlan.meta().buildings[b[0]]
		var f := deg_to_rad(float(b[3]))
		var az := plan.out * cos(f) + plan.side * sin(f)
		var ax := az.orthogonal()
		var c := plan._spec_line([[b[1], b[2]]])[0]
		var w := ax * float(m.size[0]) * 0.5
		var d := az * float(m.size[1]) * 0.5
		o.append(PackedVector2Array([c - w - d, c + w - d, c + w + d, c - w + d]))
	return o


static func _box(c: Vector2, t: Vector2, r: float) -> PackedVector2Array:
	var n := t.orthogonal()
	return PackedVector2Array([c - t * r - n * r, c + t * r - n * r, c + t * r + n * r, c - t * r + n * r])


static func _length(l: PackedVector2Array) -> float:
	var s := 0.0
	for i in l.size() - 1: s += l[i].distance_to(l[i + 1])
	return s


static func _at(l: PackedVector2Array, s: float) -> Vector2:
	if s <= 0.0: return l[0] + (l[0] - l[1]).normalized() * -s
	for i in l.size() - 1:
		var d := l[i].distance_to(l[i + 1])
		if s <= d: return l[i].lerp(l[i + 1], s / maxf(d, 0.001))
		s -= d
	return l[-1] + (l[-1] - l[-2]).normalized() * s


static func _wall(plan: TownPlan, a: Vector2, b: Vector2) -> Transform3D:
	var t := (b - a).normalized()
	return _stand(plan, (a + b) * 0.5, atan2(-t.y, t.x), Vector3((a.distance_to(b) + 0.5) / 12.0, 1.0, 1.0), a.distance_to(b) * 0.5, 0.9)


## On the ground as it lies under it, sunk where it is higher; never with its foot in the air. (q in the town's own metres.)
static func _stand(plan: TownPlan, q: Vector2, turn: float, size_: Vector3, reach: float, sunk: float) -> Transform3D:
	var lo := INF
	var hi := -INF
	var along := Vector2(cos(turn), -sin(turn))
	for k: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var w := q + plan.origin + along * reach * k
		var h := maxf(World.height_at(w.x, w.y), 0.6)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return Transform3D(Basis(Vector3.UP, turn).scaled_local(size_), Vector3(q.x + plan.origin.x, minf((lo + hi) * 0.5 - sunk, lo + 2.0), q.y + plan.origin.y))


# ------------------------------------------------------------------ the gates
## The doors of a gate, shut, as one sees them from within: oak, iron-bound, under an arch of dressed stone.
static func door() -> ArrayMesh:
	if _door != null: return _door
	_door = ArrayMesh.new()
	var stone := ToonMaterials.make(Color(0.80, 0.75, 0.64), false, true)
	var oak := ToonMaterials.make(Color(0.40, 0.27, 0.16), false, true)
	var iron := ToonMaterials.make(Color(0.17, 0.15, 0.14), false, true)
	const HW := 1.9
	const UP := 3.1
	var arch := func(r: float) -> PackedVector2Array:                            # half round over straight sides
		var p := PackedVector2Array([Vector2(-r, 0)])
		for i in 13: p.append(Vector2(-cos(PI * i / 12.0) * r, UP + sin(PI * i / 12.0) * r))
		p.append(Vector2(r, 0))
		return p
	var inner: PackedVector2Array = arch.call(HW)
	var outer: PackedVector2Array = arch.call(HW + 0.5)
	var add := func(mat: Material, build: Callable) -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		build.call(st)
		st.generate_normals()
		st.commit(_door)
		_door.surface_set_material(_door.get_surface_count() - 1, mat)
	var quad := func(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void: for v: Vector3 in [a, c, b, a, d, c]: st.add_vertex(v)
	add.call(stone, func(st: SurfaceTool) -> void:
		for i in inner.size() - 1:
			var a := inner[i]; var b := inner[i + 1]; var c := outer[i + 1]; var d := outer[i]
			quad.call(st, Vector3(a.x, a.y, 0.35), Vector3(d.x, d.y, 0.35), Vector3(c.x, c.y, 0.35), Vector3(b.x, b.y, 0.35))
			quad.call(st, Vector3(d.x, d.y, 0.35), Vector3(d.x, d.y, 0), Vector3(c.x, c.y, 0), Vector3(c.x, c.y, 0.35))
			quad.call(st, Vector3(b.x, b.y, 0.35), Vector3(b.x, b.y, 0), Vector3(a.x, a.y, 0), Vector3(a.x, a.y, 0.35)))
	add.call(oak, func(st: SurfaceTool) -> void:
		for i in range(1, inner.size() - 2):
			for v: Vector3 in [Vector3(0, 0, 0.06), Vector3(inner[i + 1].x, inner[i + 1].y, 0.06), Vector3(inner[i].x, inner[i].y, 0.06)]: st.add_vertex(v)
		for v: Vector3 in [Vector3(0, 0, 0.06), Vector3(inner[1].x, inner[1].y, 0.06), Vector3(inner[0].x, 0, 0.06), Vector3(0, 0, 0.06), Vector3(inner[-1].x, 0, 0.06), Vector3(inner[-2].x, inner[-2].y, 0.06)]: st.add_vertex(v))
	add.call(iron, func(st: SurfaceTool) -> void:
		for y: float in [0.55, 1.7, 2.85]:
			for e: float in [-1.0, 1.0]:
				var x0 := minf(e * 0.12, e * (HW - 0.06)); var x1 := maxf(e * 0.12, e * (HW - 0.06))
				quad.call(st, Vector3(x0, y + 0.07, 0.10), Vector3(x0, y - 0.07, 0.10), Vector3(x1, y - 0.07, 0.10), Vector3(x1, y + 0.07, 0.10))
		quad.call(st, Vector3(-0.03, UP + HW - 0.05, 0.09), Vector3(-0.03, 0, 0.09), Vector3(0.03, 0, 0.09), Vector3(0.03, UP + HW - 0.05, 0.09)))
	return _door

static var _door: ArrayMesh
