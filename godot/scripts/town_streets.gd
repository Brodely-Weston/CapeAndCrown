class_name TownStreets
extends RefCounted
## Stage 2.26: the ground of a town laid out by zones (scripts/town_layout.gd), made for walking on and used nowhere else.
##   shape()   streets are graded: level from side to side, rising evenly along their length; squares are planes with hardly a slope; steep
##             lanes go up in steps; every house stands level with the street at its own door, and its yard behind comes to meet it
##   maps()    what is paved with what, as distances from the edge of each paving (shaders/town_street.gdshader), half a metre to the pixel
##   steps()   the treads, as something to see and to walk on

const RISE := 0.16
const PX := 2                              # map pixels to a metre
const FADE := 4.0                          # metres over which a street's level runs out into the ground beside it

var plan: TownPlan
var lay: TownLayout
var treads: Array = []                     # [[from, to, half width, height]]
var tread_h := PackedFloat32Array()        # their height per ground sample (-INF: none)
var map_a: ImageTexture
var map_b: ImageTexture
var a_ := PackedFloat32Array()              # metres
var b_ := PackedByteArray()
var _smooth := PackedFloat32Array()        # the lie of the land without its bumps: every 4 m
var _sx := 0
var _sz := 0


func _init(p: TownPlan) -> void:
	plan = p
	lay = p.layout


