class_name QuayWorks
## Stage 2.65: what lets a small ship lie at the right height. The quay stands 1.6 m over the water, and most hulls of 1502 have their rail lower than that: her plank went down through the
## stones. So a town with a quay has a pier before it, lower than the quay, of stone or of wood: stairs go down to it from the quay, and along its head, a few metres out, the smaller ships
## lie. Where the quay is too short for that, a stretch of the quay itself runs smoothly down to the same height. And the quays that were of timber around 1500 are of timber.
##   timber(p)     whether a port's quay is of wood
##   plan(...)     what a port has: {"piers": [...], "dips": [...]}  (worked out by towns.gd for the open world and the walkable town alike)
##   build(pier)   one pier, to be looked at;  height(), faces(), on(): to be walked on

const LOW := 0.78                     # the deck of a pier, and the bottom of a lowered stretch of quay
const HIGH := 1.80                    # where its stairs begin: over the coping
const STAIR := 1.6                    # half as wide
const DEEP := 3.8                     # how far the head goes out from its inner edge
const STEPS := 6
const SHORT := 84.0                   # a quay shorter than this has a lowered stretch and no pier
const DIP_HALF := 9.0                 # half the length of its level part
const DIP_RUN := 5.0                  # and how far it takes to come up again at either end

## Whose quays were of wood: the towns of the Baltic and the North, of the English and Dutch rivers, of Muscovy and the northern shore of the Black Sea, the landings of the Ganges, of Burma,
## Siam and the islands, and of the peoples who built with wood altogether.
const WOODEN := ["seville", "london", "hull", "calais", "dieppe", "dublin", "amsterdam", "middelburg", "hamburg", "varna", "gozleve", "azak", "basra", "debal", "salonica", "bahrain",
	"elmina", "sao_tome", "santo_domingo"]
const WOODEN_NATIONS := ["Norway", "Denmark", "Sweden", "Hanse", "Poland", "Lithuania", "Teutonic Order", "Livonia", "Pomerania", "Muscovy",
	"Jolof", "Mali", "Sapes", "Kru", "Benin", "Kongo", "Bengal", "Arakan", "Pegu", "Ayutthaya", "Cambodia", "Champa", "DaiViet", "Malacca", "Aceh", "Pedir", "Pasai", "Aru", "Barus", "Patani", "Palembang",
	"Sunda", "Demak", "Tuban", "Gresik", "Majapahit", "Bali", "Brunei", "Cebu", "Butuan", "Sulu", "Ternate", "Tidore", "Banda", "Hitu", "Ashikaga", "Hosokawa", "Ouchi", "Shimazu", "So", "Matsura", "Hojo",
	"Kakizaki", "Ainu", "Haida", "Makah", "Chumash", "Stadacona", "Hochelaga", "Mikmaq", "Lenape", "Chesapeake", "Roanoke", "Timucua", "Calusa", "Kalinago", "Xaragua", "Higuey", "Boriken", "Cuba", "Jamaica"]
const WOODEN_PIERS := ["constantinople", "venice", "aden"]          # (where the quay is of stone and the landing stages were not)
const STONE_IN := ["visby"]


static func timber(p: Dictionary) -> bool:
	if p.id in WOODEN: return true
	return p.nation in WOODEN_NATIONS and not p.id in STONE_IN


# ------------------------------------------------------------------ what a port has
static func _frame(pts: Array, t: float) -> Array:
	for i in pts.size() - 1:
		var a: float = pts[i][2]
		var b: float = pts[i + 1][2]
		if (pts[i][0] as Vector2).distance_to(pts[i + 1][0]) > 9.0 or not (minf(a, b) <= t and t <= maxf(a, b)): continue
		var f := inverse_lerp(a, b, t) if absf(b - a) > 0.01 else 0.0
		return [(pts[i][0] as Vector2).lerp(pts[i + 1][0], f), (pts[i][1] as Vector2).lerp(pts[i + 1][1], f).normalized()]
	return []


static func long(pts: Array) -> float:
	var l := 0.0
	for i in pts.size() - 1:
		var d := (pts[i][0] as Vector2).distance_to(pts[i + 1][0])
		if d < 9.0: l += d
	return l


