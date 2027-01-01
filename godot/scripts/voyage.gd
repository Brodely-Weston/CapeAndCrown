class_name Voyage
extends RefCounted
## Stage 2.85: a fleet's next voyage, worked out a little at a time (scripts/merchants.gd: _plan_on). Where to: Merchants._choose. Then the way there over the sea roads, which for a long voyage meant
## a pause in the picture of a twentieth of a second or more: now it is cut into short pieces, done while she still lies in port, and the two searches that can't be cut are made by another processor.
## run() does the whole of it at once (behind the loading screen, or when somebody can't wait).
##
## The result is in `route`: [from, to, path, offshore], or for a voyage put into legs [from, first port of call, path to it, false, final destination, the ports of call after the first]; [] if there is no way.

var M: Node
var what := {}                    # {kind, from, reach, leg, cap, wallet, ..}; `to`: the port is settled already, with `final` and `stops`
var route: Array = []
var done := false
var fleet := {}                   # whose it is ({}: of a fleet not made yet)
var _way: Way
var _stage := 0
var _a := ""
var _b := ""
var _off := false
var _rest: Array = []


func _init(m: Node, w: Dictionary) -> void:
	M = m
	what = w


func run() -> Array:
	while not done: step(true)
	return route


## One piece of it. now: nobody else is to do any of it.
func step(now := false) -> void:
	match _stage:
		0:
			_a = what.from
			if what.has("to"): _b = what.to
			else:
				var c: Array = M._choose(what)
				if c.is_empty():
					done = true
					return
				_b = c[0]
				_off = c[1]
			_way = Way.new(M, _a, _b, _off)
			_stage = 1
		1:
			_way.step(now)
			if not _way.done: return
			var path: PackedVector2Array = _way.path
			if path.size() < 2:
				done = true
				return
			if what.has("to"):
				route = [_a, _b, path, false, what.final, what.stops] if what.get("final", "") != "" else [_a, _b, path, false]
				done = true
				return
			route = [_a, _b, path, _off]
			var leg: float = what.get("leg", INF)
			if leg < INF and M._path_len(path) > leg * 1.15:
				_stage = 2
			else: done = true
		2:
			_rest = M._plan_stops(route[2], _a, _b, what.leg)
			if _rest.is_empty():
				done = true
				return
			_way = Way.new(M, _a, _rest[0], false)
			_stage = 3
		3:
			_way.step(now)
			if not _way.done: return
			if _way.path.size() >= 2: route = [_a, _rest[0], _way.path, false, _b, _rest.slice(1)]
			done = true


## Where a corsair out of sight beats next (Merchants._patrol).
class Beat extends RefCounted:
	var fleet := {}
	var done := false
	var _leg: Leg

	func _init(m: Node, f: Dictionary, goal: Vector2) -> void:
		fleet = f
		_leg = Leg.new(m, f.ships[0].pos, goal, 0.0)

	func step(now := false) -> void:
		if not is_same(fleet.get("beat"), self):          # (something else has come up meanwhile)
			done = true
			return
		_leg.step(now)
		if not _leg.done: return
		done = true
		fleet.erase("beat")
		fleet.path = _leg.path if _leg.path.size() >= 2 else PackedVector2Array([_leg._a, _leg._b])
		fleet.seg = 1
		fleet.trail = [_leg._a]


## The way from the roads of one port to those of another (Merchants._paths keeps it).
class Way extends RefCounted:
	var M: Node
	var key := ""
	var off := false
	var path := PackedVector2Array()
	var done := false
	var _sa: Vector2
	var _sb: Vector2
	var _leg: Leg
	var _plain := PackedVector2Array()
	var _out := PackedVector2Array()
	var _to: Array = []
	var _total := 0.0

	func _init(m: Node, a: String, b: String, offshore: bool) -> void:
		M = m
		off = offshore
		key = a + (">>" if off else ">") + b
		if M._paths.has(key):
			_end(M._paths[key])
			return
		var pa := World.port_by_id(a)
		var pb := World.port_by_id(b)
		if not M.same_sea(pa, pb):                       # (Stage 1.51: across the seam -- no route, and no search for one)
			_end(path)
			return
		_sa = M.roads(pa)
		_sb = M.roads(pb)
		_leg = Leg.new(M, _sa, _sb, 0.0)

	func _end(p: PackedVector2Array) -> void:
		path = p
		M._paths[key] = p
		done = true

	func step(now := false) -> void:
		if done: return
		_leg.step(now)
		if not _leg.done: return
		if not off:
			_end(_leg.path)
			return
		if _plain.is_empty():
			# a good offing: by turning points well out from the coast (Merchants._turns), if there are any
			_plain = _leg.path
			_total = M._path_len(_plain)
			_to = M._turns(_plain, _total) if _plain.size() >= 2 else []
			if _to.is_empty():
				_end(_plain)
				return
			_to.append(_sb)
			_out = PackedVector2Array([_sa])
		else:
			if _leg.path.size() < 2:
				_end(_plain)
				return
			_out.append_array(_leg.path.slice(1))
		if _to.is_empty():
			_end(_out if M._path_len(_out) <= _total * M.MAX_OFFING_DETOUR else _plain)          # (only slightly less direct: past that it isn't worth it)
			return
		var from: Vector2 = _out[-1]
		_leg = Leg.new(M, from, _to.pop_front(), M.OFFING_WEIGHT)


