extends Node
## Merchant fleets (autoload "Merchants"). A first, simple pass at shipping in the region: fleets of one to five
## merchantmen that sail between ports with goods to sell and ports that want them, wait in port a while, then
## sail on. They are simulated everywhere, all the time (also while the player is ashore); the sea scene draws
## the ones near the camera (scripts/npc_ships.gd). Nothing here touches prices or stock yet — the routes only
## read what each port sells and wants (data/ports.json), to send the right kind of fleet the right way.
##
## Fleet kinds and how common they are follow the trade of c. 1500: bulk staples — fish, salt, wine, oil, grain,
## wool, iron — fill most hulls in small coasters and caravels; sugar from the islands and the great carracks
## between the capitals are rarer. The largest fleets are five naus, the biggest cargo hull.

const FLEET_COUNT := 16
const CELL := 40.0                 # sea routing grid (m)
const ARRIVE := 30.0

const KINDS := {
	"coastal":  {"name": "Coastal trader", "weight": 30, "ships": ["barca", "barca", "lightCaravel", "barinel"], "size": [1, 1],
		"goods": ["fish", "salt", "wine", "oil"], "dist": [150.0, 1800.0]},
	"caravels": {"name": "Caravel convoy", "weight": 20, "ships": ["lightCaravel", "lightCaravel", "caravelaRedonda"], "size": [2, 3],
		"goods": ["wine", "oil", "cloth", "wool", "leather"], "dist": [400.0, 3600.0]},
	"barinels": {"name": "Salt and grain coasters", "weight": 14, "ships": ["barinel"], "size": [1, 2],
		"goods": ["salt", "wheat", "fish"], "dist": [150.0, 2600.0]},
	"grain":    {"name": "Grain fleet", "weight": 12, "ships": ["caravelaRedonda", "nau", "nau"], "size": [2, 4],
		"goods": ["wheat"], "dist": [600.0, 5000.0]},
	"biscay":   {"name": "Biscay wool and iron fleet", "weight": 8, "ships": ["nau", "barinel", "caravelaRedonda"], "size": [1, 3],
		"goods": ["iron", "wool"], "dist": [500.0, 6000.0]},
	"sugar":    {"name": "Sugar convoy", "weight": 8, "ships": ["caravelaRedonda", "nau"], "size": [2, 4],
		"goods": ["sugar", "orchil"], "dist": [500.0, 7000.0]},
	"carracks": {"name": "Carrack fleet", "weight": 8, "ships": ["nau"], "size": [3, 5],
		"goods": ["pepper", "cloth", "silk", "coral", "sugar"], "dist": [800.0, 7000.0], "capitals": true},
}
const NATION_ADJ := {"Portugal": "Portuguese", "Castile": "Castilian", "Aragon": "Aragonese", "Morocco": "Moroccan", "Tlemcen": "Zayyanid"}

var fleets: Array = []
var _grid := PackedByteArray()     # 1 = open water
var _gw := 0
var _gh := 0
var _paths := {}                   # "a>b" -> PackedVector2Array
var _rng := RandomNumberGenerator.new()
var _next_id := 0
var ready_done := false
var arrivals := 0


func _ready() -> void:
	_rng.randomize()
	_build_grid()
	for i in FLEET_COUNT:
		var f := _new_fleet()
		if f.is_empty():
			continue
		# the world starts busy: fleets part-way along their routes, some in port
		if _rng.randf() < 0.3:
			_enter_port(f)
			f.wait = _rng.randf_range(10.0, 200.0)
		else:
			var path: PackedVector2Array = f.path
			var k := _rng.randi_range(1, maxi(1, path.size() - 2))
			f.seg = k
			f.pos = path[k - 1].lerp(path[k], _rng.randf())
			f.heading = _heading_to(f.pos, path[k])
			f.trail = [f.pos]
		fleets.append(f)
	ready_done = true


func _process(delta: float) -> void:
	for f in fleets:
		if f.state == "port":
			f.wait -= delta
			if f.wait <= 0.0:
				_depart(f)
		else:
			_sail(f, delta)


