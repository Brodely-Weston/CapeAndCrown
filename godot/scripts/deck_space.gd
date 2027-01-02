class_name DeckSpace
extends RefCounted
## Stage 1.80: where people can be on a ship (ship model space, x and z), from data/decks.json, which
## tools/ships/build_decks.gd measures from the models. 2 = clear deck, 1 = can be clambered over, 0 = out of bounds.
## Nobody who asks here before he moves can leave the deck.

static var _data := {}
static var _kept := {}            # ship type -> DeckSpace

var x0 := 0.0
var z0 := 0.0
var cell := 0.2
var nx := 0
var nz := 0
var grid := PackedByteArray()
var roof := PackedByteArray()     # Stage 2.14: 0 open sky, 1 too low overhead for a pike, 2 too low to stand up straight
const MARGIN := 0.24
const CLOSE := 0.10                # ... and this near to one stands whoever serves it
var close := {}                   # the cells between the two
var bumps := {}                   # Stage 2.87: cell -> how high he must step there, over the tail of a gun
var area := 0.0                   # clear deck, m2
var ladders: Array = []           # [x, z, z, height, height]: up or down from one level to the next; and, where it is a ladder that stands there (Stage 2.87), half its width, and how far the upper deck goes on past the first z
var lanes := {}                   # cell -> which of them it lies on: one man goes up at a time
var _astar: AStarGrid2D


## guns: what stands in her gun mounts (ShipGuns; null if she has none): nobody walks where a gun is.
static func of(type_id: String, guns: ShipGuns = null, stands: Array = []) -> DeckSpace:
	if not stands.is_empty():                         # (Stage 2.63: [[place, half its size], ...]: what else stands on her deck: ShipGear.stands)
		var k := "%s %s %s" % [type_id, guns.layout() if guns != null and guns.count() > 0 else "", stands]
		if not _kept.has(k):
			var bare := of(type_id, guns)
			var g := DeckSpace.new()
			for p in ["x0", "z0", "cell", "nx", "nz", "ladders", "lanes", "bumps", "close"]: g.set(p, bare.get(p))
			g.grid = bare.grid.duplicate()
			g.roof = bare.roof
			for s: Array in stands:
				for j in g.nz:
					for i in g.nx:
						var q := g.point(Vector2i(i, j)) - (s[0] as Vector2)
						if absf(q.x) < (s[1] as Vector2).x + 0.12 and absf(q.y) < (s[1] as Vector2).y + 0.12: g.grid[j * g.nx + i] = 0
			g._whole()
			g._count()
			_kept[k] = g
		return _kept[k]
	if guns != null and guns.count() > 0:
		var key := type_id + guns.layout()
		if not _kept.has(key):
			while _kept.size() > 60: _kept.erase(_kept.keys()[0])                    # (Stage 2.24: not every arrangement of guns ever met with)
			var plain := of(type_id)
			var g := DeckSpace.new()
			for p in ["x0", "z0", "cell", "nx", "nz", "ladders", "lanes"]: g.set(p, plain.get(p))
			g.grid = plain.grid.duplicate()
			g.roof = plain.roof
			# (Stage 2.87) Nobody comes nearer to a gun than half his own breadth. Where long guns bar a narrow deck from side to side there is one way past them, the easiest there is:
			# between two breeches, or over the tail of a carriage. (As much had been cut off every gun in the ship as it took, and men walked through them from one end of her to the other.)
			var cost := PackedFloat32Array()
			cost.resize(g.grid.size())
			var shut := {}
			for f: Array in guns.footprints():
				for j in g.nz:
					for i in g.nx:
						var n := j * g.nx + i
						if plain.grid[n] == 0 or g.lanes.has(Vector2i(i, j)): continue
						var q: Vector2 = (f[0] as Transform2D) * g.point(Vector2i(i, j))
						var deep := minf(float(f[1]) + MARGIN - absf(q.x), float(f[2]) + MARGIN - q.y)
						if deep <= 0.0 or q.y < -0.3: continue
						g.grid[n] = 0
						cost[n] = maxf(cost[n], deep)
						if deep <= MARGIN - CLOSE and not shut.has(n): g.close[Vector2i(i, j)] = true
						elif deep > MARGIN - CLOSE:
							shut[n] = true
							g.close.erase(Vector2i(i, j))
						if deep > MARGIN + 0.02: g.bumps[Vector2i(i, j)] = maxf(float(g.bumps.get(Vector2i(i, j), 0.0)), float(f[3]))
			g._bridge(cost)
			g._count()
			_kept[key] = g
		return _kept[key]
	if _kept.has(type_id): return _kept[type_id]
	if _data.is_empty():
		var t: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/decks.json"))
		if t is Dictionary: _data = t
	var d := DeckSpace.new()
	if _data.has(type_id): d._from_rows(_data[type_id])
	else: d._from_shape(World.ships.get(type_id, {}))
	_kept[type_id] = d
	return d