## Which stretch of a short quay lies lower: [{t}]. (Wanted before the quay is drawn.)
static func dips(p: Dictionary, pts: Array, hb: Dictionary) -> Array:
	var l := long(pts)
	if l >= SHORT or l < 40.0 or hb.get("jetties", []).any(func(j: Array) -> bool: return absf(float(j[0])) < l * 0.5 + 8.0): return []
	return [{"t": 0.0}]


## How far the quay is lowered at a place `t` along it and `u` metres in from its line.
static func dip_at(list: Array, t: float, u: float) -> float:
	var by := 0.0
	for d: Dictionary in list:
		var f := 1.0 - smoothstep(DIP_HALF, DIP_HALF + DIP_RUN, absf(t - float(d.t)))
		by = maxf(by, f * (1.0 - smoothstep(3.0, 6.2, u)))
	return by * (Harbours.TOP - LOW)


## The piers: [{c, n, along (unit vectors), out (from the quay's line to the inner edge of the head), half (its length), timber, t}].
static func piers(p: Dictionary, pts: Array, hb: Dictionary) -> Array:
	var l := long(pts)
	if l < SHORT: return []
	var big := l > 180.0
	var s := 1.0 if hash(String(p.id)) % 2 == 0 else -1.0
	var want: Array = [[17.0 * s, 9.0 if big else 7.5]]
	if big: want.append([-62.0 * s, 8.0])
	if hb.has("piers"): want = hb.piers
	var wood: bool = timber(p) or p.id in WOODEN_PIERS or (not big and hash(String(p.id) + "pier") % 5 < 3)
	var made: Array = []
	for w: Array in want:
		for by: float in [0.0, 5.0, -5.0, 10.0, -10.0, 16.0, -16.0, 24.0, -24.0, 32.0, -32.0]:
			var d := _pier(p, pts, float(w[0]) + by, float(w[1]), made, hb)
			if d.is_empty(): continue
			d.timber = wood
			made.append(d)
			break
	return made


static func _pier(p: Dictionary, pts: Array, t: float, half: float, made: Array, hb: Dictionary) -> Dictionary:
	var f := _frame(pts, t)
	if f.is_empty() or _frame(pts, t - half - 3.0).is_empty() or _frame(pts, t + half + 3.0).is_empty(): return {}
	var c: Vector2 = f[0]
	var n: Vector2 = f[1]
	var along := Vector2(-n.y, n.x)
	for j: Array in hb.get("jetties", []): if absf(float(j[0]) - t) < half + float(j[2]) * 0.5 + 9.0: return {}
	for m: Array in hb.get("moored", []): if absf(float(m[2]) - t) < half + float(World.ships[m[0]].length) * 0.5 + 3.0: return {}
	for k: float in hb.get("cranes", []): if absf(k - t) < half + 5.0: return {}
	if made.any(func(m: Dictionary) -> bool: return (m.c as Vector2).distance_to(c) < float(m.half) + half + 30.0): return {}
	var out := 3.05
	for e: Array in pts:                                  # (clear of the quay all along, where that curves out to it)
		var v: Vector2 = (e[0] as Vector2) - c
		if absf(v.dot(along)) < half + 2.0: out = maxf(out, v.dot(n) + 2.4)
	if out > 7.0: return {}
	for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for u: float in [0.4, DEEP, DEEP + 3.0]:
			var q := c + along * x * (half + (1.5 if u < 5.0 else 0.0)) + n * (out + u)
			if u > 1.0 and World.height_at(q.x, q.y) > -0.55: return {}
			if World.obstacle_at(q.x, q.y): return {}
	return {"c": c, "n": n, "along": along, "out": out, "half": half, "t": t}


# ------------------------------------------------------------------ to walk on
## [along, out] of a place from where a pier begins.
static func _of(d: Dictionary, q: Vector2) -> Vector2:
	var v: Vector2 = q - d.c
	return Vector2(v.dot(d.along), v.dot(d.n))


## Whether it is over a pier (within its edges by so much), its stairs included.
static func on(d: Dictionary, q: Vector2, in_ := 0.0) -> bool:
	var l := _of(d, q)
	if l.y < 1.0 or l.y > float(d.out) + DEEP - in_: return false
	return absf(l.x) < (STAIR if l.y < float(d.out) + in_ else float(d.half)) - in_