# ------------------------------------------------------------------ fleets
func _pick_kind() -> String:
	var total := 0
	for k in KINDS: total += int(KINDS[k].weight)
	var r := _rng.randi_range(1, total)
	for k in KINDS:
		r -= int(KINDS[k].weight)
		if r <= 0: return k
	return "coastal"


func _new_fleet() -> Dictionary:
	for attempt in 12:
		var kind := _pick_kind()
		var K: Dictionary = KINDS[kind]
		var route := _pick_route(kind, "")
		if route.is_empty():
			continue
		var n := _rng.randi_range(int(K.size[0]), int(K.size[1]))
		var types: Array = []
		for i in n:
			types.append(K.ships[_rng.randi() % K.ships.size()])
		# the biggest hull leads
		types.sort_custom(func(a: String, b: String) -> bool: return float(World.ships[a].tons) > float(World.ships[b].tons))
		var origin := World.port_by_id(route[0])
		var f := {"id": _next_id, "kind": kind, "types": types, "nation": origin.nation, "from": route[0], "to": route[1],
			"path": route[2], "seg": 1, "pos": (route[2] as PackedVector2Array)[0], "heading": 0.0, "speed": 0.0,
			"state": "sail", "wait": 0.0, "trail": [], "anchor": []}
		_next_id += 1
		f.heading = _heading_to(f.pos, (f.path as PackedVector2Array)[mini(1, f.path.size() - 1)])
		f.trail = [f.pos]
		return f
	return {}


## Choose a pair of ports for a fleet kind: the origin sells the kind's goods, the destination wants what the origin
## sells (data/ports.json "demand"), within the kind's range. From = "" picks any origin.
func _pick_route(kind: String, from: String) -> Array:
	var K: Dictionary = KINDS[kind]
	var goods: Array = K.goods
	var cands: Array = []
	var total := 0.0
	for a in World.ports:
		if from != "" and a.id != from: continue
		if K.get("capitals", false) and a.get("kind", "") != "capital": continue
		var sells: Array = a.sells
		var focus := 0
		for g in sells:
			if g in goods: focus += 1
		if focus == 0 and from == "": continue
		for b in World.ports:
			if b.id == a.id: continue
			if K.get("capitals", false) and b.get("kind", "") != "capital": continue
			var d := Vector2(a.dock[0], a.dock[1]).distance_to(Vector2(b.dock[0], b.dock[1]))
			if d < float(K.dist[0]) or d > float(K.dist[1]): continue
			var demand: Dictionary = b.demand
			var w := 0.05
			for g in sells:
				w += maxf(0.0, float(demand.get(g, 1.0)) - 1.0) * (2.0 if g in goods else 0.6)
			if b.get("kind", "") == "village": w *= 0.4
			if b.get("kind", "") == "capital": w *= 1.4
			cands.append([a.id, b.id, w])
			total += w
	if cands.is_empty():
		return []
	var r := _rng.randf() * total
	for c in cands:
		r -= float(c[2])
		if r <= 0.0:
			var path := route_path(c[0], c[1])
			if path.size() >= 2:
				return [c[0], c[1], path]
	return []