func _from_rows(e: Dictionary) -> void:
	var rows: Array = e.rows
	x0 = e.x0
	z0 = e.z0
	cell = e.cell
	ladders = e.get("ladders", [])
	nz = rows.size()
	nx = String(rows[0]).length()
	for k in ladders.size():
		var l: Array = ladders[k]
		if l.size() < 7: continue
		for j in range(int(floor((float(l[1]) - z0) / cell)), int(ceil((float(l[2]) - z0) / cell)) + 1): lanes[Vector2i(roundi((float(l[0]) - x0) / cell), j)] = k
	grid.resize(nx * nz)
	roof.resize(nx * nz)
	for j in nz:
		var s: String = rows[j]
		for i in nx:
			grid[j * nx + i] = {"#": 2, ":": 2, "=": 2, "+": 1}.get(s[i], 0)
			roof[j * nx + i] = {":": 1, "=": 2}.get(s[i], 0)
	for c: Vector2i in lanes.keys():                  # (with what leads to it between the rails, where two can't pass either)
		for d: int in [-1, 1]:
			var q := c + Vector2i(0, d)
			while not lanes.has(q) and at_cell(q) > 0 and at_cell(q + Vector2i(1, 0)) == 0 and at_cell(q - Vector2i(1, 0)) == 0:
				lanes[q] = lanes[c]
				q.y += d
	_count()


## A ship nobody has measured yet: an oval well inside her sides.
func _from_shape(st: Dictionary) -> void:
	var hb := float(st.get("beam", 5.0)) * 0.36
	var hl := float(st.get("length", 18.0)) * 0.4
	nx = int(hb / cell) * 2 + 1
	nz = int(hl / cell) * 2 + 1
	x0 = -(nx - 1) * 0.5 * cell
	z0 = -(nz - 1) * 0.5 * cell
	grid.resize(nx * nz)
	for j in nz:
		var w := hb * sqrt(maxf(0.0, 1.0 - pow((z0 + j * cell) / hl, 4.0)))
		for i in nx: grid[j * nx + i] = 2 if absf(x0 + i * cell) <= w else 0
	_count()


## Bits of deck cut off from the rest by the guns are no use to anybody: only the largest whole stays. False if that loses more than a corner.
func _whole() -> bool:
	var all := grid.size() - grid.count(0)
	var best: Array = []
	var seen := {}
	for j in nz:
		for i in nx:
			var c := Vector2i(i, j)
			if seen.has(c) or at_cell(c) == 0: continue
			var list: Array = [c]
			seen[c] = true
			var k := 0
			while k < list.size():
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = list[k] + d
					if at_cell(q) > 0 and not seen.has(q):
						seen[q] = true
						list.append(q)
				k += 1
			if list.size() > best.size():
				for c2: Vector2i in best: grid[c2.y * nx + c2.x] = 0
				best = list
			else:
				for c2: Vector2i in list: grid[c2.y * nx + c2.x] = 0
	return best.size() >= all - 14


## Join what the guns have cut apart, by the easiest way there is from each piece of deck to the largest. cost: how deep in a gun's room each barred cell lies.
func _bridge(cost: PackedFloat32Array) -> void:
	var part := PackedInt32Array()
	part.resize(grid.size())
	var size: Array = [0]
	for n in grid.size():
		if grid[n] == 0 or part[n] != 0: continue
		var id := size.size()
		var list := PackedInt32Array([n])
		part[n] = id
		var k := 0
		while k < list.size():
			for o: int in _beside(list[k]):
				if grid[o] > 0 and part[o] == 0:
					part[o] = id
					list.append(o)
			k += 1
		size.append(list.size())
	var main := size.find(size.max())
	var used := {}
	for turn in size.size():
		# from the whole of what hangs together already, outward, till another piece worth having is come to
		var at := PackedFloat32Array()
		at.resize(grid.size())
		at.fill(INF)
		var back := PackedInt32Array()
		back.resize(grid.size())
		var todo: Array = []                         # [how hard, cell], the easiest last
		for n in grid.size():
			if part[n] == main:
				at[n] = 0.0
				back[n] = -1
				for o: int in _beside(n):
					if part[o] != main and (cost[o] > 0.0 or part[o] > 0):
						todo.append([0.0, n])
						break
		var found := -1
		while not todo.is_empty():
			var e: Array = todo.pop_back()
			var n: int = e[1]
			if float(e[0]) > at[n] + 0.001: continue
			if part[n] > 0 and part[n] != main and int(size[part[n]]) >= 10:
				found = n
				break
			for o: int in _beside(n):
				if part[o] == 0 and cost[o] <= 0.0: continue
				var c: float = at[n] + (0.2 if part[o] > 0 else 1.0 + 6.0 * cost[o] * cost[o] + 3.0 * float(bumps.get(Vector2i(o % nx, o / nx), 0.0)))
				if c < at[o] - 0.0001:
					at[o] = c
					back[o] = n
					var put := [c, o]
					todo.insert(todo.bsearch_custom(put, func(p: Array, q: Array) -> bool: return p[0] > q[0]), put)
		if found < 0: break
		var n := found
		while n >= 0:
			if part[n] == 0:
				grid[n] = 1
				part[n] = main
				used[Vector2i(n % nx, n / nx)] = true
			n = back[n]
		var won: int = part[found]
		for k in part.size(): if part[k] == won: part[k] = main
	for n in grid.size(): if grid[n] > 0 and part[n] != main: grid[n] = 0
	for c: Vector2i in bumps.keys(): if not used.has(c): bumps.erase(c)


