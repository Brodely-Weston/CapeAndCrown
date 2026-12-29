class_name TownRoutes
extends RefCounted
## Stage 2.26: how people get about a town out of doors: by its streets. The navigation mesh knows only where one can walk, and would send everybody
## straight through yards and gardens; here every metre of ground has its cost -- streets and squares cheap, open ground between the houses dear --
## and the way found over it. It is then drawn straight as far as it stays on the street, and each keeps to a line of his own (`lane`: -1 .. 1 of the
## width there is), to the right of those he meets, so that a street full of people is not one file. Indoors, and from the door to the street, it is the
## navigation mesh as before.

const NEAR := 11.0             # metres within which one just goes there
const OPEN := 5.0              # what a metre of open ground costs, in metres of street
const GARDEN := 2.2

var walk: TownWalk
var plan: TownPlan
var grid := AStarGrid2D.new()
var room := PackedByteArray()  # metres free on every side, up to 5
var cost := PackedByteArray()  # 0 shut, 1 street, 2 garden, 3 open ground
var asked := 0
var us_grid := 0
var failed := 0
var on_street := 0.0           # metres walked in streets, and in all (tests)
var in_all := 0.0


func _init(w: TownWalk) -> void:
	walk = w
	plan = w.plan
	var nx := plan.nx
	var nz := plan.nz
	grid.region = Rect2i(0, 0, nx, nz)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	cost.resize(nx * nz)
	room.resize(nx * nz)
	var quay := not plan.quay.is_empty()
	var gardens: Array = plan.layout.squares.filter(func(s: Dictionary) -> bool: return s.paving == "garden")
	for j in nz:
		for i in nx:
			var k := j * nx + i
			if plan.mask[k] == 0 or plan.inside[k] != 0 or walk._blocked[k] != 0: continue
			if plan.streets.b_[(j * TownStreets.PX * nx + i) * TownStreets.PX * 4 + 2] > 117: continue          # (less than 0.35 m from a wall)
			if plan.canals and plan.canals.parapet(Vector2(plan.ox + i, plan.oz + j)): continue
			if plan.canals and (plan.canals.near[k] < TownCanals.KERB + 0.6 or plan.canals.bridge(Vector2(plan.ox + i, plan.oz + j)) != null): cost[k] = 1; continue          # (along a canal and over its bridges)
			cost[k] = 1 if plan.cover[k].g > 0.5 or (quay and plan.qu[k] < plan.quay_w + 2.0) else 3
			if cost[k] == 3:
				for s in gardens:
					var v: Vector2 = Vector2(plan.ox + i, plan.oz + j) - s.c
					if absf(v.dot(s.ax)) < s.h.x and absf(v.dot(s.az)) < s.h.y: cost[k] = 2
	# (nor straight up a steep bank: Stage 2.49; in Lisbon and Lagos too: 2.51)
	for k in range(nx + 1, nx * nz - nx - 1):
		if cost[k] == 0: continue
		for d: int in [1, -1, nx, -nx]: if plan.inside[k + d] != 0 and plan.h[k] - plan.h[k + d] > 1.0 and plan.h[k] > float(plan.buildings[plan.inside[k + d] - 1].y) + 0.3: cost[k] = 0; break          # (nor along a house that stands deep in the hill: the ground falls off to its wall)
		if cost[k] != 2 and cost[k] != 3: continue
		for d: int in [1, -1, nx, -nx]: if plan.inside[k + d] == 0 and absf(plan.h[k + d] - plan.h[k]) > 0.68: cost[k] = 0; break
	if plan.layout.finished():
		if not plan.streets.treads.is_empty():                # (beside a stair, not half on it: Stage 2.49)
			var on := {}
			for k in nx * nz:
				if plan.streets.tread_h[k] == -INF: continue
				var y: float = plan.streets.surface(Vector2(plan.ox + k % nx, plan.oz + k / nx))
				if y > plan.h[k] + 0.08: on[k] = y
			for k0: int in on:
				var way_ := plan.streets.flight(Vector2(plan.ox + k0 % nx, plan.oz + k0 / nx))
				for d: int in [1, -1, nx, -nx, nx + 1, nx - 1, 1 - nx, -1 - nx]:
					var k := k0 + d
					if k > 0 and k < nx * nz and not on.has(k) and absf(float(on[k0]) - plan.h[k]) > (0.20 if absi(d) == 1 or absi(d) == nx else 0.29) * (2.0 if absf(way_.dot(Vector2(k % nx - k0 % nx, k / nx - k0 / nx).normalized())) > 0.6 else 1.0): cost[k] = 0
	_let_out()
	# room to either side: two sweeps
	for k in nx * nz: room[k] = 0 if cost[k] == 0 else 5
	for j in range(1, nz - 1):
		for i in range(1, nx - 1):
			var k := j * nx + i
			room[k] = mini(room[k], mini(mini(room[k - 1], room[k - nx]), mini(room[k - nx - 1], room[k - nx + 1])) + 1)
	for j in range(nz - 2, 0, -1):
		for i in range(nx - 2, 0, -1):
			var k := j * nx + i
			room[k] = mini(room[k], mini(mini(room[k + 1], room[k + nx]), mini(room[k + nx + 1], room[k + nx - 1])) + 1)
	for k in nx * nz:
		var id := Vector2i(k % nx, k / nx)
		if cost[k] == 0: grid.set_point_solid(id)
		else:
			var c: float = [0.0, 1.0, GARDEN, OPEN][cost[k]] + (0.8 if room[k] <= 1 else 0.0)
			if c != 1.0: grid.set_point_weight_scale(id, c)