static func height(d: Dictionary, q: Vector2) -> float:
	return lerpf(HIGH, LOW, clampf((_of(d, q).y - 1.2) / 1.8, 0.0, 1.0))


## Its surface, as quads of [point, height]: with the short slope up to it over the quay's coping.
static func faces(d: Dictionary, in_: float) -> Array:
	var at := func(x: float, u: float, y: float) -> Vector3:
		var q: Vector2 = (d.c as Vector2) + (d.along as Vector2) * x + (d.n as Vector2) * u
		return Vector3(q.x, y, q.y)
	var w := STAIR - in_
	var h := float(d.half) - in_
	var o := float(d.out) + in_
	var e := float(d.out) + DEEP - in_
	var out: Array = []
	for r: Array in [[w, -1.0, 1.62, 0.25, HIGH], [w, 0.25, HIGH, 1.2, HIGH], [w, 1.2, HIGH, 3.0, LOW], [w, 3.0, LOW, o, LOW]]:
		if r[1] < r[3]: out.append([at.call(-r[0], r[1], r[2]), at.call(r[0], r[1], r[2]), at.call(r[0], r[3], r[4]), at.call(-r[0], r[3], r[4])])
	for r: Array in [[-h, -w], [-w, w], [w, h]]: out.append([at.call(r[0], o, LOW), at.call(r[1], o, LOW), at.call(r[1], e, LOW), at.call(r[0], e, LOW)])
	return out


## Whether a hull lies too low for the quay itself: her plank would go down through its stones.
static func low(type_id: String) -> bool:
	var all_: Array = []
	var w := DockLife.ways(type_id)
	for side: String in w: for g: Array in w[side]: all_.append(float(g[4]) - 0.3)
	if all_.is_empty(): return false
	all_.sort()
	return float(all_[all_.size() / 2]) < 1.72


## ... and whether so low that a short board over its edge will not do either.
static func too_low(type_id: String) -> bool:
	var best := -INF
	var w := DockLife.ways(type_id)
	for side: String in w: for g: Array in w[side]: best = maxf(best, float(g[4]) - 0.3)
	return best > -INF and best < 1.32


## Stage 2.68: where posts or bollards stand up along its outer edge (its own x).
static func posts(d: Dictionary, wood: bool) -> Array:
	var h := float(d.half)
	if not wood: return [-(h - 0.4), -h * 0.45, h * 0.45, h - 0.4]
	var rows := int(h * 2.0 / 3.0)
	return range(rows + 1).map(func(i: int) -> float: return lerpf(-h + 0.12, h - 0.12, float(i) / rows))


# ------------------------------------------------------------------ to look at
## Built about its beginning on the quay: x along the quay, z back to the land.
static func build(d: Dictionary) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%.0v" % (d.c as Vector2))
	if d.timber: _wood(st, d, rng)
	else: _stone(st, d, rng)
	var mi := MeshInstance3D.new()
	mi.name = "Pier"
	mi.mesh = st.commit()
	mi.material_override = Harbours.material()
	var a: Vector2 = d.along
	var n: Vector2 = d.n
	mi.transform = Transform3D(Basis(Vector3(a.x, 0, a.y), Vector3.UP, Vector3(-n.x, 0, -n.y)), Vector3(d.c.x, 0, d.c.y))
	World.add_obstacle((d.c as Vector2) + n * (float(d.out) + DEEP * 0.5), a, float(d.half) + 0.4, DEEP * 0.5 + 0.4)
	World.add_obstacle((d.c as Vector2) + n * (float(d.out) * 0.5 + 0.5), a, STAIR + 0.4, float(d.out) * 0.5)
	return mi


## A timber from here to there, so wide and so high.
static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, w: float, h: float, col: Color) -> void:
	var f := (b - a).normalized()
	var r := f.cross(Vector3.UP).normalized() * w * 0.5
	var u := r.cross(f).normalized() * h * 0.5
	var c := [a - r - u, a + r - u, a + r + u, a - r + u, b - r - u, b + r - u, b + r + u, b - r + u]
	for q: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [3, 2, 6, 7], [0, 3, 7, 4], [1, 2, 6, 5]]:
		var n: Vector3 = ((c[q[0]] + c[q[1]] + c[q[2]] + c[q[3]]) * 0.25 - (a + b) * 0.5).normalized()
		if absf(n.dot(f)) < 0.5: n = (n - f * n.dot(f)).normalized()
		for t: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
			var flip: bool = ((c[t[1]] - c[t[0]]) as Vector3).cross(c[t[2]] - c[t[0]]).dot(n) > 0.0
			HandProps._tri(st, c[t[0]], c[t[2]] if flip else c[t[1]], c[t[1]] if flip else c[t[2]], n, n, n, col)


