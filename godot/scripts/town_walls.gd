class_name TownWalls
## Stage 2.34: the wall of a town with a finished plan (data/town_plans: `walls`, [kind, line, closed]; a gate where one stretch ends and the next begins).
## Of the same pieces the open world's walls are made of, so that they look alike from the sea and from the street: stretches of wall stood along the
## line, one a step above the next where the ground climbs, a tower at each end, one either side of a gate and every fifty metres between.

const EACH := 11.0             # metres of wall in one piece
const APART := 50.0            # from tower to tower
const TOWER := 7.0


## What its walls are faced with (Props.FACED).
static func facing(spec: Dictionary) -> String: return "_Brick" if spec.get("brick", false) else "_Pale" if pale(spec) else {"ming": "_Grey", "japan": "_Eaves", "maya": "_Rag"}.get(spec.get("kit", ""), "")
## Stage 2.74: a village within a palisade.
static func pale(spec: Dictionary) -> bool: return not (spec.get("walls", []) as Array).is_empty() and String(spec.walls[0][0]) == "palisade"


## What stands there, as the open world lists what it has built: [[model, transforms, tints]] in world coordinates. The gates go into plan.gates: [[where, outward]].
static func items(plan: TownPlan, spec: Dictionary) -> Array:
	var walls: Array = []
	var towers: Array = []
	plan.gates.clear()
	var runs: Array = (spec.get("walls", []) as Array).map(func(w: Array) -> PackedVector2Array: return plan._spec_line(w[1]))
	_landmarks(plan, spec, walls, towers)
	var of := facing(spec)                          # (Stage 2.58)
	var solid := walls.duplicate()
	walls.clear()
	var great: Array = (spec.get("towers", []) as Array).map(func(t: Array) -> Transform3D: return _stand(plan, plan._spec_line([[t[1], t[2]]])[0], 0.0, Vector3.ONE, 4.0, 0.4))
	var more: Array = ([["Wall" + of, solid, [], "solid"]] if solid.size() else []) + ([["Tower" + of, great, []]] if great.size() else [])
	if runs.is_empty(): return more + ([["Tower_Square" + of, towers, []]] if towers.size() else [])
	var house := _houses(plan, spec)
	var mid := Vector2.ZERO
	for q in plan._spec_line(spec.outline): mid += q / float((spec.outline as Array).size())
	var bare: PackedVector2Array = plan._spec_line(spec.get("towerless", []))         # (Stage 2.58: where a tower's door could not be come to)
	for i in runs.size():
		var line: PackedVector2Array = runs[i]
		var L := _length(line)
		var stops: Array = []                    # where along it the towers are
		if L > TOWER * 1.5 and not of in Props.LOW:
			var n := maxi(1, int(round((L - TOWER) / APART)))
			if L < TOWER * 2.2: stops = [L * 0.5]                                  # (a short piece between a gate and the water has room for one)
			else: for k in n + 1: stops.append(TOWER * 0.5 + (L - TOWER) * k / n)
		var stood: Array = []
		for s: float in stops:
			if Array(bare).any(func(q: Vector2) -> bool: return q.distance_to(_at(line, s)) < 12.0): continue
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
	return [["Wall" + of, walls, []]] + ([["Tower_Square" + of, towers, []]] if not towers.is_empty() else []) + more


## Stage 2.49: a castle (`castle`: [t, u, t, u, which way its gate looks, how great the keep is]): a court, a tower at each corner, a wall between them, an open
## gate under a piece of wall, and the keep at the back.
static func _landmarks(plan: TownPlan, spec: Dictionary, walls: Array, towers: Array) -> void:
	if not spec.has("castle"): return
	var k: Array = spec.castle
	var c: Vector2 = plan._spec_line([[(float(k[0]) + float(k[2])) * 0.5, (float(k[1]) + float(k[3])) * 0.5]])[0]
	var o := plan.side * float(k[4][0]) - plan.out * float(k[4][1])               # out of the gate
	var s := o.orthogonal()
	var h := Vector2(absf(float(k[2]) - float(k[0])), absf(float(k[3]) - float(k[1]))) * 0.5
	if float(k[4][0]) != 0.0: h = Vector2(h.y, h.x)                               # (x along the gate's side, y through it)
	plan.castle = c
	var w := c + plan.origin
	var y := maxf(World.height_at(w.x, w.y), 0.6)
	var put := func(q: Vector2, az: Vector2, size_: Vector3, sunk: float) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, atan2(az.x, az.y)).scaled_local(size_), Vector3(q.x + plan.origin.x, maxf(World.height_at(q.x + plan.origin.x, q.y + plan.origin.y), 0.6) - sunk, q.y + plan.origin.y))
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]: towers.append(put.call(c + s * a * (h.x - 3.2) + o * b * (h.y - 3.2), -o * b, Vector3.ONE * 0.9, 0.4))
	var size_ := float(k[5])
	towers.append(put.call(c - o * (h.y - 1.0 - 3.6 * size_), o, Vector3.ONE * size_, 0.4))
	var wall := func(a: Vector2, b: Vector2, high := 1.0, up := 0.0) -> void:
		var t := (b - a).normalized()
		var m := (a + b) * 0.5
		walls.append(Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)).scaled_local(Vector3((a.distance_to(b) + 0.4) / 12.0, high, 0.8)), Vector3(m.x + plan.origin.x, y - 0.7 + up, m.y + plan.origin.y)))
	var e := h - Vector2(1.3, 1.3)
	for a: float in [-1.0, 1.0]:
		wall.call(c + s * a * e.x - o * (h.y - 5.9), c + s * a * e.x + o * (h.y - 5.9))          # the sides
		wall.call(c + o * e.y + s * a * 2.4, c + o * e.y + s * a * (h.x - 5.9))                   # beside the gate
	wall.call(c - o * e.y - s * (h.x - 5.9), c - o * e.y + s * (h.x - 5.9))                       # the back
	wall.call(c + o * e.y - s * 2.6, c + o * e.y + s * 2.6, 0.40, 5.5)                            # over the gate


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
	for t: Array in spec.get("towers", []): o.append(_box(plan._spec_line([[t[1], t[2]]])[0], Vector2.RIGHT, 5.6))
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


