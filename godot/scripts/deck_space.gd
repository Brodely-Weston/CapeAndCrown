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
var area := 0.0                   # clear deck, m2
var ladders: Array = []           # [x, z, z, height, height]: up or down from one level to the next
var _astar: AStarGrid2D


## guns: what stands in her gun mounts (ShipGuns; null if she has none): nobody walks where a gun is.
static func of(type_id: String, guns: ShipGuns = null, stands: Array = []) -> DeckSpace:
	if not stands.is_empty():                         # (Stage 2.63: [[place, half its size], ...]: what else stands on her deck: ShipGear.stands)
		var k := "%s %s %s" % [type_id, guns.layout() if guns != null and guns.count() > 0 else "", stands]
		if not _kept.has(k):
			var bare := of(type_id, guns)
			var g := DeckSpace.new()
			for p in ["x0", "z0", "cell", "nx", "nz", "ladders"]: g.set(p, bare.get(p))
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
			var g: DeckSpace
			# (where long guns bar a narrow deck from side to side, men squeeze round the breeches: as little of them as will do)
			for squeeze in 14:
				g = DeckSpace.new()
				for p in ["x0", "z0", "cell", "nx", "nz", "ladders"]: g.set(p, plain.get(p))
				g.grid = plain.grid.duplicate()
				g.roof = plain.roof
				for f: Array in guns.footprints():
					for j in g.nz:
						for i in g.nx:
							if g.grid[j * g.nx + i] == 0: continue
							var q: Vector2 = (f[0] as Transform2D) * g.point(Vector2i(i, j))
							if absf(q.x) < float(f[1]) + 0.1 and q.y > -0.3 and q.y < float(f[2]) + 0.1: g.grid[j * g.nx + i] = 0 if q.y < float(f[2]) + 0.1 - squeeze * 0.2 else 1
				if g._whole(): break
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
	grid.resize(nx * nz)
	roof.resize(nx * nz)
	for j in nz:
		var s: String = rows[j]
		for i in nx:
			grid[j * nx + i] = {"#": 2, ":": 2, "=": 2, "+": 1}.get(s[i], 0)
			roof[j * nx + i] = {":": 1, "=": 2}.get(s[i], 0)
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


func at(p: Vector2) -> int:
	return at_cell(cell_of(p))


## How high the deck is under someone at `p`; `flat` is the height the ship's DeckProfile gives there.
func height(p: Vector2, flat: float) -> float:
	for l: Array in ladders:
		if p.y > l[1] and p.y < l[2] and absf(p.x - l[0]) < cell * 0.7:
			return lerpf(l[3], l[4], (p.y - l[1]) / (l[2] - l[1]))
	return flat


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
				if point(Vector2i(i, j)).distance_to(o.bp) < need: shut[j * nx + i] = 1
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
				if at_cell(q) > 0 and point(q).distance_to(o.bp) < need and not _astar.is_point_solid(q) and q != cell_of(a):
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
			if marked.has(ids[k]) or along(point(ids[i]), point(ids[k]), barred) < w: break
			if w < worst: break                 # (thwarts are crossed the short way)
			far = k
		out.append(point(ids[far]))
		i = far
	if out.is_empty(): out.append(b)
	if to.distance_to(out[-1]) < 0.75:
		if out.size() > 0 and at(to) > 0: out[-1] = to
		else: out.append(to)
	return out