static func _wood(st: SurfaceTool, d: Dictionary, rng: RandomNumberGenerator) -> void:
	var top: Color = Harbours.TIMBER.top
	var dark: Color = Harbours.TIMBER.face
	var o := float(d.out)
	var h := float(d.half)
	var box := func(c: Vector3, s: Vector3, col: Color) -> void: HandProps._box(st, c, s, col * rng.randf_range(0.86, 1.10))
	# the landing over the coping, and the steps
	for i in 4: box.call(Vector3(0, HIGH - 0.03, 0.02 - i * 0.31), Vector3(STAIR * 2.0, 0.06, 0.29), top)
	box.call(Vector3(0, 1.67, 0.38), Vector3(STAIR * 2.0, 0.07, 0.40), top)
	for i in STEPS:
		var y := lerpf(HIGH, LOW, (i + 0.5) / STEPS)
		box.call(Vector3(0, y - 0.03, -1.2 - 1.8 * (i + 0.5) / STEPS), Vector3(STAIR * 2.0 - 0.16, 0.06, 0.32), top)
	for e: float in [-1.0, 1.0]:
		_beam(st, Vector3(e * (STAIR - 0.04), HIGH - 0.12, -1.15), Vector3(e * (STAIR - 0.04), LOW - 0.10, -3.05), 0.09, 0.30, dark)          # (the strings the steps are let into)
		for u: float in [1.25, 3.0]: box.call(Vector3(e * STAIR, (Harbours.FOOT + lerpf(HIGH, LOW, (u - 1.2) / 1.8) + 0.95) * 0.5, -u), Vector3(0.16, lerpf(HIGH, LOW, (u - 1.2) / 1.8) + 0.95 - Harbours.FOOT, 0.16), dark)
		_beam(st, Vector3(e * STAIR, HIGH + 0.92, -1.10), Vector3(e * STAIR, LOW + 0.92, -3.10), 0.09, 0.09, top)                                # and a rail to hold on to
		_beam(st, Vector3(e * STAIR, HIGH + 0.45, -1.20), Vector3(e * STAIR, LOW + 0.45, -3.02), 0.06, 0.07, top)
	var u := 3.12
	while u < o:
		box.call(Vector3(0, LOW - 0.03, -u), Vector3(STAIR * 2.0, 0.06, 0.22), top)
		u += 0.24
	# the head: boards across it
	var x := -h + 0.12
	while x < h:
		box.call(Vector3(x, LOW - 0.03 + rng.randf_range(-0.006, 0.006), -(o + DEEP * 0.5) + rng.randf_range(-0.04, 0.04)), Vector3(0.225, 0.06, DEEP - 0.04), top)
		x += 0.24
	for z: float in [0.12, DEEP * 0.5, DEEP - 0.12]: HandProps._box(st, Vector3(0, LOW - 0.20, -(o + z)), Vector3(h * 2.0 - 0.1, 0.24, 0.20), dark)
	HandProps._box(st, Vector3(0, 0.30, -(o + DEEP - 0.10)), Vector3(h * 2.0 - 0.1, 0.16, 0.14), dark * 0.85)
	var rows := int(h * 2.0 / 3.0)
	for i in rows + 1:
		var px := lerpf(-h + 0.12, h - 0.12, float(i) / rows)
		for z: float in [0.10, DEEP - 0.10]:
			var tall := i == 0 or i == rows or (z > 1.0 and i % 2 == 0 and absf(px) > 3.0)
			box.call(Vector3(px, (Harbours.FOOT + LOW + (0.55 if tall else 0.03)) * 0.5, -(o + z + (0.16 if z > 1.0 else -0.16))), Vector3(0.24, LOW + (0.55 if tall else 0.03) - Harbours.FOOT, 0.24), dark)
		if i % 2 == 0: box.call(Vector3(px, -0.15, -(o + DEEP * 0.5)), Vector3(0.12, 0.14, DEEP), dark * 0.8)


