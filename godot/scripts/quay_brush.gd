class_name QuayBrush
## Stage 2.52: the quay, drawn along its line as the streets are along theirs. It had been a flat brown or grey band standing in the water; now it is laid stone by stone (or
## board by board, on piles): courses of blocks with their joints broken, green with weed where the tide wets them, a coping of long stones, iron rings to make fast to, a stair
## down to the boats near either end, and proper corners where it turns back to the land. For the open world and the walkable towns alike (Harbours.quay).
##   even(run)     draws a traced shoreline out smooth: the trace follows the coast's own grid and had small kinks in it
##   face(...)     the wall under one stretch of edge

const TOP := Harbours.TOP
const FOOT := Harbours.FOOT
const COURSES := [0.40, 0.44, 0.50, 0.52, 0.56]      # from the coping down: past the waterline; below that a plain face will do
const JOINT := 0.022
const WEED := Color(0.27, 0.33, 0.20)
const WET := Color(0.30, 0.29, 0.25)


## Points and normals of a run ([point, seaward normal, t]) evened out along it; its ends stay.
static func even(run: Array, rounds := 6) -> Array:
	var n := run.size()
	if n < 5: return run
	var p: Array = run.map(func(e: Array) -> Vector2: return e[0])
	for r in rounds:
		var q := p.duplicate()
		for i in range(1, n - 1): q[i] = (p[i] as Vector2) * 0.5 + ((p[i - 1] as Vector2) + p[i + 1]) * 0.25
		p = q
	var out: Array = []
	for i in n:
		var t: Vector2 = ((p[mini(i + 1, n - 1)] as Vector2) - p[maxi(i - 1, 0)]).normalized()
		var nr := t.orthogonal()
		if nr.dot(run[i][1]) < 0.0: nr = -nr
		out.append([p[i], nr, run[i][2]])
	return out


## The line of the edge as one long measure: [points, length up to each].
static func _measure(l: Array) -> PackedFloat32Array:
	var s := PackedFloat32Array([0.0])
	for i in range(1, l.size()): s.append(s[-1] + (l[i - 1] as Vector2).distance_to(l[i]))
	return s


static func _at(l: Array, s: PackedFloat32Array, x: float) -> Array:
	var i := clampi(s.bsearch(x) - 1, 0, l.size() - 2)
	var d := maxf(0.001, s[i + 1] - s[i])
	var t: Vector2 = ((l[i + 1] as Vector2) - l[i]) / d
	return [(l[i] as Vector2) + t * (x - s[i]), t]


## The wall below the edge `l` (points of its face, the water to the side `sgn` of the way it runs), from under the coping down.
static func face(st: SurfaceTool, l: Array, sgn: float, stone: Color, rng: RandomNumberGenerator, timber: bool) -> void:
	var s := _measure(l)
	var L := s[-1]
	if L < 0.4: return
	var y := TOP
	var rows: Array = COURSES if not timber else [0.30, 0.30, 0.30, 0.30, 0.30, 0.30, 0.30]
	for k in rows.size():
		var y0 := y - float(rows[k])
		var x := 0.0
		var first := true
		while x < L - 0.01:
			var w := rng.randf_range(0.85, 1.55) if not timber else rng.randf_range(3.6, 6.0)
			if first and k % 2 == 1: w *= 0.55
			first = false
			var e := x + w
			if L - e < 0.5: e = L
			var a := _at(l, s, x)
			var b := _at(l, s, e)
			var out := (a[1] as Vector2).orthogonal() * sgn
			var out2 := (b[1] as Vector2).orthogonal() * sgn
			var d := rng.randf_range(0.03, 0.075)
			var col := stone * rng.randf_range(0.86, 1.10) * Color(1, rng.randf_range(0.975, 1.0), rng.randf_range(0.94, 1.0))
			var mid := (y + y0) * 0.5
			if mid < 0.75: col = col.lerp(WET, 0.45)
			if mid < 0.42: col = col.lerp(WEED, rng.randf_range(0.45, 0.8))
			col.a = 1.0
			_block(st, a[0], b[0], out, out2, y - JOINT, y0 + JOINT, d, col)
			x = e
		y = y0
	# what is behind the joints, and the wall on down under water
	for i in l.size() - 1:
		var a: Vector2 = l[i]
		var b: Vector2 = l[i + 1]
		if sgn < 0.0: var c := a; a = b; b = c
		_quad(st, a, b, TOP, y, stone * 0.55)
		_quad(st, a, b, y, FOOT, stone.lerp(WEED, 0.6) * 0.8)


