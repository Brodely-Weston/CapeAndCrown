class_name TownWindows
## Stage 2.76: the windows in the sides and the back of a house that has no neighbour there. They had been laid on the bare wall, their glass in the very plane of the plaster (so that the two
## fought for every pixel) or a finger's breadth behind it (so that there was a frame and no window in it). Here the wall is cut open behind each of them, both faces of it, the hole lined with what
## the wall is made of, and the glass set back in it, to be seen through from both sides. Worked out once for each kind of house and each choice of open sides (TownWalk._parts[..].opened).

const IN := 0.09                       # how far the glass stands in the wall
const PROUD := 0.24                    # what stands before the wall by no more than this is cut as well (a timber frame)


## p: TownWalk's parts of a house; m: its measures; which: the sides that are open, of p.sides. -> {levels, sides, whole, wins: [[wall, along] ... for each storey]}
static func opened(p: Dictionary, m: Dictionary, which: Array) -> Dictionary:
	var key := ",".join(which.map(func(i: int) -> String: return str(i)))
	var kept: Dictionary = p.get_or_add("opened", {})
	if kept.has(key): return kept[key]
	var levels: Array = (p.levels as Array).duplicate()
	var sides: Array = []
	var wins: Array = []
	for k in levels.size(): wins.append([])
	for i: int in which:
		var dir: Vector2 = p.sides[i][1]
		var ax := 0 if dir.x != 0.0 else 2
		var sg := dir.x if ax == 0 else -1.0
		var u := 2 - ax
		var wall := float(m.size[0 if ax == 0 else 1]) * 0.5                    # (as the kit has it; where the plaster truly is, is felt for below)
		var room: float = (float(m.inner[2]) if sg > 0 else -float(m.inner[0])) if ax == 0 else float(m.inner[3])
		var panes := _panes(p.sides[i][0], ax)
		var glass: Material = null
		for l: Mesh in levels:
			for s in l.get_surface_count():
				var gm := l.surface_get_material(s) as ShaderMaterial
				if gm and gm.shader == ToonMaterials.GLASS: glass = gm
		var plane := {}
		var done: Array = []
		for k in levels.size():
			var y0: float = float(m.levels[k]) - 0.05
			var y1: float = float(m.levels[k + 1]) - 0.05 if k + 1 < (m.levels as Array).size() else INF
			var here: Array = panes.filter(func(b: AABB) -> bool: return b.get_center().y > y0 and b.get_center().y < y1)
			if here.is_empty(): continue
			var r := _cut(levels[k], ax, sg, u, wall, room, here)
			if r.is_empty(): continue
			levels[k] = r.mesh
			for j in here.size():
				if is_nan(r.at[j]): continue
				done.append(here[j])
				plane[done.size() - 1] = r.at[j]
				wins[k].append([1 if ax == 0 and sg > 0 else (3 if ax == 0 else 2), snappedf(here[j].get_center()[u], 0.01)])
		sides.append(_set_back(p.sides[i][0], ax, sg, done, plane, glass))
	var out := {"levels": levels, "sides": sides, "wins": wins}
	out.whole = TownWalk._whole({"levels": levels, "roof": p.roof, "door": p.door}, m)
	kept[key] = out
	return out


static func _is_pane(mat: Material) -> bool:
	return mat is ShaderMaterial and (mat as ShaderMaterial).shader == ToonMaterials.GLASS or mat != null and mat.resource_name.begins_with("Dark")


## The panes of glass in the windows of a side: a box round each.
static func _panes(mesh: Mesh, ax: int) -> Array:
	var out: Array = []
	for s in mesh.get_surface_count():
		if not _is_pane(mesh.surface_get_material(s)): continue
		var f := _corners(mesh.surface_get_arrays(s))
		for i in range(0, f.size(), 3):
			var n := (f[i + 1] - f[i]).cross(f[i + 2] - f[i])
			if n.length() < 0.05 or absf(n.normalized()[ax]) < 0.9: continue
			var b := AABB(f[i], Vector3.ZERO).expand(f[i + 1]).expand(f[i + 2])
			var g := b.grow(0.005)
			for j in range(out.size() - 1, -1, -1):
				if g.intersects(out[j]):
					b = b.merge(out[j])
					g = b.grow(0.005)
					out.remove_at(j)
			out.append(b)
	return out.filter(func(b: AABB) -> bool: return b.size[2 - ax] > 0.2 and b.size.y > 0.2)