static func _stone(st: SurfaceTool, d: Dictionary, rng: RandomNumberGenerator) -> void:
	var stone := Color(0.60, 0.565, 0.50)
	var pale := Color(0.64, 0.61, 0.55)
	var o := float(d.out)
	var h := float(d.half)
	var deep := Harbours.FOOT
	var tint := func(c: Color, y: float) -> Color:
		c = c * rng.randf_range(0.88, 1.08) * Color(1, rng.randf_range(0.98, 1.0), rng.randf_range(0.95, 1.0))
		if y < 0.62: c = c.lerp(QuayBrush.WET, 0.45)
		if y < 0.40: c = c.lerp(QuayBrush.WEED, rng.randf_range(0.45, 0.8))
		c.a = 1.0
		return c
	# the stair, each step a slab of its own on a solid flight
	HandProps._box(st, Vector3(0, HIGH - 0.08, -0.55), Vector3(STAIR * 2.0, 0.16, 1.30), tint.call(pale, 1.8))
	HandProps._box(st, Vector3(0, 1.655, 0.34), Vector3(STAIR * 2.0, 0.11, 0.46), tint.call(pale, 1.8))
	for i in STEPS:
		var y := HIGH - (HIGH - LOW) * (i + 0.6) / STEPS
		HandProps._box(st, Vector3(0, y - 0.09, -1.2 - 0.3 * (i + 0.5)), Vector3(STAIR * 2.0, 0.18, 0.34), tint.call(pale, y))
		HandProps._box(st, Vector3(0, (y - 0.18 + deep) * 0.5, -1.2 - 0.3 * (i + 0.5)), Vector3(STAIR * 2.0 - 0.06, y - 0.18 - deep, 0.30), stone * 0.75)
	if o > 3.1: HandProps._box(st, Vector3(0, (LOW + deep) * 0.5, -(3.0 + o) * 0.5), Vector3(STAIR * 2.0, LOW - deep, o - 3.0 + 0.1), tint.call(pale, 0.7))
	# the head: a core, its paving, and courses of blocks before it on every side
	HandProps._box(st, Vector3(0, (LOW - 0.10 + deep) * 0.5, -(o + DEEP * 0.5)), Vector3(h * 2.0 - 0.24, LOW - 0.10 - deep, DEEP - 0.24), stone.lerp(QuayBrush.WEED, 0.4) * 0.6)
	for r in 3:
		var x := -h + 0.45
		var z0 := 0.45 + r * (DEEP - 0.9) / 3.0
		while x < h - 0.46:
			var w := rng.randf_range(0.8, 1.7)
			if h - 0.45 - x - w < 0.5: w = h - 0.45 - x
			HandProps._box(st, Vector3(x + w * 0.5, LOW - 0.06, -(o + z0 + (DEEP - 0.9) / 6.0)), Vector3(w - 0.025, 0.12, (DEEP - 0.9) / 3.0 - 0.025), tint.call(stone, 0.7))
			x += w
	for side: Array in [[true, 0.0], [true, DEEP], [false, -1.0], [false, 1.0]]:
		var long_: float = h * 2.0 if side[0] else DEEP
		for k in 4:
			var y1: float = LOW - [0.0, 0.17, 0.60, 1.05][k]
			var y0: float = LOW - [0.17, 0.60, 1.05, 1.50][k]
			var a := 0.0
			while a < long_ - 0.01:
				var w: float = rng.randf_range(0.9, 1.6) * (0.5 if a == 0.0 and k % 2 == 1 else 1.0)
				if long_ - a - w < 0.5: w = long_ - a
				var depth := 0.45 if k == 0 else 0.22
				var c := Vector3(-h + a + w * 0.5, (y0 + y1) * 0.5, -(o + (depth * 0.5 if side[1] == 0.0 else DEEP - depth * 0.5))) if side[0] else Vector3(float(side[1]) * (h - depth * 0.5), (y0 + y1) * 0.5, -(o + a + w * 0.5))
				var s := Vector3(w - 0.03, y1 - y0 - 0.02, depth) if side[0] else Vector3(depth, y1 - y0 - 0.02, w - 0.03)
				HandProps._box(st, c, s * (Vector3(1, 1, 1) if side[0] else Vector3(0.995, 0.99, 1)), tint.call(pale if k == 0 else stone, y0))
				a += w
	for e: float in [-1.0, 1.0]:                          # stones to make fast to
		for x: float in [h - 0.4, h * 0.45]: HandProps._turn(st, [[0.17, 0.0], [0.15, 0.34], [0.20, 0.40], [0.19, 0.50], [0.0, 0.54]], tint.call(stone, 1.0), Vector3(e * x, LOW, -(o + DEEP - 0.4)))