## A stone of the face: its front a little before the wall and drawn in at the edges.
static func _block(st: SurfaceTool, a: Vector2, b: Vector2, na: Vector2, nb: Vector2, y1: float, y0: float, d: float, col: Color) -> void:
	var t := (b - a).normalized()
	a += t * JOINT
	b -= t * JOINT
	var c := 0.05
	var p := [_v(a, y1), _v(b, y1), _v(b, y0), _v(a, y0)]
	var q := [_v(a + na * d + t * c, y1 - c), _v(b + nb * d - t * c, y1 - c), _v(b + nb * d - t * c, y0 + c), _v(a + na * d + t * c, y0 + c)]
	_face(st, [q[0], q[1], q[2], q[3]], na, col)
	for i in 4:
		var j := (i + 1) % 4
		_face(st, [p[i], p[j], q[j], q[i]], na, col * ([1.12, 0.92, 0.72, 0.92][i] as float))


static func _v(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)


static func _face(st: SurfaceTool, p: Array, out: Vector2, col: Color) -> void:
	var n: Vector3 = (p[1] - p[0]).cross(p[3] - p[0]).normalized()
	var o := Vector3(out.x, 0.0, out.y)
	if n.dot(o) < 0.0 and absf(n.dot(o)) > 0.05: n = -n
	elif absf(n.dot(o)) <= 0.05 and n.y < 0.0: n = -n
	col.a = 1.0
	st.set_color(col)
	st.set_normal(n)
	# (Godot's front faces wind clockwise)
	var flip: bool = (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0
	for i: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]): st.add_vertex(p[i])


static func _quad(st: SurfaceTool, a: Vector2, b: Vector2, y1: float, y0: float, col: Color) -> void:
	_face(st, [_v(a, y1), _v(b, y1), _v(b, y0), _v(a, y0)], Vector2(b.y - a.y, a.x - b.x).normalized(), col)


## The coping: long stones, their top a hand higher than the deck. inner: how far in they reach.
static func coping(st: SurfaceTool, l: Array, sgn: float, inner: float, stone: Color, rng: RandomNumberGenerator, timber: bool) -> void:
	var s := _measure(l)
	var L := s[-1]
	var x := 0.0
	var h := TOP + 0.18
	while x < L - 0.01:
		var e := x + (rng.randf_range(1.1, 1.8) if not timber else rng.randf_range(4.0, 7.0))
		if L - e < 0.6: e = L
		var a := _at(l, s, x)
		var b := _at(l, s, e)
		var oa := (a[1] as Vector2).orthogonal() * sgn
		var ob := (b[1] as Vector2).orthogonal() * sgn
		var t: Vector2 = ((b[0] as Vector2) - (a[0] as Vector2)).normalized()
		var pa: Vector2 = (a[0] as Vector2) + t * 0.012
		var pb: Vector2 = (b[0] as Vector2) - t * 0.012
		var col := stone * rng.randf_range(0.92, 1.08)
		var f0 := 0.09
		var c := 0.035
		_face(st, [_v(pa + oa * (f0 - c), h), _v(pb + ob * (f0 - c), h), _v(pb - ob * inner, h), _v(pa - oa * inner, h)], oa, col)
		_face(st, [_v(pa + oa * (f0 - c), h), _v(pb + ob * (f0 - c), h), _v(pb + ob * f0, h - c), _v(pa + oa * f0, h - c)], oa, col * 1.08)
		_face(st, [_v(pa + oa * f0, h - c), _v(pb + ob * f0, h - c), _v(pb + ob * f0, TOP - 0.03), _v(pa + oa * f0, TOP - 0.03)], oa, col * 0.93)
		_face(st, [_v(pa - oa * inner, h), _v(pb - ob * inner, h), _v(pb - ob * inner, TOP - 0.02), _v(pa - oa * inner, TOP - 0.02)], -oa, col * 0.9)
		x = e