## Stage 2.49: a door in a corner that this coarse net has no way to (a passage between two houses, a gap by a wall, less than a metre and a half wide): the way out is opened, metre by metre, close by the walls.
func _let_out() -> void:
	var nx := plan.nx
	var main := PackedByteArray()
	main.resize(cost.size())
	var from: Vector2i = _open_cell(plan.market)
	if from.x < 0: return
	var flood := func(k0: int) -> void:
		var todo := PackedInt32Array([k0])
		main[k0] = 1
		while not todo.is_empty():
			var k := todo[-1]
			todo.remove_at(todo.size() - 1)
			for d: int in [1, -1, nx, -nx]:
				if k + d >= 0 and k + d < cost.size() and main[k + d] == 0 and cost[k + d] != 0: main[k + d] = 1; todo.append(k + d)
	flood.call(from.y * nx + from.x)
	for b in plan.buildings:
		var c := _open_cell(_before(b))
		if c.x < 0: c = cell(_before(b))
		var k0 := c.y * nx + c.x
		if main[k0] == 1: continue
		var by := {k0: -1}
		var todo: Array = [k0]
		var i := 0
		var found := -1
		while i < todo.size() and i < 3000:
			var k: int = todo[i]
			i += 1
			if main[k] == 1: found = k; break
			for d: int in [1, -1, nx, -nx]:
				var e := k + d
				if e < 0 or e >= cost.size() or by.has(e) or plan.mask[e] == 0 or plan.inside[e] != 0 or walk._blocked[e] != 0: continue
				if absf(plan.h[e] - plan.h[k]) > 1.0: continue
				by[e] = k
				todo.append(e)
		if found < 0: continue
		while found >= 0:
			if cost[found] == 0: cost[found] = 3
			found = by[found]
		flood.call(k0)


func cell(q: Vector2) -> Vector2i:
	return Vector2i(clampi(int(round(q.x - plan.ox)), 0, plan.nx - 1), clampi(int(round(q.y - plan.oz)), 0, plan.nz - 1))


func at(q: Vector2) -> int:
	var c := cell(q)
	return cost[c.y * plan.nx + c.x]


func _open_cell(q: Vector2) -> Vector2i:
	var c := cell(q)
	if cost[c.y * plan.nx + c.x] != 0: return c
	for r in range(1, 5):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r: continue
				var d := c + Vector2i(i, j)
				if d.x < 0 or d.y < 0 or d.x >= plan.nx or d.y >= plan.nz: continue
				if cost[d.y * plan.nx + d.x] != 0: return d
	return Vector2i(-1, -1)


## The whole way from one place to another, indoors or out.
func way(map: RID, from: Vector3, to: Vector3, lane := 0.0) -> PackedVector3Array:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var ha := plan.building_at(a)
	var hb := plan.building_at(b)
	if a.distance_to(b) < NEAR or (ha >= 0 and ha == hb): return TownWalk.way(map, from, to)
	asked += 1
	var out := PackedVector3Array()
	var p := a
	if ha >= 0:                                               # out at the door
		p = _before(plan.buildings[ha])
		out = TownWalk.way(map, from, _v3(p))
		if out.size() < 2: return TownWalk.way(map, from, to)
	else: out.append(from)
	var q := _before(plan.buildings[hb]) if hb >= 0 else b
	var line := streets(p, q, lane)
	if line.is_empty():
		failed += 1
		return TownWalk.way(map, from, to)
	for i in range(1, line.size() - 1): out.append(_v3(line[i]))
	if hb >= 0:
		out.append(_v3(q))
		var last := TownWalk.way(map, _v3(q), to)
		if last.size() < 2: return TownWalk.way(map, from, to)
		for i in range(1, last.size()): out.append(last[i])
	else: out.append(to)
	return out