# ------------------------------------------------------------------ the walkable town's own ground (TownFloor)
## The ground built beforehand has the quay flat and of stone. Where a stretch of it is lowered, it is bent down here as it is loaded; and where the quay is of timber its stone coping is
## left out (the boards are laid over the rest: boards()).
static func fit(plan: TownPlan) -> void:
	var f := plan.floor_
	if f == null or plan.quay.is_empty(): return
	for i in f.tiles.size(): f.tiles[i] = _level(plan, f.tiles[i])
	if plan.dips.is_empty() and not plan.wooden: return
	if not plan.dips.is_empty():
		for i in f.tiles.size(): f.tiles[i] = _bent(plan, f.tiles[i], false)
		for j in f.nz:
			for i in f.nx:
				var q := Vector2(f.ox + i * 0.5, f.oz + j * 0.5)
				if q.distance_squared_to(plan.shore) < 900.0: f.h[j * f.nx + i] -= plan.lowered(q)
	for i in f.edging.size(): f.edging[i] = _bent(plan, f.edging[i], plan.wooden)


## Stage 2.68: along its coping the paving sagged here and there, for its height was taken half from the water before it, and what lies beneath showed through as grey corners. It is lifted to
## the height of the quay.
static func _level(plan: TownPlan, m: ArrayMesh) -> ArrayMesh:
	var box := m.get_aabb()
	var r := Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(1.0)
	if not plan.quay.any(func(e: Array) -> bool: return r.grow(5.0).has_point(e[0])): return m
	var top := plan.DECK + 0.012
	var out := ArrayMesh.new()
	var some := false
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var changed := false
		for i in v.size():
			var y := v[i].y
			if y > top - 0.004 or y < top - 1.6: continue
			var u := plan.quay_at(Vector2(v[i].x, v[i].z))
			if u[1] > 0.02 or u[0] < 0.86 or u[0] > 2.4: continue
			v[i].y = top
			changed = true
		if changed:
			arr[Mesh.ARRAY_VERTEX] = v
			some = true
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, m.surface_get_format(s) & ~((1 << Mesh.ARRAY_MAX) - 1) & Mesh.ARRAY_FLAG_USE_2D_VERTICES)
		out.surface_set_material(out.get_surface_count() - 1, m.surface_get_material(s))
	return out if some else m