func _sail(f: Dictionary, delta: float) -> void:
	var path: PackedVector2Array = f.path
	if f.seg >= path.size():
		_enter_port(f)
		return
	var target: Vector2 = path[f.seg]
	var pos: Vector2 = f.pos
	if pos.distance_to(target) < ARRIVE:
		f.seg += 1
		if f.seg >= path.size():
			_enter_port(f)
		return
	# steer toward the next waypoint
	var want := _heading_to(pos, target)
	var turn_rate := 0.22 / (1.0 + float(World.ships[f.types[0]].tons) / 300.0)
	f.heading = rotate_toward(float(f.heading), want, turn_rate * delta)
	# speed: the slowest ship's, set by the wind (beating to windward is slow, never a stop: they tack)
	var w := World.wind_at(pos.x, pos.y)
	var rel := angle_difference(w.x, float(f.heading))
	var vmax := 99.0
	for t in f.types:
		var st: Dictionary = World.ships[t]
		var eff := maxf(0.32, Ship.sail_efficiency(st.rig, rel))
		vmax = minf(vmax, float(st.speed) * eff * w.y * 0.82)
	var near_end: bool = path.size() - int(f.seg) <= 1 and pos.distance_to(target) < 160.0
	if near_end:
		vmax *= 0.5                     # shorten sail coming into the roads
	f.speed = lerpf(float(f.speed), vmax, 1.0 - exp(-0.15 * delta))
	var fwd := Vector2(-sin(f.heading), -cos(f.heading))
	var nxt := pos + fwd * float(f.speed) * delta
	if World.height_at(nxt.x, nxt.y) > -1.5 and pos.distance_to(target) > ARRIVE:
		# shoal water ahead: come round toward the waypoint before going on
		f.heading = rotate_toward(float(f.heading), want, turn_rate * delta * 3.0)
		f.speed = float(f.speed) * 0.9
		return
	f.pos = nxt
	# breadcrumb trail so the ships astern follow the leader's track
	var trail: Array = f.trail
	if trail.is_empty() or (trail[0] as Vector2).distance_to(f.pos) > 4.0:
		trail.push_front(f.pos)
		if trail.size() > 90:
			trail.resize(90)


func _enter_port(f: Dictionary) -> void:
	arrivals += 1
	var p := World.port_by_id(f.to)
	f.state = "port"
	f.speed = 0.0
	f.wait = _rng.randf_range(90.0, 260.0)
	# take the next free berths in the roads, after the fleets already lying there
	var taken := 0
	for o in fleets:
		if o != f and o.state == "port" and o.to == f.to:
			taken += (o.types as Array).size()
	f.anchor = anchorage(p, (f.types as Array).size(), taken)
	# riding to their anchors, bows to seaward, side by side in the rows
	var out_dir := (Vector2(p.dock[0], p.dock[1]) - Vector2(p.town[0], p.town[1])).normalized()
	f.heading = atan2(-out_dir.x, -out_dir.y)
	if not (f.anchor as Array).is_empty():
		f.pos = f.anchor[0]
	f.trail = [f.pos]


func _depart(f: Dictionary) -> void:
	var from: String = f.to
	var route := _pick_route(f.kind, from)
	if route.is_empty():
		# nothing this kind of fleet wants to carry from here: take any trade route out
		for k in KINDS:
			route = _pick_route(k, from)
			if not route.is_empty(): break
	if route.is_empty():
		f.wait = 60.0
		return
	f.from = route[0]
	f.to = route[1]
	f.path = route[2]
	f.seg = 1
	f.state = "sail"
	f.pos = (route[2] as PackedVector2Array)[0]
	f.heading = _heading_to(f.pos, (f.path as PackedVector2Array)[1])
	f.trail = [f.pos]


## Where a fleet lies at anchor off a port: in the roads beyond the pier head, in rows either side of the
## approach; `first` skips the berths other fleets already hold.
func anchorage(p: Dictionary, count: int, first: int) -> Array:
	var town := Vector2(p.town[0], p.town[1])
	var dock := Vector2(p.dock[0], p.dock[1])
	var out := (dock - town).normalized()
	var side := Vector2(-out.y, out.x)
	var spots: Array = []
	for k in range(first, first + count):
		var row := k / 8
		var col := k % 8
		var sgn := 1.0 if col % 2 == 0 else -1.0
		var c := dock + out * (62.0 + row * 36.0) + side * sgn * (36.0 + float(col / 2) * 27.0)
		for push in 20:
			if not World.hull_blocked(c, atan2(-out.x, -out.y), 32.0, 9.0): break
			c += out * 12.0
		spots.append(c)
	return spots