## One search of the sea roads, and its straightening.
class Leg extends RefCounted:
	var M: Node
	var path := PackedVector2Array()
	var done := false
	var _a: Vector2
	var _b: Vector2
	var _offing := 0.0
	var _stage := 0
	var _start: Vector2i
	var _goal: Vector2i
	var _task := -1
	var _found: Array = []
	var _mid: Array = []
	var _at: Vector2i
	var _k := 0
	var _cells: Array = []
	var _pts := PackedVector2Array()
	var _i := 0
	var _stride := 16
	const NEAR := 14                  # cells: nearer than this the fine grid is searched at once; round a headland from farther off that took a twentieth of a second

	func _init(m: Node, a: Vector2, b: Vector2, offing: float) -> void:
		M = m
		_a = a
		_b = b
		_offing = offing

	func _seek(grid: AStarGrid2D, from: Vector2i, to: Vector2i) -> void: _found = Array(grid.get_id_path(from, to))

	## The search itself, here or by another processor: only for the two grids nobody else uses meanwhile (Merchants._grid_free).
	func _search(grid: AStarGrid2D, from: Vector2i, to: Vector2i, now: bool) -> bool:
		if _task >= 0:
			if not now and not WorkerThreadPool.is_task_completed(_task): return false
			M._grid_free()
			_task = -1
			return true
		M._grid_free()
		if now:
			_seek(grid, from, to)
			return true
		_task = WorkerThreadPool.add_task(_seek.bind(grid, from, to))
		M._grid_task = _task
		return false

	func step(now := false) -> void:
		match _stage:
			0:
				_start = M._nearest_open(M._cell_of(_a))
				_goal = M._nearest_open(M._cell_of(_b))
				M.astar_calls += 1
				var far := maxi(absi(_start.x - _goal.x), absi(_start.y - _goal.y))
				if _offing > 0.0: _stage = 4
				elif far < 300 and M._clear_line(_a, _b):          # (nothing in the way)
					path = PackedVector2Array([_a, _b])
					done = true
				elif far > NEAR and M._load_coarse_route():
					_stride = M.LONG_STRIDE if far > 240 else 5
					_stage = 1
				else:
					_cells = M._astar_native(_start, _goal, 0.0)
					_stage = 5
			1:
				var cs: Vector2i = M._coarse_open_near(_start)
				var ce: Vector2i = M._coarse_open_near(_goal)
				if cs.x < 0 or ce.x < 0:
					_whole()
					return
				if not _search(M._agc, cs, ce, now): return
				_mid = _found
				_found = []
				if _mid.is_empty():
					_whole()
					return
				_cells = [_start]
				_at = _start
				_k = _stride
				_stage = 2
			2:
				# (as Merchants._astar_long: every so many coarse cells a waypoint, joined by short fine searches; one of them at a time)
				var last := _k >= _mid.size() - 1
				var wp: Vector2i = _goal if last else M._nearest_open((_mid[_k] as Vector2i) * M._cblock + Vector2i(M._cblock / 2, M._cblock / 2))
				if wp != _at:
					var seg: Array = Array(M._ag.get_id_path(_at, wp))
					if seg.is_empty():
						_whole()
						return
					_cells.append_array(seg.slice(1))
					_at = wp
				if last: _stage = 5
				else: _k = mini(_k + _stride, _mid.size() - 1)
			4:
				if M._ag_off.is_point_solid(_start) or M._ag_off.is_point_solid(_goal):
					done = true
					return
				if not _search(M._ag_off, _start, _goal, now): return
				_cells = _found
				_found = []
				_stage = 5
			5:
				if _cells.is_empty():
					done = true
					return
				_pts = PackedVector2Array([_a])
				for c: Vector2i in _cells: _pts.append(M._cell_pos(c.x, c.y))
				_pts.append(_b)
				_pts = M._unwrap_path(_pts, _a)
				path = PackedVector2Array([_pts[0]])
				_i = 0
				_stage = 6
			6:
				_i = M._far_as_seen(_pts, _i)
				path.append(_pts[_i])
				if _i >= _pts.size() - 1: done = true

	## (the coarse grid found nothing: the fine one, all at once. Seldom.)
	func _whole() -> void:
		_cells = Array(M._ag.get_id_path(_start, _goal)) if not M._ag.is_point_solid(_start) and not M._ag.is_point_solid(_goal) else []
		_stage = 5