func _beside(n: int) -> Array:
	var out: Array = []
	var i := n % nx
	if i > 0: out.append(n - 1)
	if i < nx - 1: out.append(n + 1)
	if n >= nx: out.append(n - nx)
	if n < grid.size() - nx: out.append(n + nx)
	return out


func _count() -> void:
	area = grid.count(2) * cell * cell


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(roundi((p.x - x0) / cell), roundi((p.y - z0) / cell))


func point(c: Vector2i) -> Vector2:
	return Vector2(x0 + c.x * cell, z0 + c.y * cell)


func at_cell(c: Vector2i) -> int:
	return grid[c.y * nx + c.x] if c.x >= 0 and c.y >= 0 and c.x < nx and c.y < nz else 0


## What is over him there (see roof).
func over(p: Vector2) -> int:
	var c := cell_of(p)
	return roof[c.y * nx + c.x] if c.x >= 0 and c.y >= 0 and c.x < nx and c.y < nz and not roof.is_empty() else 0


## Can one stand there who has to do with a gun?
func serves(p: Vector2) -> bool: return at(p) > 0 or close.has(cell_of(p))


func at(p: Vector2) -> int:
	return at_cell(cell_of(p))


## How high the deck is under someone at `p`; `flat` is the height the ship's DeckProfile gives there.
func height(p: Vector2, flat: float) -> float:
	for l: Array in ladders:
		if p.y > l[1] and p.y < l[2] and absf(p.x - l[0]) < (cell * 0.7 if l.size() < 7 else float(l[5])): return on_flight(l, p.y)
	return flat + float(bumps.get(cell_of(p), 0.0)) if not bumps.is_empty() else flat


## The height of a ladder there.
static func on_flight(l: Array, z: float) -> float:
	var u := (z - float(l[1])) / (float(l[2]) - float(l[1]))
	if l.size() >= 7:                                 # (the planks of the upper deck go on a little way before the first tread)
		var k := float(l[6]) / (float(l[2]) - float(l[1]))
		u = clampf((u - k) / (1.0 - k), 0.0, 1.0) if float(l[3]) > float(l[4]) else clampf(u / (1.0 - k), 0.0, 1.0)
	return lerpf(l[3], l[4], u)


## Is it a ladder to be climbed, or only a step or two?
func steep(k: int) -> bool: return absf(float(ladders[k][3]) - float(ladders[k][4])) > 0.9


## On a ladder, or just where people come off it: no place to stand and work.
func by_ladder(p: Vector2) -> bool:
	for l: Array in ladders:
		if l.size() >= 7 and absf(p.x - float(l[0])) < 0.6 and p.y > float(l[1]) - 1.0 and p.y < float(l[2]) + 1.0: return true
	return false


## The ladder he is on there: its number, or -1.
func lane(p: Vector2) -> int: return lanes.get(cell_of(p), -1)


## The nearest place to `p` that is at least `want`, or `p` itself if it will do.
func nearest(p: Vector2, want := 1, reach := 3.0) -> Vector2:
	if at(p) >= want: return p
	var c := cell_of(p)
	var best := Vector2.INF
	var bd := INF
	for k in range(1, int(reach / cell) + 1):
		if bd < (k - 1) * cell: break
		for i in range(-k, k + 1):
			for q: Vector2i in [c + Vector2i(i, -k), c + Vector2i(i, k), c + Vector2i(-k, i), c + Vector2i(k, i)]:
				if at_cell(q) < want: continue
				var d := point(q).distance_to(p)
				if d < bd:
					bd = d
					best = point(q)
	return best if bd < INF else p


## The worst ground on the straight line between two points.
func along(a: Vector2, b: Vector2, barred := {}) -> int:
	var n := maxi(1, int(ceil(a.distance_to(b) / (cell * 0.5))))
	var w := 2
	for k in n + 1:
		var c := cell_of(a.lerp(b, float(k) / n))
		w = mini(w, 0 if barred.has(c) else at_cell(c))
	return w


