class_name TownCanals
## Stage 2.52: a town's canals (Venice): `canals` [name, width, line], `banks` [line] and the streets of kind "bridge" of its finished plan. The ground is dug out along them,
## with the sea in it; their banks are walls of cut stone, as the quay's are (QuayBrush), with a kerb of long flags along the top; and the bridges are of stone too, one arch each, with
## low broad steps and a parapet. (In a town without canals there is none of this.)

const BANK := QuayBrush.TOP            # how high the banks stand: as high as the quay
const KERB := 1.5                      # how wide the flags along them are
const BED := -2.2
const STONE := Color(0.66, 0.63, 0.57)
const BRICK := Color(0.60, 0.40, 0.31)

var plan: TownPlan
var lines: Array = []                  # [points (town's own metres), half its width, name]
var banks: Array = []                  # [points, sgn: which side of it the water is]
var bridges: Array = []                # {a, b, dir, n, L, hw, rise, name, clear}
var near := PackedFloat32Array()       # metres from each sample to the nearest water's edge (below nought: in it)


var logs := false          # Stage 2.79: banks of basalt, and trunks laid across (Nan Madol, Leluh)
const BASALT := Color(0.30, 0.31, 0.34)


static func of(plan_: TownPlan, spec: Dictionary) -> TownCanals:
	if (spec.get("canals", []) as Array).is_empty() or not spec.has("banks"): return null
	var c := TownCanals.new()
	c.plan = plan_
	c.logs = String(spec.get("culture", "")) == "micronesia"
	for l: Array in spec.canals: c.lines.append([plan_._spec_line(l[2]), float(l[1]) * 0.5, l[0]])
	for l: Array in spec.banks:
		var p := Array(plan_._spec_line(l))
		var i := p.size() / 2
		var t: Vector2 = ((p[i] as Vector2) - p[i - 1]).normalized()
		var m: Vector2 = ((p[i] as Vector2) + p[i - 1]) * 0.5
		c.banks.append([p, 1.0 if c.edge(m + t.orthogonal() * 0.7) < c.edge(m - t.orthogonal() * 0.7) else -1.0])
	for s: Array in spec.streets:
		if s[1] != "bridge": continue
		var e := plan_._spec_line(s[3])
		var L := e[0].distance_to(e[1])
		var dir := (e[1] - e[0]) / L
		var wet := 0.0
		for k in int(L * 4.0): if c.edge(e[0] + dir * k * 0.25) < 0.0: wet += 0.25
		c.bridges.append({"a": e[0], "b": e[1], "dir": dir, "n": dir.orthogonal(), "L": L, "hw": float(s[2]) * 0.5, "rise": 0.45 if c.logs else clampf(L * 0.088, 0.9, 2.2), "name": s[0], "clear": wet})
	return c


## How far q is from the nearest water's edge (below nought: over the water).
func edge(q: Vector2) -> float:
	var best := 1e6
	for l: Array in lines:
		var p: PackedVector2Array = l[0]
		for i in p.size() - 1: best = minf(best, q.distance_to(Geometry2D.get_closest_point_to_segment(q, p[i], p[i + 1])) - float(l[1]))
	return best


## Before anything is laid out on it: the land either side comes down to its banks.
func prepare() -> void:
	near.resize(plan.nx * plan.nz)
	near.fill(1e6)
	for l: Array in lines:
		var p: PackedVector2Array = l[0]
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			plan._brush(Rect2(a, Vector2.ZERO).expand(b).grow(float(l[1]) + 42.0), func(k: int, q: Vector2) -> void: near[k] = minf(near[k], q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) - float(l[1])))
	for k in near.size():
		var d := near[k]
		if d > 40.0 or plan.h[k] < 0.7: continue
		plan.h[k] = lerpf(minf(maxf(plan.h[k], BANK) if d < 4.0 else plan.h[k], BANK + maxf(0.0, d - 5.0) * 0.10), plan.h[k], smoothstep(14.0, 40.0, d))
		plan.h0[k] = plan.h[k]