## Positions and headings of every ship of a fleet: the leader, then the others in line astern along its track.
func ship_poses(f: Dictionary) -> Array:
	var poses: Array = []
	var types: Array = f.types
	if f.state == "port":
		var anchor: Array = f.anchor
		for i in types.size():
			var c: Vector2 = anchor[i] if i < anchor.size() else f.pos
			poses.append([c, float(f.heading)])
		return poses
	# followers sit at an exact distance back along the leader's track; past the end of the track (just out of
	# port) the line continues straight back the way the track was heading
	var trail: Array = [f.pos] + (f.trail as Array)
	poses.append([f.pos, float(f.heading)])
	var spacing := 0.0
	for i in range(1, types.size()):
		spacing += float(World.ships[types[i - 1]].length) * 0.5 + float(World.ships[types[i]].length) * 0.5 + 14.0
		var left := spacing
		var placed := false
		for k in range(1, trail.size()):
			var a: Vector2 = trail[k - 1]
			var b: Vector2 = trail[k]
			var seg := a.distance_to(b)
			if seg < 0.01: continue
			if left <= seg:
				var p := a.lerp(b, left / seg)
				poses.append([p, _heading_to(b, a)])
				placed = true
				break
			left -= seg
		if not placed:
			var end: Vector2 = trail[-1]
			var dir := Vector2(sin(f.heading), cos(f.heading))      # astern of the leader's heading
			if trail.size() >= 2 and (trail[-2] as Vector2).distance_to(end) > 0.5:
				dir = (end - (trail[-2] as Vector2)).normalized()
			var p2 := end + dir * left
			poses.append([p2, _heading_to(p2, end)])
	return poses


func describe(f: Dictionary) -> String:
	var types: Array = f.types
	var counts := {}
	for t in types: counts[t] = counts.get(t, 0) + 1
	var parts: Array = []
	for t in counts:
		var nm: String = World.ships[t].name
		parts.append(("%d %ss" % [counts[t], nm]) if counts[t] > 1 else nm)
	var dest := World.port_by_id(f.to)
	var where := ("bound for %s" % dest.name) if f.state == "sail" else ("at anchor off %s" % dest.name)
	return "%s · %s\n%s · %s" % [KINDS[f.kind].name, NATION_ADJ.get(f.nation, f.nation), ", ".join(parts), where]


## Developer tool: a fleet of the given kind leaving a port now, n ships long (for screenshots and tests).
func debug_fleet_from(port_id: String, kind: String, n := 0) -> Dictionary:
	var route := _pick_route(kind, port_id)
	if route.is_empty():
		return {}
	var K: Dictionary = KINDS[kind]
	var types: Array = []
	for i in (n if n > 0 else int(K.size[1])):
		types.append(K.ships[i % K.ships.size()])
	types.sort_custom(func(a: String, b: String) -> bool: return float(World.ships[a].tons) > float(World.ships[b].tons))
	var f := {"id": _next_id, "kind": kind, "types": types, "nation": World.port_by_id(port_id).nation, "from": route[0], "to": route[1],
		"path": route[2], "seg": 1, "pos": (route[2] as PackedVector2Array)[0], "heading": 0.0, "speed": 0.0,
		"state": "sail", "wait": 0.0, "trail": [], "anchor": []}
	_next_id += 1
	f.heading = _heading_to(f.pos, (f.path as PackedVector2Array)[1])
	f.trail = [f.pos]
	fleets.append(f)
	return f


static func _heading_to(a: Vector2, b: Vector2) -> float:
	var d := b - a
	return atan2(-d.x, -d.y)


# ------------------------------------------------------------------ sea routes
func _build_grid() -> void:
	var r := World.terrain_rect()
	_gw = int(r.z / CELL)
	_gh = int(r.w / CELL)
	_grid.resize(_gw * _gh)
	for j in _gh:
		for i in _gw:
			var c := _cell_pos(i, j)
			var open := 1
			for o: Vector2 in [Vector2.ZERO, Vector2(11, 0), Vector2(-11, 0), Vector2(0, 11), Vector2(0, -11)]:
				if World.height_at(c.x + o.x, c.y + o.y) > -1.6:
					open = 0
					break
			_grid[j * _gw + i] = open


func _cell_pos(i: int, j: int) -> Vector2:
	return Vector2(World.x0 + (i + 0.5) * CELL, World.z0 + (j + 0.5) * CELL)


func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int((p.x - World.x0) / CELL), 0, _gw - 1), clampi(int((p.y - World.z0) / CELL), 0, _gh - 1))