static func _bent(plan: TownPlan, m: ArrayMesh, bare: bool) -> ArrayMesh:
	var box := m.get_aabb()
	var r := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	var near := false
	for e: Array in plan.quay: if r.grow(8.0).has_point(e[0]): near = true; break
	if not near: return m
	var out := ArrayMesh.new()
	var some := false
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] else PackedInt32Array(range((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var keep := PackedInt32Array()
		var work: Array = []
		for t in range(0, idx.size(), 3):
			var a := v[idx[t]]
			var b := v[idx[t + 1]]
			var c := v[idx[t + 2]]
			var mid := (a + b + c) / 3.0
			if bare and mid.y > 1.40 and mid.y < 1.85:
				var u := plan.quay_at(Vector2(mid.x, mid.z))
				if u[0] < 1.05 and u[0] > -0.6 and u[1] < 0.3:
					some = true
					continue
			if not plan.dips.is_empty() and minf(mid.distance_to(Vector3(plan.shore.x, mid.y, plan.shore.y)), 99.0) < 34.0 and (plan.lowered(Vector2(a.x, a.z)) + plan.lowered(Vector2(b.x, b.z)) + plan.lowered(Vector2(c.x, c.z)) + plan.lowered(Vector2(mid.x, mid.z)) > 0.0
					or maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) > 1.2):
				work.append([idx[t], idx[t + 1], idx[t + 2]])
				continue
			keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
		if not work.is_empty():
			some = true
			_split(plan, arr, work, keep)
		if keep.is_empty(): continue
		arr[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, m.surface_get_format(s) & ~((1 << Mesh.ARRAY_MAX) - 1) & Mesh.ARRAY_FLAG_USE_2D_VERTICES)
		out.surface_set_material(out.get_surface_count() - 1, m.surface_get_material(s))
	return out if some else m


## Cut finer, that it may bend; and lowered.
static func _split(plan: TownPlan, arr: Array, work: Array, keep: PackedInt32Array) -> void:
	var cut := {}
	var half := func(i: int, j: int) -> int:
		var k := Vector2i(mini(i, j), maxi(i, j))
		if cut.has(k): return cut[k]
		var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for c in Mesh.ARRAY_MAX:
			if c == Mesh.ARRAY_INDEX or arr[c] == null or arr[c].is_empty(): continue
			var a: Variant = arr[c]
			var per: int = a.size() / n
			for e in per:
				if a is PackedByteArray or a is PackedInt32Array: a.append(a[i * per + e])
				else: a.append((a[i * per + e] + a[j * per + e]) * 0.5)
			arr[c] = a
		cut[k] = n
		return n
	var was: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var done: Array = []
	while not work.is_empty():
		var t: Array = work.pop_back()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var l := [v[t[0]].distance_to(v[t[1]]), v[t[1]].distance_to(v[t[2]]), v[t[2]].distance_to(v[t[0]])]
		var far: int = l.find(l.max())
		if float(l[far]) < 0.7:
			done.append(t)
			continue
		var i: int = t[far]
		var j: int = t[(far + 1) % 3]
		var o: int = t[(far + 2) % 3]
		var m: int = half.call(i, j)
		work.append([i, m, o])
		work.append([m, j, o])
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bent := {}
	for t: Array in done:
		for i: int in t:
			if bent.has(i): continue
			bent[i] = true
			v[i].y -= plan.lowered(Vector2(v[i].x, v[i].z))
		keep.append_array(PackedInt32Array(t))
	arr[Mesh.ARRAY_VERTEX] = v


## The boards of a timber quay, close to: from its edge to the street behind it, a little over the ground that was built there.
static func boards(plan: TownPlan) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(plan.pid)
	var top: Color = Harbours.TIMBER.top
	for i in plan.quay.size() - 1:
		var a: Vector2 = plan.quay[i][0]
		var b: Vector2 = plan.quay[i + 1][0]
		if a.distance_to(b) > 9.0: continue
		var na: Vector2 = plan.quay[i][1]
		var nb: Vector2 = plan.quay[i + 1][1]
		var k := maxi(1, roundi(a.distance_to(b) / 0.27))
		for j in k:
			var f0 := (j + 0.03) / k
			var f1 := (j + 0.97) / k
			var u := -0.12
			while u < plan.quay_w:                       # (boards butted end to end)
				var e := minf(u + rng.randf_range(2.2, 4.2), plan.quay_w)
				if plan.quay_w - e < 0.8: e = plan.quay_w
				var col := top * rng.randf_range(0.80, 1.12)
				col.a = 1.0
				var from := u
				while from < e - 0.01:                   # (in short lengths where the quay is bent)
					var to := minf(from + (0.8 if not plan.dips.is_empty() else 9.0), e)
					var q: Array = []
					for c: Array in [[f0, from + 0.012], [f1, from + 0.012], [f1, to - (0.012 if to == e else 0.0)], [f0, to - (0.012 if to == e else 0.0)]]:
						var w: Vector2 = a.lerp(b, c[0]) - na.lerp(nb, c[0]).normalized() * float(c[1])
						q.append(Vector3(w.x, plan.DECK + 0.045 - plan.lowered(w), w.y))
					Harbours._quad(st, q[0], q[1], q[2], q[3], col)
					from = to
				u = e
	var mi := MeshInstance3D.new()
	mi.name = "Boards"
	mi.mesh = st.commit()
	mi.material_override = Harbours.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