## And after everything: the water's bed, and the ground flat beside it.
func dig() -> void:
	for k in near.size():
		var d := near[k]
		if d > KERB + 1.5: continue
		if d < 0.25: plan.h[k] = minf(plan.h[k], BED)
		elif plan.inside[k] == 0 and plan.h[k] > 0.7: plan.h[k] = lerpf(BANK, plan.h[k], smoothstep(KERB, KERB + 1.5, d))
	for b: Dictionary in bridges:                                             # (level at their feet)
		for e: Array in [[b.a, -1.0], [b.b, 1.0]]:
			var c: Vector2 = (e[0] as Vector2) + (b.dir as Vector2) * float(e[1]) * 1.0
			plan._brush(Rect2(c, Vector2.ZERO).grow(4.5), func(k: int, q: Vector2) -> void: if plan.inside[k] == 0 and near[k] > 0.25: plan.h[k] = lerpf(BANK, plan.h[k], smoothstep(2.4, 4.5, q.distance_to(c))))


func mask() -> void:
	for k in near.size(): if near[k] < 0.75 and plan.inside[k] == 0: plan.mask[k] = 0
	for b: Dictionary in bridges:
		plan._brush(Rect2(b.a, Vector2.ZERO).expand(b.b).grow(3.0), func(k: int, q: Vector2) -> void:
			var x := (q - (b.a as Vector2)).dot(b.dir)
			var y := absf((q - (b.a as Vector2)).dot(b.n))
			if x > -0.6 and x < float(b.L) + 0.6 and y < float(b.hw) + 0.45: plan.mask[k] = 1)


## Whether a bridge's parapet stands here, or it is so near that nobody's way should lead there.
func parapet(q: Vector2) -> bool:
	for b: Dictionary in bridges:
		var v := q - (b.a as Vector2)
		var x := v.dot(b.dir)
		var y := absf(v.dot(b.n))
		if x > -0.3 and x < float(b.L) + 0.3 and y > float(b.hw) - 0.38 and y < float(b.hw) + 0.7: return true
	return false


## The bridge q is on, or null.
func bridge(q: Vector2) -> Variant:
	for b: Dictionary in bridges:
		var v := q - (b.a as Vector2)
		var x := v.dot(b.dir)
		if x >= 0.0 and x <= float(b.L) and absf(v.dot(b.n)) <= float(b.hw): return b
	return null


static func top(b: Dictionary, x: float) -> float:
	var e := x / float(b.L) * 2.0 - 1.0
	return BANK + 0.03 + float(b.rise) * pow(maxf(0.0, 1.0 - e * e), 1.15)


func height(q: Vector2) -> float:
	var b: Variant = bridge(q)
	return top(b, (q - (b.a as Vector2)).dot(b.dir)) if b != null else -INF


# ------------------------------------------------------------------ to see
## Everything of stone about them, in the town's own metres.
func mesh(fine := true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1502
	var stone := BASALT if logs else STONE
	for l: Array in banks:
		QuayBrush.face(st, l[0], l[1], stone * Color(0.93, 0.93, 0.93), rng, false)
		QuayBrush.coping(st, l[0], l[1], KERB, stone * (1.5 if logs else 1.0), rng, false)
		if fine and not logs:
			var s := QuayBrush._measure(l[0])
			var x := 6.0
			while x < s[-1] - 4.0:
				var a := QuayBrush._at(l[0], s, x)
				if bridges.all(func(b: Dictionary) -> bool: return absf(((a[0] as Vector2) - (b.a as Vector2)).dot(b.n)) > float(b.hw) + 1.0): QuayBrush.ring(st, a[0], (a[1] as Vector2).orthogonal() * float(l[1]))
				x += rng.randf_range(9.0, 14.0)
	for b: Dictionary in bridges:
		if logs: _trunks(st, b, rng)
		else: _bridge(st, b, rng)
	st.index()
	return st.commit()


## Stage 2.79: trunks side by side from bank to bank, a little arched, and a rail of poles on either hand.
func _trunks(st: SurfaceTool, b: Dictionary, rng: RandomNumberGenerator) -> void:
	var L: float = b.L
	var hw: float = b.hw
	var log_ := func(s: float, r: float, up: float, x0: float, x1: float, col: Color) -> void:
		var seg := 8
		for i in seg:
			var xa := lerpf(x0, x1, float(i) / seg)
			var xb := lerpf(x0, x1, float(i + 1) / seg)
			for k in 6:
				var p: Array = []
				for e: Array in [[xa, k], [xb, k], [xb, k + 1], [xa, k + 1]]:
					var w := TAU * float(e[1]) / 6.0
					var q: Vector2 = (b.a as Vector2) + (b.dir as Vector2) * float(e[0]) + (b.n as Vector2) * (s + cos(w) * r)
					p.append(Vector3(q.x, top(b, float(e[0])) + up - r + sin(w) * r, q.y))
				var m := TAU * (k + 0.5) / 6.0
				var out_ := Vector3((b.n as Vector2).x * cos(m), sin(m), (b.n as Vector2).y * cos(m))
				var c := col
				c.a = 1.0
				st.set_color(c)
				st.set_normal(out_)
				var flip: bool = ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot(out_) > 0.0
				for j: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]): st.add_vertex(p[j])
	var n := int(ceil(hw * 2.0 / 0.34))
	for i in n: log_.call(-hw + (i + 0.5) * hw * 2.0 / n, hw / n + 0.02, 0.0, -0.2, L + 0.2, Color(0.46, 0.35, 0.24) * rng.randf_range(0.85, 1.1))
	for s: float in [-1.0, 1.0]:
		log_.call(s * (hw + 0.1), 0.06, 0.86, 0.0, L, Color(0.50, 0.39, 0.27))
		for x: float in [0.1, L * 0.33, L * 0.67, L - 0.1]: _post(st, (b.a as Vector2) + (b.dir as Vector2) * x + (b.n as Vector2) * s * (hw + 0.1), b.dir, 0.06, top(b, x) - 0.3, top(b, x) + 0.95)