# ------------------------------------------------------------------ the lie of the land
func _make_smooth() -> void:
	_sx = plan.nx / 4 + 2
	_sz = plan.nz / 4 + 2
	_smooth.resize(_sx * _sz)
	for j in _sz:
		for i in _sx:
			var s := 0.0
			for d: Vector2i in [Vector2i(0, 0), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				s += maxf(plan.h[clampi(j * 4 + d.y, 0, plan.nz - 1) * plan.nx + clampi(i * 4 + d.x, 0, plan.nx - 1)], 0.8)
			_smooth[j * _sx + i] = s / 5.0
	for pass_ in 2:
		var t := _smooth.duplicate()
		for j in range(1, _sz - 1):
			for i in range(1, _sx - 1):
				var k := j * _sx + i
				_smooth[k] = t[k] * 0.4 + (t[k - 1] + t[k + 1] + t[k - _sx] + t[k + _sx]) * 0.15


func land(q: Vector2) -> float:
	var fx := clampf((q.x - plan.ox) / 4.0, 0.0, _sx - 1.001)
	var fz := clampf((q.y - plan.oz) / 4.0, 0.0, _sz - 1.001)
	var i := int(fx)
	var j := int(fz)
	var a := j * _sx + i
	return lerpf(lerpf(_smooth[a], _smooth[a + 1], fx - i), lerpf(_smooth[a + _sx], _smooth[a + _sx + 1], fx - i), fz - j)


## How high each street runs, along its middle: the lie of the land evened out as pavers would, no steeper anywhere than it has to be, the same
## where two streets meet, and flush with the squares it opens into. Every two metres: s.y, and s.at (metres from the start of each stretch).
func _grade() -> void:
	var pts: Array = []                    # [where, height, land, before, after, fixed]
	for s in lay.streets:
		s["ys"] = []
		for i in s.pts.size() - 1:
			var a: Vector2 = s.pts[i]
			var b: Vector2 = s.pts[i + 1]
			var n := maxi(1, int(a.distance_to(b) / 2.0))
			var ids := PackedInt32Array()
			for e in n + 1:
				if e == 0 and i > 0: ids.append((s.ys[i - 1] as PackedInt32Array)[-1]); continue
				var q := a.lerp(b, float(e) / n)
				var y := land(q)
				var fixed := false
				for sq in lay.squares:
					var v := Vector2((q - sq.c).dot(sq.ax), (q - sq.c).dot(sq.az))
					if absf(v.x) < sq.h.x + 1.0 and absf(v.y) < sq.h.y + 1.0: y = _plane(sq, v); fixed = true
				if not plan.quay.is_empty() and plan.quay_at(q)[0] < plan.quay_w + 3.0: fixed = true
				pts.append([y, y, -1, -1, fixed])
				where.append(q)
				var k := pts.size() - 1
				if ids.size() or i > 0:
					var last: int = ids[-1] if ids.size() else (s.ys[i - 1] as PackedInt32Array)[-1]
					pts[k][2] = last
					pts[last][3] = k
				ids.append(k)
			s.ys.append(ids)
	var pairs := PackedInt32Array()        # where streets meet
	for i in pts.size():
		for j in i:
			if where[i].distance_squared_to(where[j]) < 3.3 and pts[i][2] != j and pts[i][3] != j: pairs.append_array([i, j])
	ys.resize(pts.size())
	for i in pts.size(): ys[i] = pts[i][0]
	for round_ in 90:
		for i in pts.size():
			var p: Array = pts[i]
			if p[4] or p[2] < 0 or p[3] < 0: continue
			ys[i] = ys[i] * 0.4 + (ys[p[2]] + ys[p[3]]) * 0.28 + float(p[1]) * 0.04
		for k in range(0, pairs.size(), 2):
			var a := pairs[k]
			var b := pairs[k + 1]
			var m := (ys[a] + ys[b]) * 0.5
			if pts[a][4]: m = ys[a]
			elif pts[b][4]: m = ys[b]
			ys[a] = m
			ys[b] = m


var where: Array = []
var ys := PackedFloat32Array()


## The height of a square's pavement: a plane, hardly tilted. v: from its middle.
func _plane(sq: Dictionary, v: Vector2) -> float:
	if not sq.has("g"):
		var c: Vector2 = sq.c
		var g := Vector2((land(c + sq.ax * sq.h.x * 0.8) - land(c - sq.ax * sq.h.x * 0.8)) / (1.6 * sq.h.x), (land(c + sq.az * sq.h.y * 0.8) - land(c - sq.az * sq.h.y * 0.8)) / (1.6 * sq.h.y))
		var most: float = sq.opt.get("tilt", 0.13 if sq.opt.get("soft", false) else 0.055)
		sq["g"] = g.clamp(Vector2(-most, -most), Vector2(most, most))
		sq["y"] = land(c)
	return sq.y + clampf(v.x, -sq.h.x, sq.h.x) * sq.g.x + clampf(v.y, -sq.h.y, sq.h.y) * sq.g.y


func shape() -> void:
	_make_smooth()
	_grade()
	var n := plan.nx * plan.nz
	var sum := PackedFloat32Array()
	var sh := PackedFloat32Array()
	var top := PackedFloat32Array()
	for a in [sum, sh, top, tread_h]: a.resize(n)
	tread_h.fill(-INF)
	for s in lay.streets:
		var hw: float = s.w * 0.5
		var heavy := 0.35 if s.kind == "path" else 1.0
		for i in s.pts.size() - 1:
			var a: Vector2 = s.pts[i]
			var ab: Vector2 = s.pts[i + 1] - a
			var l2 := ab.length_squared()
			var ids: PackedInt32Array = s.ys[i]
			plan._brush(Rect2(a, Vector2.ZERO).expand(a + ab).grow(hw + FADE), func(k: int, q: Vector2) -> void:
				var t := (q - a).dot(ab) / l2
				var f := a + ab * clampf(t, 0.0, 1.0)
				var w := (1.0 - smoothstep(0.4, FADE, q.distance_to(f) - hw)) * heavy
				if w <= 0.0: return
				var w5 := w * w * w * w * w            # (a street next to this one has no say in it)
				sum[k] += w5
				var e := clampf(t, 0.0, 1.0) * (ids.size() - 1)
				var e0 := mini(int(e), ids.size() - 2)
				sh[k] += w5 * lerpf(ys[ids[e0]], ys[ids[e0 + 1]], e - e0)
				top[k] = maxf(top[k], w))
	for sq in lay.squares:
		var c: Vector2 = sq.c
		plan._brush(Rect2(c, Vector2.ZERO).grow(sq.h.length() + 7.0), func(k: int, q: Vector2) -> void:
			var v := Vector2((q - c).dot(sq.ax), (q - c).dot(sq.az))
			var d := Vector2(maxf(0.0, absf(v.x) - sq.h.x), maxf(0.0, absf(v.y) - sq.h.y)).length()
			var w := 1.0 - smoothstep(0.0, 7.0, d)
			if w <= 0.0: return
			var y := _plane(sq, v)
			sum[k] += w * w * w * 9.0
			sh[k] += w * w * w * 9.0 * y
			top[k] = maxf(top[k], w))
	var quay := not plan.quay.is_empty()
	for k in n:
		if sum[k] <= 0.0: continue
		var w := top[k] * (smoothstep(plan.quay_w, plan.quay_w + 5.0, plan.qu[k]) if quay and plan.qu[k] < INF else 1.0)            # (never up through the quay)
		plan.h[k] = lerpf(plan.h[k], sh[k] / sum[k], w)
		top[k] = w
	_make_steps()
	# the houses: each level with what is before its door
	for b in plan.buildings:
		var door: Vector2 = b.sill + b.az * 0.7
		b.y = surface(door)
		if b.meta.type == "tower": b.y = clampf(b.y, plan.height(b.c) - 3.2, plan.height(b.c) + 3.2)
		for tries in 6:                                       # (no floor just at a boundary of the navigation mesh's layers: town_plan.gd)
			var near := false
			for lv in b.meta.levels:
				var f: float = (b.y + float(lv) * (b.xf as Transform3D).basis.y.length()) / 0.2
				if absf(f - roundf(f)) < 0.08: near = true
			if not near: break
			b.y -= 0.017
	var w2 := PackedFloat32Array()
	var h2 := PackedFloat32Array()
	var lid := PackedFloat32Array()
	for a in [w2, h2, lid]: a.resize(n)
	lid.fill(INF)
	for b in plan.buildings:
		plan._each_near(b, 3.6, func(k: int, lx: float, lz: float) -> void:
			var d := Vector2(maxf(0.0, absf(lx) - b.he.x), maxf(0.0, absf(lz) - b.he.y)).length()
			if d < 1.25 and lz < b.he.y - 0.2: lid[k] = minf(lid[k], b.y + 0.05)
			elif d < 0.95: lid[k] = minf(lid[k], b.y + 0.10)
			var w := 1.0 - smoothstep(0.3, 3.6, d)
			w2[k] += w * w
			h2[k] += w * w * b.y)
	for k in n:
		if w2[k] > 0.0: plan.h[k] = lerpf(plan.h[k], h2[k] / w2[k], minf(1.0, w2[k]) * (1.0 - top[k]))
		if tread_h[k] == -INF and plan.h[k] > lid[k]: plan.h[k] = lid[k] if top[k] < 0.6 else minf(plan.h[k], lid[k] + 1.2)          # (a street isn't cut for the house at its corner)
	for b in plan.buildings:                                  # (a tower's own bit of level ground before its door)
		if b.meta.type != "tower": continue
		plan._brush(Rect2(b.sill + b.az * 0.7, Vector2.ZERO).grow(2.0), func(k: int, q: Vector2) -> void:
			if plan.inside[k] == 0 and q.distance_to(b.sill + b.az * 0.7) < 1.9: plan.h[k] = b.y; top[k] = 1.0)
	_settle(top, lid)
	for b in plan.buildings:                                  # (Stage 2.35: no house with its foot in the air: its walls go three metres down, so the ground beside it is banked up to them)
		plan._each_near(b, 8.0, func(k: int, lx: float, lz: float) -> void:
			if plan.inside[k] != 0 or tread_h[k] != -INF: return
			var d := Vector2(maxf(0.0, absf(lx) - b.he.x), maxf(0.0, absf(lz) - b.he.y)).length()
			var least: float = minf(b.y - 2.5 - maxf(0.0, d - 1.2) * 1.1, maxf(lid[k], b.y - 2.9 if d < 1.0 else -INF))
			if plan.h[k] < least and not (plan.qu.size() and plan.qu[k] < plan.quay_w + 1.0): plan.h[k] = least)
	for b in plan.buildings:                                  # out of sight under its own floor, and deep where the next house, higher or lower, begins
		var own: int = b.n + 1
		plan._each_near(b, 0.0, func(k: int, lx: float, lz: float) -> void:
			if not TownPlan.stands_on(b, lx, lz): return
			var deep: bool = TownPlan.stands_on(b, lx, lz, 1.3)
			for d: int in [1, -1, plan.nx, -plan.nx]: deep = deep or plan.inside[k + d] != own and plan.inside[k + d] != 0
			var up := 0.03                      # (as far under the floor just inside a wall as the street stands over it outside)
			for d: int in [1, -1, plan.nx, -plan.nx, plan.nx + 1, plan.nx - 1, 1 - plan.nx, -1 - plan.nx]:         # .. and no higher than the yard, where that lies lower
				if plan.inside[k + d] == 0: up = maxf(up, minf(plan.h[k + d] - b.y, 1.5) if plan.h[k + d] > b.y else b.y - plan.h[k + d] + 0.02)
			plan.h[k] = b.y - (maxf(1.3, up) if deep else up))


## The open ground between streets and houses drawn even, like earth that has been dug, trodden and rained on for three hundred years.
func _settle(top: PackedFloat32Array, lid: PackedFloat32Array) -> void:
	var free := PackedInt32Array()
	var nx := plan.nx
	for j in range(2, plan.nz - 2):
		for i in range(2, nx - 2):
			var k := j * nx + i
			if plan.inside[k] != 0 or top[k] > 0.93 or tread_h[k] != -INF: continue
			if plan.qu.size() and plan.qu[k] < plan.quay_w + 1.0: continue
			if plan.within(Vector2(plan.ox + i, plan.oz + j)) > 2.0: free.append(k)
	var h := plan.h
	for round_ in 14:
		for k in free:
			var s := 0.0
			var n := 0
			for e: int in [k - 1, k + 1, k - nx, k + nx]:
				if plan.inside[e] == 0: s += h[e]; n += 1
			if n == 0: continue
			h[k] = minf(h[k] + (s / n - h[k]) * 1.3 * (1.0 - top[k] * 0.8), lid[k])
	plan.h = h


## What one stands on out of doors: the ground, or a step.
func surface(q: Vector2) -> float:
	var i := int(round((q.x - plan.ox) / plan.S))
	var j := int(round((q.y - plan.oz) / plan.S))
	var k := clampi(j, 0, plan.nz - 1) * plan.nx + clampi(i, 0, plan.nx - 1)
	if tread_h[k] != -INF:
		for t: Array in treads:
			var ab: Vector2 = t[1] - t[0]
			var s := (q - (t[0] as Vector2)).dot(ab) / ab.length_squared()
			if s >= 0.0 and s <= 1.0 and absf((q - (t[0] as Vector2)).dot(ab.orthogonal().normalized())) <= float(t[2]) + 0.05: return t[3]
	return plan.height(q)


func _make_steps() -> void:
	for s in lay.streets:
		if not s.steps: continue
		var hw: float = s.w * 0.5
		for i in s.pts.size() - 1:
			var a: Vector2 = s.pts[i]
			var b: Vector2 = s.pts[i + 1]
			var d := (b - a).normalized()
			var L := a.distance_to(b)
			var lv := plan.height(a + d * 1.6)
			var from := 1.6
			var x := 1.6
			while x < L - 1.6:
				var y := plan.height(a + d * x)
				var up := 0
				if y - lv > RISE * 0.92: up = 1
				elif y - lv < -RISE * 0.92: up = -1
				if up != 0 and x - from > 0.34:
					treads.append([a + d * from, a + d * x, hw, lv])
					from = x
					lv += RISE * up
				x += 0.05
			treads.append([a + d * from, a + d * (L - 1.6), hw, lv])
	for t: Array in treads:
		var a: Vector2 = t[0]
		var ab: Vector2 = t[1] - a
		var l := ab.length()
		var d := ab / l
		plan._brush(Rect2(a, Vector2.ZERO).expand(t[1]).grow(t[2] + 0.7), func(k: int, q: Vector2) -> void:
			var s := (q - a).dot(d)
			if s < -0.5 or s > l + 0.5 or absf((q - a).dot(d.orthogonal())) > float(t[2]) + 0.5: return
			tread_h[k] = maxf(tread_h[k], t[3])
			plan.h[k] = minf(plan.h[k], float(t[3]) - 0.14))


## The treads: [mesh, faces to walk on].
func steps() -> Array:
	if treads.is_empty(): return []
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var nth := 0
	for t: Array in treads:
		nth += 1
		var a: Vector2 = t[0]
		var b: Vector2 = t[1]
		var d := (b - a).normalized()
		var s: Vector2 = d.orthogonal() * float(t[2])
		a -= d * 0.03
		b += d * 0.03
		var y: float = t[3]
		var lo := y - 0.55
		var P := [Vector3(a.x - s.x, y, a.y - s.y), Vector3(b.x - s.x, y, b.y - s.y), Vector3(b.x + s.x, y, b.y + s.y), Vector3(a.x + s.x, y, a.y + s.y)]
		var Q := P.map(func(p: Vector3) -> Vector3: return Vector3(p.x, lo, p.z))
		for f: Array in [[P[0], P[1], P[2], P[3]], [Q[0], Q[1], P[1], P[0]], [Q[1], Q[2], P[2], P[1]], [Q[2], Q[3], P[3], P[2]], [Q[3], Q[0], P[0], P[3]]]:
			var m := (f[2] - f[0]).cross(f[1] - f[0]).normalized() as Vector3
			var out_: Vector3 = (f[0] + f[1] + f[2] + f[3]) / 4.0 - Vector3((a.x + b.x) * 0.5, y - 0.3, (a.y + b.y) * 0.5)
			var flip := m.dot(out_) < 0.0
			if flip: m = -m
			v.append_array([f[0], f[2], f[1], f[0], f[3], f[2]] if flip else [f[0], f[1], f[2], f[0], f[2], f[3]])
			for e in 6:
				n.append(m)
				var w: Vector3 = v[v.size() - 6 + e]
				var o := Vector2(w.x, w.z) - (t[0] as Vector2)
				var along := o.dot(d)
				uv.append(Vector2(o.dot(d.orthogonal()) if absf(Vector2(m.x, m.z).dot(d)) > 0.5 or m.y > 0.5 else along, minf(along, (t[1] as Vector2).distance_to(t[0]) - along) + 0.04 if m.y > 0.5 else w.y))
				uv2.append(Vector2(nth, 0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return [mesh, v]


# ------------------------------------------------------------------ what is paved with what
const CHANNEL := {"slab": 0, "cobble": 1, "flag": 2, "earth": 3}
const GREEN := {"residential": 0.60, "commercial": 0.34, "industrial": 0.20, "fishery": 0.36, "civic": 0.50}
const GREENER := {"residential": 1.0, "commercial": 0.86, "industrial": 0.60, "fishery": 0.72, "civic": 1.0}      # (Stage 2.36: where it rains in winter: grass wherever nobody walks)
const RAINED_ON := ["iberia"]

func maps() -> void:
	var nx := plan.nx * PX
	var nz := plan.nz * PX
	a_.resize(nx * nz * 4)
	a_.fill(-4.0)
	b_.resize(nx * nz * 4)
	var green: Dictionary = GREENER if lay.spec.kit in RAINED_ON else GREEN
	# by blocks of two metres: how green, and whether it is town at all
	for j in range(0, nz, 4):
		for i in range(0, nx, 4):
			var q := Vector2(plan.ox + (i + 1.5) / PX, plan.oz + (j + 1.5) / PX)
			var in_ := plan.within(q)
			var al := int(255.0 * smoothstep(-9.0, -1.0, in_))
			var gr := int(255.0 * clampf(float(green[lay.zone_at(q)]) if in_ > -2.0 else (0.9 if green == GREEN else 1.0), 0.0, 1.0))
			for y in mini(4, nz - j):
				for x in mini(4, nx - i):
					var k := ((j + y) * nx + i + x) * 4
					b_[k] = gr
					b_[k + 1] = 255
					b_[k + 3] = al
	for sq in lay.squares:
		var ch: int = CHANNEL.get(sq.paving, -1)
		var border: int = CHANNEL.get(sq.opt.get("border", ""), -1)
		_each(Rect2(sq.c, Vector2.ZERO).grow(sq.h.length() + 1.5), func(k: int, q: Vector2) -> void:
			var v := Vector2((q - sq.c).dot(sq.ax), (q - sq.c).dot(sq.az)).abs() - (sq.h as Vector2)
			var d := -maxf(v.x, v.y) if v.x < 0.0 or v.y < 0.0 else -v.length()
			if d < -1.5: return
			if ch >= 0: _far(k + ch, d)
			elif d > 0.0: b_[k] = 255
			if border >= 0: _far(k + border, minf(d, 2.4 - d)))
	for s in lay.streets:
		var hw: float = s.w * 0.5
		var ch: int = CHANNEL[s.paving]
		for i in s.pts.size() - 1:
			var a: Vector2 = s.pts[i]
			var ab: Vector2 = s.pts[i + 1] - a
			var l2 := ab.length_squared()
			_each(Rect2(a, Vector2.ZERO).expand(a + ab).grow(hw + 1.5), func(k: int, q: Vector2) -> void:
				var t := (q - a).dot(ab) / l2
				var d := q.distance_to(a + ab * clampf(t, 0.0, 1.0))
				if hw - d < -1.5: return
				_far(k + ch, hw - d)
				if s.gutter: b_[k + 1] = mini(b_[k + 1], int(clampf(d / 3.0, 0.0, 1.0) * 255.0)))
	for i in plan.quay.size() - 1:                            # the way along behind the quay
		var n: Vector2 = plan.quay[i][1]
		var a: Vector2 = plan.quay[i][0] - n * (plan.quay_w + 1.7)
		var ab: Vector2 = plan.quay[i + 1][0] - n * (plan.quay_w + 1.7) - a
		_each(Rect2(a, Vector2.ZERO).expand(a + ab).grow(4.5), func(k: int, q: Vector2) -> void:
			var d := 3.0 - q.distance_to(a + ab * clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0))
			if d > -1.5: _far(k + 1, d))
	for b in plan.buildings:
		_each(Rect2(b.c, Vector2.ZERO).grow((b.he as Vector2).length() + 1.5), func(k: int, q: Vector2) -> void:
			var v := Vector2((q - b.c).dot(b.ax), (q - b.c).dot(b.az)).abs() - (b.he as Vector2)
			var d := -maxf(v.x, v.y) if v.x < 0.0 or v.y < 0.0 else -v.length()
			if not b.parts.is_empty():
				d = -INF
				for p: Array in b.parts:
					var u := Vector2((q - b.c).dot(b.ax), (q - b.c).dot(b.az)) - (p[0] as Vector2)
					if p[1] is float: d = maxf(d, float(p[1]) - u.length())
					else:
						u = u.abs() - (p[1] as Vector2)
						d = maxf(d, -maxf(u.x, u.y) if u.x < 0.0 or u.y < 0.0 else -u.length())
			if d > -2.0: _up(b_, k + 2, d))
	var im := Image.create_from_data(nx, nz, false, Image.FORMAT_RGBAF, a_.to_byte_array())
	im.convert(Image.FORMAT_RGBAH)
	map_a = ImageTexture.create_from_image(im)
	map_b = ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_RGBA8, b_))
	# (and for whoever asks the plan what is where: trees, lamp-posts, tests)
	for j in plan.nz:
		for i in plan.nx:
			var k := (j * PX * nx + i * PX) * 4
			var hard := maxf(a_[k], maxf(a_[k + 1], a_[k + 2]))
			plan.cover[j * plan.nx + i] = Color(1.0 if hard > 0.0 else 0.0, 0.8 if maxf(hard, a_[k + 3]) > 0.0 else 0.25, 0.0, 1.0)