## The first step off a ladder: whoever stands by it draws his elbow in. (The great ship's helmsman, at the foot of the ladder to her poop, had nobody up or down it.)
func _landing(c: Vector2i) -> bool:
	for d: int in [-1, 1]:
		for s: int in [-1, 0, 1]: if lanes.has(c + Vector2i(s, d)): return true
	return lanes.has(c)


## A way from one place on deck to another, round everything that stands on it; empty if there is none. `people` are
## bodies (see BodySpace) to keep out of the way of, if another way will serve; `fixed` are ones who can't be passed through
## and won't move (rowers, the helmsman).
## (Stage 2.20) Every cell that can be come to from any of these places, with those people in the way who do not move: worked out once, where way() would be asked over and over.
func within_reach(from: Array, fixed: Array = []) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(nx * nz)
	var shut := PackedByteArray()
	shut.resize(nx * nz)
	for o: Dictionary in fixed:
		var need := float(o.br) + BodySpace.R - 0.03
		var c := cell_of(o.bp)
		for j in range(maxi(0, c.y - 3), mini(nz, c.y + 4)):
			for i in range(maxi(0, c.x - 3), mini(nx, c.x + 4)):
				if point(Vector2i(i, j)).distance_to(o.bp) < need and not _landing(Vector2i(i, j)): shut[j * nx + i] = 1
	var todo: Array[Vector2i] = []
	for p: Vector2 in from:
		var c := cell_of(nearest(p))
		if at_cell(c) > 0 and out[c.y * nx + c.x] == 0:
			out[c.y * nx + c.x] = 1
			todo.append(c)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q := c + d
			if at_cell(q) == 0: continue
			var k := q.y * nx + q.x
			if out[k] == 1 or shut[k] == 1: continue
			out[k] = 1
			todo.append(q)
	return out


func way(from: Vector2, to: Vector2, people: Array = [], fixed: Array = []) -> Array:
	if _astar == null:
		_astar = AStarGrid2D.new()
		_astar.region = Rect2i(0, 0, nx, nz)
		_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_astar.update()
		for j in nz:
			for i in nx:
				var c := Vector2i(i, j)
				var g := at_cell(c)
				_astar.set_point_solid(c, g == 0)
				if g == 1: _astar.set_point_weight_scale(c, 4.0)
	var a := nearest(from)
	var b := nearest(to)
	if at(a) == 0 or at(b) == 0: return []
	var shut: Array = []
	for o: Dictionary in fixed:
		var need := float(o.br) + BodySpace.R - 0.03
		var c := cell_of(o.bp)
		for j in range(-3, 4):
			for i in range(-3, 4):
				var q := c + Vector2i(i, j)
				if at_cell(q) > 0 and point(q).distance_to(o.bp) < need and not _landing(q) and not _astar.is_point_solid(q) and q != cell_of(a):
					_astar.set_point_solid(q, true)
					shut.append(q)
	var marked := {}
	for o: Dictionary in people:
		var c := cell_of(o.bp)
		for j in range(-2, 3):
			for i in range(-2, 3):
				var q := c + Vector2i(i, j)
				if at_cell(q) == 0 or marked.has(q) or i * i + j * j > 6: continue
				marked[q] = _astar.get_point_weight_scale(q)
				_astar.set_point_weight_scale(q, marked[q] + 12.0)
	var ids := _astar.get_id_path(cell_of(a), cell_of(b))
	var barred := {}
	for q: Vector2i in shut:
		_astar.set_point_solid(q, false)
		barred[q] = true
	for q: Vector2i in marked: _astar.set_point_weight_scale(q, marked[q])
	if ids.is_empty(): return []
	# straighten it: from each corner go on to the furthest cell in a straight line over ground no worse
	var out: Array = []
	var i := 0
	while i < ids.size() - 1:
		var far := i + 1
		var worst := mini(at_cell(ids[i]), at_cell(ids[i + 1]))
		var w := worst
		for k in range(i + 2, mini(ids.size(), i + 60)):
			w = mini(w, at_cell(ids[k]))
			if lanes.get(ids[k], -1) != lanes.get(ids[k - 1], -1) or lanes.has(ids[k]) != lanes.has(ids[i]): break          # (Stage 2.87: a ladder is come to squarely, from its foot or its head)
			if marked.has(ids[k]) or along(point(ids[i]), point(ids[k]), barred) < w: break
			if w < worst: break                 # (thwarts are crossed the short way)
			far = k
		var on: int = lanes.get(ids[far], -1)
		out.append(point(ids[far]) if on < 0 else Vector2(float(ladders[on][0]), point(ids[far]).y))          # (... and gone up by the middle)
		i = far
	if out.is_empty(): out.append(b)
	if to.distance_to(out[-1]) < 0.75:
		if out.size() > 0 and at(to) > 0: out[-1] = to
		else: out.append(to)
	return out