func _bridge(st: SurfaceTool, b: Dictionary, rng: RandomNumberGenerator) -> void:
	var L: float = b.L
	var hw: float = b.hw
	var P := func(x: float, y: float, s: float) -> Vector3:
		var q: Vector2 = (b.a as Vector2) + (b.dir as Vector2) * x + (b.n as Vector2) * s
		return Vector3(q.x, y, q.y)
	var n: Vector2 = b.n
	var d: Vector2 = b.dir
	# the way over it: broad low steps, each a slab with a pale edge
	var count := maxi(6, int(round(L / 0.62)))
	var last := BANK
	for i in count:
		var x0 := L * i / count
		var x1 := L * (i + 1) / count
		var y := top(b, (x0 + x1) * 0.5)
		var col := STONE * rng.randf_range(0.86, 0.98)
		var edge_ := 0.16
		var up := y > last
		var lo := x0 if up else x1 - edge_
		QuayBrush._face(st, [P.call(x0, y, -hw), P.call(x1, y, -hw), P.call(x1, y, hw), P.call(x0, y, hw)], n * 0.001, col)
		QuayBrush._face(st, [P.call(lo, y + 0.006, -hw), P.call(lo + edge_, y + 0.006, -hw), P.call(lo + edge_, y + 0.006, hw), P.call(lo, y + 0.006, hw)], n * 0.001, STONE * 1.14)
		QuayBrush._face(st, [P.call(x0, y, -hw), P.call(x0, y, hw), P.call(x0, last, hw), P.call(x0, last, -hw)], -d if up else d, STONE * (0.98 if up else 0.90))
		last = y
	QuayBrush._face(st, [P.call(L, last, -hw), P.call(L, last, hw), P.call(L, BANK - 0.1, hw), P.call(L, BANK - 0.1, -hw)], d, STONE * 0.9)
	# its arch: how high the underside is, along it
	var r := float(b.clear) * 0.5 + 0.05
	var crown := top(b, L * 0.5) - 0.46
	var foot := 0.25
	var under := func(x: float) -> float:
		var e := (x - L * 0.5) / r
		return -INF if absf(e) >= 1.0 else foot + (crown - foot) * sqrt(maxf(0.0, 1.0 - e * e))
	var seg := maxi(18, int(L * 1.6))
	var th := 0.30
	for s: float in [-1.0, 1.0]:
		var o := hw + th
		for i in seg:
			var x0 := L * i / seg
			var x1 := L * (i + 1) / seg
			var u0: float = under.call(x0)
			var u1: float = under.call(x1)
			var b0 := maxf(u0, BANK - 0.5 if u0 == -INF else u0)
			var b1 := maxf(u1, BANK - 0.5 if u1 == -INF else u1)
			if u0 == -INF and u1 != -INF: b0 = foot
			if u1 == -INF and u0 != -INF: b1 = foot
			var t0 := top(b, x0) + 0.82
			var t1 := top(b, x1) + 0.82
			var col := BRICK * rng.randf_range(0.93, 1.05)
			QuayBrush._face(st, [P.call(x0, t0, s * o), P.call(x1, t1, s * o), P.call(x1, b1, s * o), P.call(x0, b0, s * o)], n * s, col)
			QuayBrush._face(st, [P.call(x0, t0, s * hw), P.call(x1, t1, s * hw), P.call(x1, t1 - 1.1, s * hw), P.call(x0, t0 - 1.1, s * hw)], -n * s, col * 0.95)
			# a rail of pale stone along the parapet, and one where the road is
			for band: Array in [[t0, t1, 0.13, 0.05], [t0 - 0.86, t1 - 0.86, 0.12, 0.03]]:
				var out_: float = o + float(band[3])
				var in_: float = hw - float(band[3])
				QuayBrush._face(st, [P.call(x0, band[0] + band[2], s * out_), P.call(x1, band[1] + band[2], s * out_), P.call(x1, band[1], s * out_), P.call(x0, band[0], s * out_)], n * s, STONE * 1.08)
				QuayBrush._face(st, [P.call(x0, band[0] + band[2], s * out_), P.call(x1, band[1] + band[2], s * out_), P.call(x1, band[1] + band[2], s * in_), P.call(x0, band[0] + band[2], s * in_)], n * 0.001, STONE * 1.16)
				if band[0] == t0: QuayBrush._face(st, [P.call(x0, band[0] + band[2], s * in_), P.call(x1, band[1] + band[2], s * in_), P.call(x1, band[1], s * in_), P.call(x0, band[0], s * in_)], -n * s, STONE)
			if u0 != -INF or u1 != -INF:                         # (the ring of the arch, and under it)
				QuayBrush._face(st, [P.call(x0, b0 + 0.34, s * (o + 0.04)), P.call(x1, b1 + 0.34, s * (o + 0.04)), P.call(x1, b1, s * (o + 0.04)), P.call(x0, b0, s * (o + 0.04))], n * s, STONE * (1.05 if i % 2 else 0.94))
				if s > 0.0:
					var pa := [P.call(x0, b0, -o), P.call(x1, b1, -o), P.call(x1, b1, o), P.call(x0, b0, o)]
					_under(st, pa, BRICK * 0.62)
		# a post at either end
		for x: float in [0.0, L]:
			var c: Vector2 = (b.a as Vector2) + d * x + n * s * (hw + th * 0.5)
			_post(st, c, d, 0.24, BANK - 0.3, BANK + 1.18)