func _nearest_open(c: Vector2i) -> Vector2i:
	if _grid[c.y * _gw + c.x] == 1:
		return c
	for r in range(1, 12):
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				if absi(di) != r and absi(dj) != r: continue
				var q := Vector2i(c.x + di, c.y + dj)
				if q.x < 0 or q.y < 0 or q.x >= _gw or q.y >= _gh: continue
				if _grid[q.y * _gw + q.x] == 1: return q
	return c


## A sea route between two ports' roads: A* over the routing grid, then pulled taut where the water is clear.
func route_path(a_id: String, b_id: String) -> PackedVector2Array:
	var key := a_id + ">" + b_id
	if _paths.has(key):
		return _paths[key]
	var a := World.port_by_id(a_id)
	var b := World.port_by_id(b_id)
	var sa: Vector2 = anchorage(a, 1, 0)[0]
	var sb: Vector2 = anchorage(b, 1, 0)[0]
	var start := _nearest_open(_cell_of(sa))
	var goal := _nearest_open(_cell_of(sb))
	var cells := _astar(start, goal)
	var pts := PackedVector2Array()
	if cells.is_empty():
		_paths[key] = pts
		return pts
	pts.append(sa)
	for c in cells:
		pts.append(_cell_pos(c.x, c.y))
	pts.append(sb)
	pts = _smooth(pts)
	_paths[key] = pts
	return pts


func _astar(start: Vector2i, goal: Vector2i) -> Array:
	var n := _gw * _gh
	var g := PackedFloat32Array()
	g.resize(n)
	g.fill(1e20)
	var came := PackedInt32Array()
	came.resize(n)
	came.fill(-1)
	var closed := PackedByteArray()
	closed.resize(n)
	var si := start.y * _gw + start.x
	var gi := goal.y * _gw + goal.x
	g[si] = 0.0
	var heap: Array = [[_h(start, goal), si]]
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
	while not heap.is_empty():
		var top: Array = _heap_pop(heap)
		var ci: int = top[1]
		if ci == gi:
			break
		if closed[ci] == 1: continue
		closed[ci] = 1
		var cx := ci % _gw
		var cy := ci / _gw
		for d: Vector2i in dirs:
			var nx := cx + d.x
			var ny := cy + d.y
			if nx < 0 or ny < 0 or nx >= _gw or ny >= _gh: continue
			var ni := ny * _gw + nx
			if _grid[ni] == 0 or closed[ni] == 1: continue
			if d.x != 0 and d.y != 0 and (_grid[cy * _gw + nx] == 0 or _grid[ny * _gw + cx] == 0): continue
			var ng := g[ci] + (1.4142 if d.x != 0 and d.y != 0 else 1.0)
			if ng < g[ni]:
				g[ni] = ng
				came[ni] = ci
				_heap_push(heap, [ng + _h(Vector2i(nx, ny), goal), ni])
	if came[gi] == -1 and gi != si:
		return []
	var out: Array = []
	var c := gi
	while c != -1:
		out.push_front(Vector2i(c % _gw, c / _gw))
		c = came[c]
	return out


func _h(a: Vector2i, b: Vector2i) -> float:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	return float(maxi(dx, dy)) + 0.4142 * float(mini(dx, dy))


func _heap_push(h: Array, item: Array) -> void:
	h.append(item)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if float(h[p][0]) <= float(item[0]): break
		h[i] = h[p]
		i = p
	h[i] = item


func _heap_pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	if h.is_empty():
		return top
	var i := 0
	var n := h.size()
	while true:
		var l := i * 2 + 1
		if l >= n: break
		var r := l + 1
		var m := l if r >= n or float(h[l][0]) <= float(h[r][0]) else r
		if float(h[m][0]) >= float(last[0]): break
		h[i] = h[m]
		i = m
	h[i] = last
	return top


func _clear_line(a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	var steps := int(d / 12.0) + 1
	var perp := (b - a).normalized().orthogonal() * 15.0
	for k in steps + 1:
		var p := a.lerp(b, float(k) / steps)
		if World.height_at(p.x, p.y) > -1.8 or World.height_at(p.x + perp.x, p.y + perp.y) > -1.4 or World.height_at(p.x - perp.x, p.y - perp.y) > -1.4:
			return false
	return true


func _smooth(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _clear_line(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	return out