## Stage 2.49: a castle's walls in stone of one measure however long or short a piece of them is (a model drawn out or pressed together has bricks like planks).
static func stone(pieces: Array, name := "Wall") -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := func(x: Transform3D, lo: Vector3, hi: Vector3) -> void:
		for f: Array in [[Vector3.RIGHT, Vector3.BACK], [Vector3.LEFT, Vector3.FORWARD], [Vector3.BACK, Vector3.LEFT], [Vector3.FORWARD, Vector3.RIGHT], [Vector3.UP, Vector3.RIGHT], [Vector3.DOWN, Vector3.RIGHT]]:
			var n: Vector3 = f[0]
			var a: Vector3 = f[1]
			var b := n.cross(a)
			var m := (lo + hi) * 0.5
			var h := (hi - lo) * 0.5
			var q: Array = []
			for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: q.append(m + (n + a * e.x + b * e.y) * h)
			for i: int in [0, 2, 1, 0, 3, 2]:
				var p: Vector3 = q[i]
				st.set_normal((x.basis * n).normalized())
				st.set_uv((Vector2(p.dot(a.abs()), -p.y) if absf(n.y) < 0.5 else Vector2(p.x, p.z)) * (0.3 if name == "Wall" else 0.526))
				st.add_vertex(x * p)
	for x: Transform3D in pieces:
		var s := x.basis.get_scale()
		var t := Transform3D(x.basis.orthonormalized(), x.origin)
		var L := s.x * 6.0
		var top := 8.2 * s.y
		var d := 1.2 * s.z
		box.call(t, Vector3(-L, -3.0 * s.y, -d), Vector3(L, top, d))
		var n := maxi(1, int(L * 2.0 / 1.9))
		for i in n:
			var c := -L + (i + 0.5) * L * 2.0 / n
			for e: float in [-1.0, 1.0]: box.call(t, Vector3(c - 0.5, top, e * (d - 0.2) - 0.2), Vector3(c + 0.5, top + 0.95, e * (d - 0.2) + 0.2))
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = "CastleWalls"
	mi.mesh = st.commit()
	mi.material_override = Props.mesh(name).surface_get_material(0)
	return mi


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

## Stage 2.74: that of a palisade or a low wall: split planks on two battens.
static func low_door() -> ArrayMesh:
	if _low_door != null: return _low_door
	_low_door = ArrayMesh.new()
	for e: Array in [[Color(0.47, 0.34, 0.22), [-1.05, -0.63, -0.21, 0.21, 0.63], 0.39, 0.0, 2.35, 0.05], [Color(0.33, 0.23, 0.15), [], 0.0, 0.0, 0.0, 0.0]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var box := func(lo: Vector3, hi: Vector3) -> void:
			for f: Array in [[Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z)], [Vector3(lo.x, hi.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z)],
					[Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z)], [Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, hi.y, lo.z)]]:
				for i: int in [0, 2, 1, 0, 3, 2]: st.add_vertex(f[i])
		if not (e[1] as Array).is_empty():
			for x: float in e[1]: box.call(Vector3(x, 0.05, 0.0), Vector3(x + 0.40, 2.3 + sin(x * 9.0) * 0.06, 0.06))
		else:
			for y: float in [0.45, 1.75]: box.call(Vector3(-1.05, y, 0.06), Vector3(1.05, y + 0.14, 0.12))
			for x: float in [-1.28, 1.10]: box.call(Vector3(x, 0.0, -0.05), Vector3(x + 0.18, 2.75, 0.16))
			box.call(Vector3(-1.4, 2.6, -0.04), Vector3(1.4, 2.78, 0.15))
		st.generate_normals()
		st.commit(_low_door)
		_low_door.surface_set_material(_low_door.get_surface_count() - 1, ToonMaterials.make(e[0], false, true))
	return _low_door

static var _low_door: ArrayMesh
static var _door: ArrayMesh