## Where the town's boats lie along the banks: [transforms]. `long`, `wide`: of one of them.
func moorings(long: float, wide: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 697
	var out: Array = []
	for l: Array in banks:
		var s := QuayBrush._measure(l[0])
		var x := rng.randf_range(6.0, 14.0)
		while x < s[-1] - 6.0:
			var a := QuayBrush._at(l[0], s, x)
			var t: Vector2 = a[1]
			var o := t.orthogonal() * float(l[1])
			var c: Vector2 = (a[0] as Vector2) + o * (wide * 0.5 + 0.35)
			var ok := bridges.all(func(b: Dictionary) -> bool: return Geometry2D.get_closest_point_to_segment(c, b.a, b.b).distance_to(c) > long * 0.5 + float(b.hw) + 0.6)
			for e: float in [-0.5, 0.0, 0.5]:
				var q := c + t * long * e
				var d := edge(q)
				ok = ok and d < -wide * 0.5 - 0.1 and d > -wide * 0.5 - 1.4
			if ok: out.append(Transform3D(Basis(Vector3.UP, atan2(t.x, t.y) + rng.randf_range(-0.03, 0.03)), Vector3(c.x, -0.10, c.y)))
			x += rng.randf_range(9.0, 26.0) if ok else 3.0
	return out


static func _under(st: SurfaceTool, p: Array, col: Color) -> void:
	var n: Vector3 = (p[1] - p[0]).cross(p[3] - p[0]).normalized()
	if n.y > 0.0: n = -n
	col.a = 1.0
	st.set_color(col)
	st.set_normal(n)
	var flip: bool = (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0
	for i: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]): st.add_vertex(p[i])