func _far(k: int, d: float) -> void:
	if d > a_[k]: a_[k] = minf(d, 4.0)


func _up(into: PackedByteArray, k: int, d: float) -> void:
	var v := int((clampf(d, -4.0, 4.0) + 4.0) / 8.0 * 255.0)
	if v > into[k]: into[k] = v


func _each(r: Rect2, f: Callable) -> void:
	var nx := plan.nx * PX
	var nz := plan.nz * PX
	for j in range(maxi(0, int((r.position.y - plan.oz) * PX)), mini(nz, int((r.end.y - plan.oz) * PX) + 2)):
		for i in range(maxi(0, int((r.position.x - plan.ox) * PX)), mini(nx, int((r.end.x - plan.ox) * PX) + 2)):
			f.call((j * nx + i) * 4, Vector2(plan.ox + float(i) / PX, plan.oz + float(j) / PX))


func rect() -> Vector4:
	# (a pixel's middle is where it was measured)
	return Vector4(plan.ox - 0.5 / PX, plan.oz - 0.5 / PX, plan.nx, plan.nz)


## What the ground of a town was built for (tools/towns/build_streets.py): if the plan is changed after that, it no longer fits.
func sign_() -> int:
	var t := PackedInt32Array([plan.nx, plan.nz, lay.streets.size()])
	for b in plan.buildings: t.append_array([roundi(b.c.x * 20.0), roundi(b.c.y * 20.0), roundi(b.y * 10.0)])
	for q in lay.streets: for e: Vector2 in q.pts: t.append_array([roundi(e.x * 20.0), roundi(e.y * 20.0)])
	return hash(t)


## The street's material; only: one paving and nothing else.
func material(only := -1) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/town_street.gdshader") if only < 0 else preload("res://shaders/town_steps.gdshader")
	m.set_shader_parameter("street_map_a", map_a)
	m.set_shader_parameter("street_map_b", map_b)
	m.set_shader_parameter("streets", load("res://assets/towns/ground/streets.webp"))
	m.set_shader_parameter("streets_n", load("res://assets/towns/ground/streets_n.webp"))
	m.set_shader_parameter("tex_noise", load("res://assets/textures/foam_noise.png"))
	m.set_shader_parameter("map_rect", rect())
	m.set_shader_parameter("turn", atan2(plan.side.y, plan.side.x))
	m.set_shader_parameter("only", only)
	m.set_shader_parameter("shade_softness", 0.35)
	m.set_shader_parameter("wrap", 0.05)
	m.set_shader_parameter("rim_amount", 0.0)
	if only < 0: m.render_priority = -1
	return m