static func _corners(a: Array) -> PackedVector3Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	if a[Mesh.ARRAY_INDEX] == null or (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty(): return v
	var out := PackedVector3Array()
	for i: int in a[Mesh.ARRAY_INDEX]: out.append(v[i])
	return out


## A storey with holes behind these panes. at: how far out from the middle of the house its wall is behind each (NAN: there is none to cut).
static func _cut(mesh: Mesh, ax: int, sg: float, u: int, wall: float, room: float, panes: Array) -> Dictionary:
	var at: Array = []
	var lining: Array = []                                               # the surface the wall's outer face is of
	for b: AABB in panes:                                                # where the plaster is: the outermost face behind the middle of the pane
		at.append(NAN)
		lining.append(-1)
	var arrays: Array = []
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		arrays.append(a)
		if _is_pane(mesh.surface_get_material(s)): continue
		var f := _corners(a)
		for i in range(0, f.size(), 3):
			var x := (f[i][ax] + f[i + 1][ax] + f[i + 2][ax]) / 3.0 * sg
			if x < room - 0.05 or x > wall + PROUD: continue
			if absf(f[i][ax] - f[i + 1][ax]) + absf(f[i][ax] - f[i + 2][ax]) > 0.01: continue
			for j in panes.size():
				var c: Vector3 = (panes[j] as AABB).get_center()
				if (is_nan(at[j]) or x > at[j]) and Geometry2D.point_is_inside_triangle(Vector2(c[u], c.y), Vector2(f[i][u], f[i].y), Vector2(f[i + 1][u], f[i + 1].y), Vector2(f[i + 2][u], f[i + 2].y)):
					at[j] = x
					lining[j] = s
	if at.all(func(x: float) -> bool: return is_nan(x)): return {}
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a: Array = arrays[s]
		if not _is_pane(mesh.surface_get_material(s)):
			var got := _less(a, ax, sg, u, room - 0.03, panes, at)
			for j in panes.size(): if lining[j] == s: _line(got, ax, sg, u, float(at[j]), minf(room, float(at[j]) - IN - 0.03), panes[j])
			if (got[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty(): continue
			a = got
		if a[Mesh.ARRAY_INDEX] == null: a[Mesh.ARRAY_INDEX] = PackedInt32Array(range((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))          # (TownWalk._whole lays it together with others that have one: without, its faces were lost there)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	return {"mesh": out, "at": at}


## A corner of a triangle: [place, facing, uv, colour].
static func _mix(a: Array, b: Array, t: float) -> Array:
	return [(a[0] as Vector3).lerp(b[0], t), (a[1] as Vector3).lerp(b[1], t), (a[2] as Vector2).lerp(b[2], t), (a[3] as Color).lerp(b[3], t)]


## Of a polygon, what is on one side of a plane across `ax`.
static func _part(poly: Array, ax: int, at: float, below: bool) -> Array:
	var out: Array = []
	for i in poly.size():
		var p: Array = poly[i]
		var q: Array = poly[(i + 1) % poly.size()]
		var a: float = p[0][ax] - at
		var b: float = q[0][ax] - at
		if below:
			a = -a
			b = -b
		if a >= -1e-5: out.append(p)          # (a corner that lies in the plane but for a rounding belongs to both)
		if a > 1e-5 and b < -1e-5 or a < -1e-5 and b > 1e-5: out.append(_mix(p, q, a / (a - b)))
	return out


## The surface without what lies behind the panes, from `from` (the inside of the wall) outward.
static func _less(a: Array, ax: int, sg: float, u: int, from: float, panes: Array, at: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var t: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var T := PackedVector2Array()
	var C := PackedColorArray()
	for i in range(0, ix.size(), 3):
		var polys: Array = []
		var x0 := minf(v[ix[i]][ax] * sg, minf(v[ix[i + 1]][ax] * sg, v[ix[i + 2]][ax] * sg))
		if x0 > from:
			for j in panes.size():
				if is_nan(at[j]): continue
				var b: AABB = panes[j]
				var lo := v[ix[i]].min(v[ix[i + 1]]).min(v[ix[i + 2]])
				var hi := v[ix[i]].max(v[ix[i + 1]]).max(v[ix[i + 2]])
				if maxf(lo[ax] * sg, hi[ax] * sg) > float(at[j]) + PROUD or hi[u] <= b.position[u] + 0.001 or lo[u] >= b.end[u] - 0.001 or hi.y <= b.position.y + 0.001 or lo.y >= b.end.y - 0.001: continue
				if polys.is_empty():
					var p: Array = []
					for k in 3:
						var w := ix[i + k]
						p.append([v[w], n[w], t[w] if not t.is_empty() else Vector2.ZERO, c[w] if not c.is_empty() else Color.WHITE])
					polys = [p]
				var left: Array = []
				for p: Array in polys:
					var rest := p
					for e: Array in [[u, b.position[u], true], [u, b.end[u], false], [1, b.position.y, true], [1, b.end.y, false]]:
						var off := _part(rest, e[0], e[1], e[2])
						if off.size() >= 3: left.append(off)
						rest = _part(rest, e[0], e[1], not e[2])
						if rest.size() < 3: break
				polys = left
				if polys.is_empty():
					polys = [[]]
					break
		if polys.is_empty():
			for k in 3:
				var w := ix[i + k]
				V.append(v[w])
				N.append(n[w])
				if not t.is_empty(): T.append(t[w])
				if not c.is_empty(): C.append(c[w])
			continue
		for p: Array in polys:
			for k in range(1, p.size() - 1):
				for q: Array in [p[0], p[k], p[k + 1]]:
					V.append(q[0])
					N.append(q[1])
					if not t.is_empty(): T.append(q[2])
					if not c.is_empty(): C.append(q[3])
	return _arrays(V, N, T, C)


static func _arrays(V: PackedVector3Array, N: PackedVector3Array, T: PackedVector2Array, C: PackedColorArray) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = V
	out[Mesh.ARRAY_NORMAL] = N
	if not T.is_empty(): out[Mesh.ARRAY_TEX_UV] = T
	if not C.is_empty(): out[Mesh.ARRAY_COLOR] = C
	return out


## The four sides of a hole.
static func _line(a: Array, ax: int, sg: float, u: int, outer: float, inner: float, b: AABB) -> void:
	var at := func(x: float, along: float, y: float) -> Vector3:
		var p := Vector3(0, y, 0)
		p[ax] = x * sg
		p[u] = along
		return p
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var has_t: bool = a[Mesh.ARRAY_TEX_UV] != null
	var has_c: bool = a[Mesh.ARRAY_COLOR] != null
	var T: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if has_t else PackedVector2Array()
	var C: PackedColorArray = a[Mesh.ARRAY_COLOR] if has_c else PackedColorArray()
	var mid := b.get_center()
	for e: Array in [[b.position[u], b.position.y, b.position[u], b.end.y], [b.end[u], b.position.y, b.end[u], b.end.y], [b.position[u], b.position.y, b.end[u], b.position.y], [b.position[u], b.end.y, b.end[u], b.end.y]]:
		var q: Array = [at.call(outer, e[0], e[1]), at.call(inner, e[0], e[1]), at.call(inner, e[2], e[3]), at.call(outer, e[2], e[3])]
		var n := Vector3.ZERO
		if e[0] == e[2]: n[u] = signf(mid[u] - float(e[0]))
		else: n.y = signf(mid.y - float(e[1]))
		if ((q[1] - q[0]) as Vector3).cross(q[2] - q[0]).dot(n) > 0.0: q.reverse()                    # (Godot winds its faces clockwise)
		var l := Vector2(float(e[2]) - float(e[0]), float(e[3]) - float(e[1])).length()
		for k: int in [0, 1, 2, 0, 2, 3]:
			V.append(q[k])
			N.append(n)
			if has_t: T.append(Vector2(absf((q[k] as Vector3)[ax] - (q[0] as Vector3)[ax]), 0.0 if k < 2 else l) * 0.5)
			if has_c: C.append(C[0] if not C.is_empty() else Color.WHITE)
	a[Mesh.ARRAY_VERTEX] = V
	a[Mesh.ARRAY_NORMAL] = N
	if has_t: a[Mesh.ARRAY_TEX_UV] = T
	if has_c: a[Mesh.ARRAY_COLOR] = C


## The frames as they are; the glass of the windows that are open now set back, and to be seen from within as well.
static func _set_back(mesh: Mesh, ax: int, sg: float, panes: Array, plane: Dictionary, glass: Material) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var mat := mesh.surface_get_material(s)
		if _is_pane(mat):
			var u := 2 - ax
			var V := PackedVector3Array()
			var N := PackedVector3Array()
			var T := PackedVector2Array()
			for j in panes.size():
				var b: AABB = panes[j]
				for face: float in [1.0, -1.0]:
					var x := (float(plane[j]) - IN) * sg + face * sg * 0.003
					var n := Vector3.ZERO
					n[ax] = sg * face
					var q: Array = []
					for e: Array in [[b.position[u], b.position.y, 0, 1], [b.end[u], b.position.y, 1, 1], [b.end[u], b.end.y, 1, 0], [b.position[u], b.end.y, 0, 0]]:
						var c := Vector3(0, e[1], 0)
						c[ax] = x
						c[u] = e[0]
						q.append([c, Vector2(e[2], e[3])])
					if ((q[1][0] - q[0][0]) as Vector3).cross(q[2][0] - q[0][0]).dot(n) > 0.0: q.reverse()
					for k: int in [0, 1, 2, 0, 2, 3]:
						V.append(q[k][0])
						N.append(n)
						T.append(q[k][1])
			if V.is_empty(): continue
			a = _arrays(V, N, T, PackedColorArray())
			if glass != null and not (mat is ShaderMaterial and (mat as ShaderMaterial).shader == ToonMaterials.GLASS): mat = glass
		else: a = _brought_out(_trimmed(a, 2 - ax, panes), ax, sg, panes, plane)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


## Where an upper storey stands out over the street its side walls lie a little farther out than the one below: the frames that would be buried in them come out as well.
static func _brought_out(a: Array, ax: int, sg: float, panes: Array, plane: Dictionary) -> Array:
	var by: Array = []
	for j in panes.size(): by.append(float(plane[j]) - (panes[j] as AABB).get_center()[ax] * sg)
	if by.is_empty() or (by.max() as float) < 0.005: return a
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var best := INF
		var d := 0.0
		for j in panes.size():
			var c := (panes[j] as AABB).get_center()
			var far := Vector2(v[i][2 - ax] - c[2 - ax], v[i].y - c.y).length_squared()
			if far < best:
				best = far
				d = by[j]
		if d > 0.005 and d < 0.6: v[i][ax] += (d + 0.004) * sg
	a[Mesh.ARRAY_VERTEX] = v
	return a


## Without the edges of the next window's shutters, that had come along with it: nothing farther from a window than its own shutters are.
static func _trimmed(a: Array, u: int, panes: Array) -> Array:
	if panes.is_empty() or a[Mesh.ARRAY_INDEX] == null: return a
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var out := PackedInt32Array()
	for i in range(0, ix.size(), 3):
		var c := (v[ix[i]] + v[ix[i + 1]] + v[ix[i + 2]]) / 3.0
		if panes.any(func(b: AABB) -> bool: return absf(c[u] - b.get_center()[u]) < b.size[u] * 0.5 + 0.60 and absf(c.y - b.get_center().y) < b.size.y * 0.5 + 0.9): out.append_array([ix[i], ix[i + 1], ix[i + 2]])
	if out.is_empty(): return a
	a[Mesh.ARRAY_INDEX] = out
	return a