func _before(b: Dictionary) -> Vector2:
	return (b.sill if b.meta.type != "palace" else b.step) + b.az * 1.1


func _v3(q: Vector2) -> Vector3:
	return Vector3(q.x, walk.ground_y(q), q.y)


## Out of doors, by the streets.
func streets(a: Vector2, b: Vector2, lane := 0.0) -> PackedVector2Array:
	var ca := _open_cell(a)
	var cb := _open_cell(b)
	if ca.x < 0 or cb.x < 0: return PackedVector2Array()
	var t0 := Time.get_ticks_usec()
	var ids := grid.get_id_path(ca, cb)
	us_grid += Time.get_ticks_usec() - t0
	if ids.is_empty(): return PackedVector2Array()
	var o := Vector2(plan.ox, plan.oz)
	# drawn straight, as far as what is walked over gets no worse
	var keep := PackedVector2Array([a])
	var i := 0
	while i < ids.size() - 1:
		var far := i + 1
		var worst := _worst(ids[i], ids[i + 1])
		var k := i + 2
		var missed := 0
		while k < mini(ids.size(), i + 48) and missed < 3:
			var c := cost[ids[k].y * plan.nx + ids[k].x]
			if c > worst and k - i > 2: break
			var w := _worst(ids[i], ids[k])
			if w > 0 and w <= maxi(worst, c): far = k; missed = 0
			else: missed += 1
			k += 1 if k - i < 6 else 4
		keep.append(Vector2(ids[far]) + o)
		i = far
	keep.append(b)
	if keep.size() < 4: return keep
	# corners rounded, and everybody on his own line
	var fine := PackedVector2Array([keep[0]])
	for k in range(1, keep.size()):
		var n := maxi(1, int(keep[k - 1].distance_to(keep[k]) / 2.5))
		for e in range(1, n + 1): fine.append(keep[k - 1].lerp(keep[k], float(e) / n))
	var raw := fine.duplicate()
	for pass_ in 2:
		var t := fine.duplicate()
		for k in range(1, fine.size() - 1):
			var m := (t[k - 1] + t[k + 1]) * 0.25 + t[k] * 0.5
			if at(m) != 0 and at(m) <= at(t[k]): fine[k] = m
	var out := PackedVector2Array([fine[0]])
	for k in range(1, fine.size() - 1):
		var d := (fine[k + 1] - fine[k - 1]).normalized()
		var right := Vector2(-d.y, d.x)
		var c := cell(fine[k])
		var free := float(room[c.y * plan.nx + c.x]) - 1.0
		var by := (0.28 + 0.72 * absf(lane)) * minf(free, 1.9) * minf(1.0, minf(k, fine.size() - 1 - k) / 3.0)
		var m := fine[k] + right * by
		out.append(m if free > 0.0 and at(m) == at(fine[k]) else fine[k])
	out.append(fine[-1])
	for k in out.size() - 1:                                  # (no corner of a house cut)
		if at(out[k].lerp(out[k + 1], 0.33)) == 0 or at(out[k].lerp(out[k + 1], 0.67)) == 0:
			out[k] = raw[k]
			out[k + 1] = raw[k + 1]
	for k in out.size() - 1:
		var l := out[k].distance_to(out[k + 1])
		in_all += l
		if at((out[k] + out[k + 1]) * 0.5) == 1: on_street += l
	return out


## The worst ground on the line between two cells, half a metre to either side of it: 0 if anything stands there.
func _worst(a: Vector2i, b: Vector2i) -> int:
	var d := Vector2(b - a)
	var n := maxi(1, int(d.length() * 1.6))
	var w := 0
	var s := d.normalized().orthogonal() * 0.45
	for k in n + 1:
		var q := Vector2(a) + d * (float(k) / n)
		for e: Vector2 in [q + s, q - s]:
			var c := cost[int(round(e.y)) * plan.nx + int(round(e.x))]
			if c == 0: return 0 if k > 0 and k < n else maxi(w, 1)
			w = maxi(w, c)
	return w