static func _post(st: SurfaceTool, c: Vector2, d: Vector2, r: float, y0: float, y1: float) -> void:
	var n := d.orthogonal()
	var q := [c - d * r - n * r, c + d * r - n * r, c + d * r + n * r, c - d * r + n * r]
	for i in 4:
		var a: Vector2 = q[i]
		var b: Vector2 = q[(i + 1) % 4]
		QuayBrush._face(st, [Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y), Vector3(b.x, y0, b.y), Vector3(a.x, y0, a.y)], ((a + b) * 0.5 - c).normalized(), STONE * 1.05)
	QuayBrush._face(st, [Vector3(q[0].x, y1, q[0].y), Vector3(q[1].x, y1, q[1].y), Vector3(q[2].x, y1, q[2].y), Vector3(q[3].x, y1, q[3].y)], n * 0.001, STONE * 1.15)


# ------------------------------------------------------------------ to walk on
## [what is walked on, what stands in the way]. in_: how far within its edges (for finding the way).
func faces(in_: float) -> Array:
	var f := PackedVector3Array()
	var w := PackedVector3Array()
	for l: Array in banks:
		var p: Array = l[0]
		for i in p.size() - 1:
			var a: Vector2 = p[i]
			var b: Vector2 = p[i + 1]
			var o := (b - a).normalized().orthogonal() * float(l[1])
			var e := 0.05 if in_ == 0.0 else -0.8
			TownWalk._quad(f, TownWalk._v3(a + o * e, BANK + 0.16), TownWalk._v3(b + o * e, BANK + 0.16), TownWalk._v3(b - o * KERB, BANK + 0.16), TownWalk._v3(a - o * KERB, BANK + 0.16))
			TownWalk._quad(f, TownWalk._v3(a - o * KERB, BANK + 0.16), TownWalk._v3(b - o * KERB, BANK + 0.16), TownWalk._v3(b - o * (KERB + 0.5), BANK - 0.06), TownWalk._v3(a - o * (KERB + 0.5), BANK - 0.06))
	for b: Dictionary in bridges:
		for x: float in [(float(b.L) - float(b.clear)) * 0.5 - 0.15, (float(b.L) + float(b.clear)) * 0.5 + 0.15]:             # (nobody goes along outside of it, over the water)
			for s: float in [-1.0, 1.0]:
				var g := (b.a as Vector2) + (b.dir as Vector2) * x + (b.n as Vector2) * s * float(b.hw)
				var e := g + (b.n as Vector2) * s * 2.4
				var v := [TownWalk._v3(g, 0.0), TownWalk._v3(e, 0.0), TownWalk._v3(e, BANK + 2.4), TownWalk._v3(g, BANK + 2.4)]
				w.append_array([v[0], v[1], v[2], v[0], v[2], v[3]])
		var n := maxi(8, int(float(b.L)))
		var hw := float(b.hw) - in_ * 0.2
		for i in n:
			var x0 := float(b.L) * i / n - (0.8 if i == 0 else 0.0)
			var x1 := float(b.L) * (i + 1) / n + (0.8 if i == n - 1 else 0.0)
			var y0 := top(b, x0) - (0.08 if i == 0 else 0.0)
			var y1 := top(b, x1) - (0.08 if i == n - 1 else 0.0)
			var q := func(x: float, y: float, s: float) -> Vector3:
				var v: Vector2 = (b.a as Vector2) + (b.dir as Vector2) * x + (b.n as Vector2) * s
				return Vector3(v.x, y, v.y)
			TownWalk._quad(f, q.call(x0, y0, -hw), q.call(x1, y1, -hw), q.call(x1, y1, hw), q.call(x0, y0, hw))
			var a0 := maxf(x0, 0.0)
			var a1 := minf(x1, b.L)
			for s: float in [-1.0, 1.0]:
				for side_: float in [float(b.hw) * s, (float(b.hw) + 0.3) * s]:
					var v := [q.call(a0, y0 - 0.6, side_), q.call(a1, y1 - 0.6, side_), q.call(a1, y1 + 0.95, side_), q.call(a0, y0 + 0.95, side_)]
					w.append_array([v[0], v[1], v[2], v[0], v[2], v[3]])
				var t := [q.call(a0, y0 + 0.95, float(b.hw) * s), q.call(a1, y1 + 0.95, float(b.hw) * s), q.call(a1, y1 + 0.95, (float(b.hw) + 0.3) * s), q.call(a0, y0 + 0.95, (float(b.hw) + 0.3) * s)]
				TownWalk._quad(w, t[0], t[1], t[2], t[3])
	return [f, w]