## An iron ring hanging from its staple.
static func ring(st: SurfaceTool, p: Vector2, out: Vector2) -> void:
	var t := out.orthogonal()
	var c := _v(p + out * 0.13, 1.02)
	var col := Color(0.17, 0.16, 0.16)
	var r := 0.17
	var w := 0.026
	var ex := Vector3(t.x, 0, t.y)
	var eo := Vector3(out.x, 0, out.y)
	for i in 10:
		var a := i * TAU / 10.0
		var b := (i + 1) * TAU / 10.0
		var va := ex * cos(a) + Vector3.UP * sin(a)
		var vb := ex * cos(b) + Vector3.UP * sin(b)
		_face(st, [c + va * (r + w) + eo * w, c + vb * (r + w) + eo * w, c + vb * (r - w) + eo * w, c + va * (r - w) + eo * w], out, col)
		_face(st, [c + va * (r + w) + eo * w, c + vb * (r + w) + eo * w, c + vb * (r + w) - eo * w * 2.0, c + va * (r + w) - eo * w * 2.0], Vector2(t.x, t.y) * signf(cos((a + b) * 0.5) + 0.001), col)
	var u := c + Vector3.UP * r
	_face(st, [u + ex * 0.05 + eo * 0.03 + Vector3.UP * 0.06, u - ex * 0.05 + eo * 0.03 + Vector3.UP * 0.06, u - ex * 0.05 + eo * 0.03 - Vector3.UP * 0.05, u + ex * 0.05 + eo * 0.03 - Vector3.UP * 0.05], out, col * 0.8)


## A stair along the face, down into the water: from place x along the edge, going the way `dir` (+1 or -1).
static func stair(st: SurfaceTool, l: Array, sgn: float, x: float, dir: float, stone: Color) -> void:
	var s := _measure(l)
	var n := 9
	var run := 0.32
	var rise := (TOP + 0.35) / n
	for k in n:
		var a := _at(l, s, clampf(x + dir * run * k, 0.0, s[-1]))
		var b := _at(l, s, clampf(x + dir * run * (k + 1), 0.0, s[-1]))
		var oa := (a[1] as Vector2).orthogonal() * sgn
		var y := TOP - rise * k
		var col := stone * (0.95 if k % 2 else 1.03)
		if y < 0.75: col = col.lerp(WET, 0.45)
		if y < 0.40: col = col.lerp(WEED, 0.6)
		var pa: Vector2 = a[0]
		var pb: Vector2 = b[0]
		_face(st, [_v(pa, y), _v(pb, y), _v(pb + oa * 1.15, y), _v(pa + oa * 1.15, y)], oa * 0.01, col * 1.05)
		_face(st, [_v(pa + oa * 1.15, y), _v(pb + oa * 1.15, y), _v(pb + oa * 1.15, FOOT), _v(pa + oa * 1.15, FOOT)], oa, col * 0.86)
		_face(st, [_v(pb, y), _v(pb + oa * 1.15, y), _v(pb + oa * 1.15, y - rise), _v(pb, y - rise)], (pb - pa).normalized(), col * 0.92)
		if k == 0: _face(st, [_v(pa, y), _v(pa + oa * 1.15, y), _v(pa + oa * 1.15, FOOT), _v(pa, FOOT)], (pa - pb).normalized(), col * 0.86)


## The whole of it along a run: into `st`.
static func quay(st: SurfaceTool, run: Array, width: float, style: Dictionary, timber: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%.0v" % run[0][0])
	var fr: Array = run.map(func(e: Array) -> Vector2: return (e[0] as Vector2) + (e[1] as Vector2) * 1.0)
	var bk: Array = run.map(func(e: Array) -> Vector2: return (e[0] as Vector2) - (e[1] as Vector2) * width)
	var along: Vector2 = (fr[1] as Vector2) - fr[0]
	var sgn := 1.0 if along.orthogonal().dot(run[0][1]) > 0.0 else -1.0
	var stone: Color = style.face
	if not timber: stone = Color(0.60, 0.565, 0.50)
	face(st, fr, sgn, stone, rng, timber)
	coping(st, fr, sgn, 0.9, style.edge if timber else Color(0.64, 0.61, 0.55), rng, timber)
	# the corners: the wall turns back to the land
	face(st, [bk[0], fr[0]], sgn, stone, rng, timber)
	face(st, [fr[-1], bk[-1]], sgn, stone, rng, timber)
	var s := _measure(fr)
	var L := s[-1]
	if timber:
		var x := 0.25
		while x < L:
			var a := _at(fr, s, x)
			var o := (a[1] as Vector2).orthogonal() * sgn
			Harbours._post(st, (a[0] as Vector2) + o * 0.22, 0.17, FOOT, TOP + 0.45, Color(0.29, 0.21, 0.14) * rng.randf_range(0.85, 1.15))
			x += 3.2
		return
	var x := 5.0
	while x < L - 4.0:
		var a := _at(fr, s, x)
		ring(st, a[0], (a[1] as Vector2).orthogonal() * sgn)
		x += rng.randf_range(7.5, 9.5)
	if L > 40.0:
		stair(st, fr, sgn, 7.5, -1.0, stone)
		stair(st, fr, sgn, L - 7.5, 1.0, stone)
