extends Node
## Merchant fleets (autoload "Merchants"). Fleets of one to five merchantmen sail between ports with goods to
## sell and ports that want them, lie at anchor a while, then sail on. They are simulated everywhere, all the
## time (also while the player is ashore); the sea scene draws the ones near the camera (scripts/npc_ships.gd).
## Nothing here touches prices or stock — routes only read what each port sells and wants (data/ports.json).
##
## Every ship is steered on its own: the leader along the fleet's sea route, the others to their place in line
## astern on the leader's track. Each looks ahead along its course for shoal water and other ships (where they
## will be, not just where they are) and bears away to whichever side is clear, preferring to starboard; if no
## course is clear it heaves to and waits. A leader held up by the player for long, or stuck behind another ship,
## sails round it by a detour waypoint while its fleet scatters, then the fleet closes up again. Leaving port, the
## ships weigh anchor one after another, each once the one ahead has made room.
##
## Ships that touch collide: they are pushed apart and lose way, and take damage by how hard they hit — a brush at
## a knot or two does nothing, a full-speed ramming can sink either ship (this includes the player's ship).

signal impact(at: Vector2, normal: Vector2, closing: float, involves_player: bool)   # where hulls struck, for effects
signal collision(a_name: String, b_name: String, closing: float, damage_a: float, damage_b: float, involves_player: bool)

const FLEET_COUNT := 16
const CELL := 40.0                 # sea routing grid (m)
const ARRIVE := 30.0
const MARGIN := 7.0                # clearance kept from other hulls when steering (m)
const SAFE_CLOSING := 1.5          # closing speed below which a touch does no harm (world units/s ≈ 0.75 kn)
const DAMAGE_K := 0.7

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
var wrecks: Array = []        # [pos, heading, L, B]: abandoned hulls lying low in the water, to be steered round
var player: Node3D                 # the player's Ship while at sea (set by the sea scene), else null
var ready_done := false
var arrivals := 0
var collisions := 0
var sunk := 0
var detour_log := {}
var collision_log := {}          # what met what, for the tests
var _grid := PackedByteArray()     # 1 = open water
var _gw := 0
var _gh := 0
var _paths := {}                   # "a>b" -> PackedVector2Array
var _rng := RandomNumberGenerator.new()
var _next_id := 0
var _next_uid := 0
var _respawn: Array = []           # seconds until a lost fleet is replaced
var _contact := {}                 # "uidA:uidB" -> cooldown, so one touch counts once


func _ready() -> void:
	_rng.randomize()
	_build_grid()
	for i in FLEET_COUNT:
		var f := _new_fleet()
		if f.is_empty():
			continue
		fleets.append(f)
		# the world starts busy: fleets part-way along their routes, some in port
		if _rng.randf() < 0.3:
			_enter_port(f, true)
			f.wait = _rng.randf_range(10.0, 200.0)
		else:
			var path: PackedVector2Array = f.path
			var k := _rng.randi_range(1, maxi(1, path.size() - 2))
			f.seg = k
			var lead: Vector2 = path[k - 1].lerp(path[k], _rng.randf())
			_place_line(f, lead, _heading_to(lead, path[k]))
	ready_done = true


# ------------------------------------------------------------------ fleets and ships
func _new_ship(type_id: String) -> Dictionary:
	var st: Dictionary = World.ships[type_id]
	_next_uid += 1
	return {"uid": _next_uid, "type": type_id, "pos": Vector2.ZERO, "heading": 0.0, "speed": 0.0,
		"hp": float(st.hull_hp), "max_hp": float(st.hull_hp), "L": float(st.length), "B": float(st.beam), "tons": float(st.tons),
		"state": "sail", "sink": 0.0, "anchor": Vector2.ZERO, "launch": 0.0, "avoid_t": 0.0, "steer": 0.0, "blocker": "", "throttle": 1.0}


func _pick_kind() -> String:
	var total := 0
	for k in KINDS: total += int(KINDS[k].weight)
	var r := _rng.randi_range(1, total)
	for k in KINDS:
		r -= int(KINDS[k].weight)
		if r <= 0: return k
	return "coastal"


func _make_fleet(kind: String, route: Array, n: int) -> Dictionary:
	var K: Dictionary = KINDS[kind]
	var types: Array = []
	for i in n:
		types.append(K.ships[_rng.randi() % K.ships.size()])
	# the biggest hull leads
	types.sort_custom(func(a: String, b: String) -> bool: return float(World.ships[a].tons) > float(World.ships[b].tons))
	var ships: Array = []
	for t in types:
		ships.append(_new_ship(t))
	var f := {"id": _next_id, "kind": kind, "nation": World.port_by_id(route[0]).nation, "from": route[0], "to": route[1],
		"path": route[2], "seg": 1, "state": "sail", "wait": 0.0, "trail": [], "ships": ships, "scatter": 0.0,
		"blocked": 0.0, "stuck": 0.0, "detours": 0}
	_next_id += 1
	return f


func _new_fleet() -> Dictionary:
	for attempt in 12:
		var kind := _pick_kind()
		var route := _pick_route(kind, "")
		if route.is_empty():
			continue
		var K: Dictionary = KINDS[kind]
		return _make_fleet(kind, route, _rng.randi_range(int(K.size[0]), int(K.size[1])))
	return {}


## Put a sailing fleet's ships in line astern behind a leader position, along the route behind it.
func _place_line(f: Dictionary, lead: Vector2, heading: float) -> void:
	var path: PackedVector2Array = f.path
	var back: Array = [lead]
	var k: int = f.seg - 1
	var cur := lead
	while k >= 0 and back.size() < 120:
		var to := path[k]
		var d := cur.distance_to(to)
		var steps := int(d / 4.0)
		for i in range(1, steps + 1):
			back.append(cur.lerp(to, float(i) / steps))
		cur = to
		k -= 1
	f.trail = back
	var ships: Array = f.ships
	(ships[0] as Dictionary).pos = lead
	(ships[0] as Dictionary).heading = heading
	for i in ships.size():
		var s: Dictionary = ships[i]
		s.state = "sail"
		var slot := _slot(f, i)
		s.pos = slot[0]
		s.heading = heading if i == 0 else float(slot[1])
		s.speed = 3.0


func _enter_port(f: Dictionary, instant := false) -> void:
	arrivals += 1
	var p := World.port_by_id(f.to)
	f.state = "port"
	f.wait = _rng.randf_range(90.0, 260.0)
	f.scatter = 0.0
	# the next free berths in the roads, after the ships already lying there
	var taken := 0
	for o in fleets:
		if o != f and o.state == "port" and o.to == f.to:
			taken += (o.ships as Array).size()
	var spots := anchorage(p, (f.ships as Array).size(), taken)
	var out_dir := (Vector2(p.dock[0], p.dock[1]) - Vector2(p.town[0], p.town[1])).normalized()
	for i in (f.ships as Array).size():
		var s: Dictionary = f.ships[i]
		if s.state == "sinking": continue
		s.anchor = spots[i]
		s.anchor_heading = atan2(-out_dir.x, -out_dir.y)
		if instant:
			s.pos = spots[i]
			s.heading = s.anchor_heading
			s.speed = 0.0
			s.state = "anchor"


func _depart(f: Dictionary) -> void:
	var from: String = f.to
	var route := _pick_route(f.kind, from)
	if route.is_empty():
		for k in KINDS:
			route = _pick_route(k, from)
			if not route.is_empty(): break
	if route.is_empty():
		f.wait = 60.0
		return
	f.from = route[0]
	f.to = route[1]
	f.state = "sail"
	var lead: Dictionary = f.ships[0]
	# the route out starts from where the leader lies
	var path: PackedVector2Array = (route[2] as PackedVector2Array).duplicate()
	path[0] = lead.pos
	if path.size() >= 2:
		# fan out of the roads: each fleet by its own lane rather than all through one point
		var p0 := World.port_by_id(from)
		var out := (Vector2(p0.dock[0], p0.dock[1]) - Vector2(p0.town[0], p0.town[1])).normalized()
		var lane: Vector2 = path[1] + Vector2(-out.y, out.x) * float(int(f.id) % 5 - 2) * 45.0
		if World.height_at(lane.x, lane.y) < -3.0:
			path[1] = lane
	f.path = path
	f.seg = 1
	f.trail = [lead.pos]
	f.blocked = 0.0
	f.stuck = 0.0
	# weigh anchor one after another: each ship once the one ahead has made room
	for i in (f.ships as Array).size():
		var s: Dictionary = f.ships[i]
		if s.state == "anchor":
			s.launch = 0.0 if i == 0 else 4.0 * i


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	for f in fleets:
		if f.state == "port":
			f.wait -= delta
			var all_anchored := true
			for s in f.ships:
				if s.state == "sail": all_anchored = false
			if f.wait <= 0.0 and all_anchored:
				_depart(f)
		f.scatter = maxf(0.0, float(f.scatter) - delta)
	# neighbours: ships bucketed on a coarse grid, so each only looks at the ones near it
	var buckets := {}
	var all: Array = []
	for f in fleets:
		for i in (f.ships as Array).size():
			var s: Dictionary = f.ships[i]
			var key := Vector2i(int(floor(s.pos.x / 150.0)), int(floor(s.pos.y / 150.0)))
			if not buckets.has(key): buckets[key] = []
			buckets[key].append([f, i])
			all.append([f, i])
	for e in all:
		_drive(e[0], e[1], delta, buckets)
	_collide(all, buckets, delta)
	# fleets that lost every ship are replaced after a while
	for f in fleets.duplicate():
		var alive := 0
		for s in f.ships:
			if s.state != "sinking" or float(s.sink) < 1.0: alive += 1
		if alive == 0:
			fleets.erase(f)
			_respawn.append(_rng.randf_range(90.0, 240.0))
	for k in range(_respawn.size() - 1, -1, -1):
		_respawn[k] -= delta
		if _respawn[k] <= 0.0:
			_respawn.remove_at(k)
			var nf := _new_fleet()
			if not nf.is_empty():
				fleets.append(nf)
				nf.to = nf.from
				_enter_port(nf, true)
	for key in _contact.keys():
		_contact[key] -= delta
		if _contact[key] <= 0.0: _contact.erase(key)


## Where a follower should be: on the leader's track, its share of hull lengths astern (or loosely abeam when
## the fleet has scattered). Returns [position, heading].
func _slot(f: Dictionary, i: int) -> Array:
	var ships: Array = f.ships
	var lead: Dictionary = ships[0]
	if i == 0:
		return [lead.pos, lead.heading]
	var spacing := 0.0
	for k in range(1, i + 1):
		spacing += float(ships[k - 1].L) * 0.5 + float(ships[k].L) * 0.5 + 16.0
	if float(f.scatter) > 0.0:
		var fwd := Vector2(-sin(lead.heading), -cos(lead.heading))
		var side := Vector2(-fwd.y, fwd.x) * (1.0 if i % 2 == 1 else -1.0)
		return [(lead.pos as Vector2) - fwd * spacing * 0.7 + side * (30.0 + 12.0 * i), lead.heading]
	var trail: Array = f.trail
	# keep station a set gap behind the ship ahead (not a fixed distance behind the leader), so a ship that has
	# dropped back never has the one astern of it running up on it
	var prev: Dictionary = ships[i - 1]
	var gap := float(prev.L) * 0.5 + float(ships[i].L) * 0.5 + 16.0
	var start := 0
	var best := INF
	for k in trail.size():
		var dd := (trail[k] as Vector2).distance_squared_to(prev.pos)
		if dd < best:
			best = dd
			start = k
	var left := gap
	if i > 1 or best > 25.0:
		left += 0.0
	for k in range(start + 1, trail.size()):
		var a: Vector2 = trail[k - 1]
		var b: Vector2 = trail[k]
		var seg := a.distance_to(b)
		if seg < 0.01: continue
		if left <= seg:
			return [a.lerp(b, left / seg), _heading_to(b, a)]
		left -= seg
	spacing = gap
	var end: Vector2 = trail[-1] if not trail.is_empty() else prev.pos
	if trail.is_empty() or start >= trail.size() - 1:
		end = prev.pos
		left = gap
	var dir := Vector2(sin(prev.heading), cos(prev.heading))
	if trail.size() >= 2 and (trail[-2] as Vector2).distance_to(end) > 0.5:
		dir = (end - (trail[-2] as Vector2)).normalized()
	var p := end + dir * left
	return [p, _heading_to(p, end)]


func _vmax(s: Dictionary, w: Vector2, heading: float) -> float:
	var st: Dictionary = World.ships[s.type]
	var rel := angle_difference(w.x, heading)
	var eff := maxf(0.32, Ship.sail_efficiency(st.rig, rel))
	var hurt := clampf(float(s.hp) / float(s.max_hp), 0.5, 1.0)
	return float(st.speed) * eff * w.y * 0.82 * hurt


func _drive(f: Dictionary, i: int, delta: float, buckets: Dictionary) -> void:
	var s: Dictionary = f.ships[i]
	if s.state == "sinking":
		s.sink = minf(1.0, float(s.sink) + delta / 30.0)
		s.speed = move_toward(float(s.speed), 0.0, delta * 2.0)
		s.pos = (s.pos as Vector2) + Vector2(-sin(s.heading), -cos(s.heading)) * float(s.speed) * delta
		return
	if s.state == "anchor":
		s.speed = 0.0
		if f.state == "sail":
			s.launch = float(s.launch) - delta
			var ahead_clear := true
			if i > 0:
				var prev: Dictionary = f.ships[i - 1]
				ahead_clear = prev.state != "anchor" and (prev.pos as Vector2).distance_to(s.pos) > float(prev.L) + 25.0
			if float(s.launch) <= 0.0 and ahead_clear:
				s.state = "sail"
		return
	var pos: Vector2 = s.pos
	var w := World.wind_at(pos.x, pos.y)
	var goal := pos
	var want_speed := 0.0
	if f.state == "sail":
		if i == 0:
			var path: PackedVector2Array = f.path
			if f.seg >= path.size():
				_enter_port(f)
				return
			goal = path[f.seg]
			if f.seg == path.size() - 1 and pos.distance_to(goal) < 220.0:
				_enter_port(f)
				return
			if pos.distance_to(goal) < ARRIVE:
				f.seg += 1
				if f.seg >= path.size():
					_enter_port(f)
					return
				goal = path[f.seg]
			# the fleet keeps to its slowest ship's pace
			var slowest := 99.0
			for o in f.ships:
				if o.state != "sinking": slowest = minf(slowest, _vmax(o, w, float(s.heading)))
			want_speed = slowest * 0.92
			if f.seg == path.size() - 1 and pos.distance_to(goal) < 160.0:
				want_speed *= 0.5
		else:
			var slot := _slot(f, i)
			goal = slot[0]
			var lead: Dictionary = f.ships[0]
			var to_goal := goal - pos
			var fwd0 := Vector2(-sin(s.heading), -cos(s.heading))
			var d := to_goal.length()
			# catch up when astern of station, ease off when ahead of it
			want_speed = clampf(float(lead.speed) + (d - 6.0) * 0.08 * signf(to_goal.dot(fwd0) + 0.1), 0.0, _vmax(s, w, float(s.heading)))
			if d < 4.0:
				want_speed = float(lead.speed)
				goal = pos + Vector2(-sin(slot[1]), -cos(slot[1])) * 30.0
	else:
		# making for its anchor berth in the roads
		goal = s.anchor
		var d2 := pos.distance_to(goal)
		want_speed = minf(_vmax(s, w, float(s.heading)), d2 * 0.08 + 0.3)
		if d2 < 8.0:
			s.state = "anchor"
			s.speed = 0.0
			s.heading = s.get("anchor_heading", s.heading)
			return
	if i > 0 or f.state == "port":
		goal = _nav(s, goal, delta)
	var want_heading := _heading_to(pos, goal) if pos.distance_to(goal) > 0.5 else float(s.heading)
	# look ahead for shoals and shipping; bear away to whichever side is clear, or heave to
	s.avoid_t = float(s.avoid_t) - delta
	if s.avoid_t <= 0.0:
		s.avoid_t = 0.25
		var res := _choose_course(f, i, s, want_heading, maxf(float(s.speed), want_speed), buckets, pos.distance_to(goal) + 15.0)
		s.steer = res[0]
		s.throttle = res[1]
		s.blocker = res[2]
		# room to stop: on the new course, and on the one she is still swinging off
		var near := _others_near(f, i, s, buckets)
		s.clear_ahead = INF
		for hh in [float(res[0]), float(s.heading)]:
			var ahead := _probe(s, hh, maxf(float(s.speed), 3.0), near, 0.0)
			if String(ahead[1]) != "land" and String(ahead[1]) != "":
				s.clear_ahead = minf(float(s.clear_ahead), float(ahead[0]))
	var chosen: float = s.steer
	want_speed *= float(s.throttle)
	# never faster than she can stop in the clear water ahead of her
	var room := float(s.get("clear_ahead", INF))
	# a hard turn is made with the sails eased, not at full speed
	var swing := absf(angle_difference(float(s.heading), chosen))
	if swing > 0.6:
		want_speed *= clampf(1.3 - swing * 0.55, 0.3, 1.0)
	if s.blocker == "nudging":
		want_speed = minf(want_speed, 0.6)
		room = INF
	if room < INF:
		want_speed = minf(want_speed, maxf(0.6, (room - float(s.L) * 0.5 - 6.0) * 0.35))
	# leader held up: by the player for a while, or by anything for longer -> sail round it
	if i == 0 and f.state == "sail":
		var held: bool = float(s.throttle) < 0.75 and (s.blocker == "player" or String(s.blocker).begins_with("npc"))
		f.blocked = (float(f.blocked) + delta) if held else maxf(0.0, float(f.blocked) - delta * 0.5)
		var limit := 6.0 if s.blocker == "player" else 14.0
		if float(f.blocked) > limit and float(f.get("detour_cd", 0.0)) <= 0.0:
			var parts := String(s.blocker).split(":")
			var why := "player" if parts[0] == "player" else ("own fleet" if parts.size() > 1 and int(parts[1]) == int(f.id) else "other " + (parts[3] if parts.size() > 3 else "?"))
			detour_log[why] = detour_log.get(why, 0) + 1
		f.detour_cd = maxf(0.0, float(f.get("detour_cd", 0.0)) - delta)
		if float(f.blocked) > limit and float(f.detour_cd) <= 0.0:
			_detour(f, s)
			f.detour_cd = 30.0
		f.stuck = (float(f.stuck) + delta) if float(s.speed) < 0.4 else 0.0
		if float(f.stuck) > 25.0:
			_reroute(f)
	# how long she has been held dead in the water by other shipping
	var held_up: bool = float(s.speed) < 0.5 and float(s.throttle) < 0.5 and String(s.blocker) != ""
	if held_up:
		s.stall = float(s.get("stall", 0.0)) + delta
	elif float(s.speed) > 1.0 or String(s.blocker) == "":
		s.stall = maxf(0.0, float(s.get("stall", 0.0)) - delta * 2.0)
	var turn_rate := 0.26 / (1.0 + float(s.tons) / 300.0)
	if float(s.throttle) < 1.0:
		turn_rate *= 1.6
	s.heading = rotate_toward(float(s.heading), chosen, turn_rate * delta)
	var acc := 0.15 if want_speed > float(s.speed) else 0.45
	# hull close ahead: back the sails and drop anchor-way hard
	if room < float(s.L) * 0.5 + 25.0 and want_speed < float(s.speed):
		acc = 1.4
	s.speed = lerpf(float(s.speed), want_speed, 1.0 - exp(-acc * delta))
	var fwd := Vector2(-sin(s.heading), -cos(s.heading))
	var nxt := pos + fwd * float(s.speed) * delta
	var bow := nxt + fwd * float(s.L) * 0.5
	if World.height_at(bow.x, bow.y) > -1.4 or World.is_blocked(bow.x, bow.y) and World.height_at(bow.x, bow.y) > -10.0:
		s.speed = float(s.speed) * 0.6
		return
	s.pos = nxt
	if i == 0:
		var trail: Array = f.trail
		if trail.is_empty() or (trail[0] as Vector2).distance_to(nxt) > 4.0:
			trail.push_front(nxt)
			if trail.size() > 120:
				trail.resize(120)


## A ship whose goal lies behind land (a straggler far from its fleet, or one making for its berth round a
## headland) follows its own sea route there; otherwise it heads straight for the goal.
func _nav(s: Dictionary, goal: Vector2, delta: float) -> Vector2:
	var pos: Vector2 = s.pos
	s.nav_t = float(s.get("nav_t", 0.0)) - delta
	var path: PackedVector2Array = s.get("nav", PackedVector2Array())
	if pos.distance_to(goal) < 140.0 or (float(s.nav_t) <= 0.0 and _clear_line(pos, goal)):
		s.nav = PackedVector2Array()
		s.nav_t = 3.0
		return goal
	var goal_moved: bool = path.is_empty() or (path[path.size() - 1] as Vector2).distance_to(goal) > 200.0
	if float(s.nav_t) <= 0.0 and goal_moved:
		s.nav_t = 15.0
		var cells := _astar(_nearest_open(_cell_of(pos)), _nearest_open(_cell_of(goal)))
		path = PackedVector2Array([pos])
		for c in cells: path.append(_cell_pos(c.x, c.y))
		path.append(goal)
		path = _smooth(path)
		s.nav = path
	while path.size() > 1 and pos.distance_to(path[1]) < ARRIVE:
		path.remove_at(0)
		s.nav = path
	return path[1] if path.size() > 1 else goal


## Probe a course: is the water ahead clear of shoals and of other hulls (where they will be)? Returns the
## distance to the first obstruction (INF when clear) and what it is.
func _probe(s: Dictionary, heading: float, speed: float, others: Array, land_reach := INF) -> Array:
	var fwd := Vector2(-sin(heading), -cos(heading))
	var L: float = s.L
	var pos: Vector2 = s.pos
	var horizon := L * 0.6 + maxf(speed, 2.0) * 7.0 + 25.0
	var steps := 6
	for k in range(1, steps + 1):
		var d := horizon * float(k) / steps
		var t := d / maxf(speed, 1.0)
		var p := pos + fwd * d
		var bow := p + fwd * L * 0.5
		if d <= land_reach and (World.height_at(bow.x, bow.y) > -1.8 or World.height_at(p.x, p.y) > -1.8):
			return [d, "land"]
		for o in others:
			var op: Vector2 = o[0] + o[1] * minf(t, 8.0)
			var reach := (float(s.B) + float(o[2])) * 0.5 + MARGIN + float(o[3]) * 0.35
			if _capsule_point_dist(op, o[4], float(o[3]), p, fwd, L) < reach or _capsule_point_dist(op, o[4], float(o[3]), bow, fwd, L) < reach:
				return [d, o[5]]
	return [INF, ""]


func _choose_course(f: Dictionary, i: int, s: Dictionary, want: float, speed: float, buckets: Dictionary, land_reach: float) -> Array:
	var others := _others_near(f, i, s, buckets)
	# Gridlock breaker: a ship held dead in the water by other shipping for a long while edges on at a crawl,
	# slightly to starboard of her course. At that speed a touch is a harmless brush, and the hulls ease past.
	if float(s.get("stall", 0.0)) > 12.0 + float(s.uid % 7):
		s.stall = 0.0
		s.nudge = 10.0
	if float(s.get("nudge", 0.0)) > 0.0:
		s.nudge = float(s.nudge) - 0.25
		var h := wrapf(want - 0.35, -PI, PI)
		if _probe(s, h, 1.0, [], land_reach)[0] == INF:
			return [h, 1.0, "nudging"]
	# close quarters: a ship within a hull's length that is still closing. The give-way ship (the other is on
	# her starboard side, or dead ahead) stops and turns away; the stand-on ship holds her course, easing off.
	var me: Vector2 = s.pos
	var myv := Vector2(-sin(s.heading), -cos(s.heading)) * float(s.speed)
	for o in others:
		var gap := me.distance_to(o[0]) - (float(s.L) + float(o[3])) * 0.5
		if gap < 12.0:
			var rel: Vector2 = (o[1] as Vector2) - myv
			var closing_in: bool = rel.dot(me - (o[0] as Vector2)) < 0.0 or (rel.length() < 0.3 and gap < 4.0)
			if not closing_in: continue
			var bearing := angle_difference(float(s.heading), _heading_to(me, o[0]))
			var give_way := bearing < 0.25
			if give_way or gap < 3.0:
				var away := _heading_to(o[0], me)
				return [wrapf(away - 0.8, -PI, PI), 0.0 if gap < 3.0 else 0.25, o[5]]
			return [float(s.heading), 0.6, o[5]]
	var first := _probe(s, want, speed, others, land_reach)
	if first[0] == INF:
		s.hove = 0.0
		return [want, 1.0, ""]
	# bear away: starboard first (a pass port to port), then larboard, wider and wider
	for off: float in [0.3, -0.3, 0.6, -0.6, 0.95, -0.95, 1.35, -1.35, 1.8, -1.8]:
		var h := wrapf(want - off, -PI, PI)
		var r := _probe(s, h, speed, others, land_reach)
		if r[0] == INF:
			return [h, 0.75, first[1]]
	# nowhere clear: heave to until there is — but after a while, creep along whichever course is most open
	var near := float(first[0]) < float(s.L) * 0.6 + 30.0
	s.hove = float(s.get("hove", 0.0)) + 0.25
	if float(s.hove) > 6.0:
		var best_h := float(s.heading)
		var best_d := -1.0
		for k in 12:
			var h2 := float(k) / 12.0 * TAU - PI
			var r2 := _probe(s, h2, 1.5, others, land_reach)
			if float(r2[0]) > best_d:
				best_d = float(r2[0])
				best_h = h2
		if best_d > float(s.L) * 0.5 + 4.0:
			return [best_h, 0.3, first[1]]
	return [float(s.heading), 0.0 if near else 0.35, first[1]]


## Hulls near this ship as [position, velocity, beam, length, heading direction, tag].
func _others_near(f: Dictionary, i: int, s: Dictionary, buckets: Dictionary) -> Array:
	var out: Array = []
	var c := Vector2i(int(floor(s.pos.x / 150.0)), int(floor(s.pos.y / 150.0)))
	for dj in range(-1, 2):
		for di in range(-1, 2):
			var key := Vector2i(c.x + di, c.y + dj)
			if not buckets.has(key): continue
			for e in buckets[key]:
				var of: Dictionary = e[0]
				var oi: int = e[1]
				if of == f and oi == i: continue
				var o: Dictionary = of.ships[oi]
				if o.state == "sinking" and float(o.sink) > 0.6: continue
				# a fleet keeps station by its own rules: only the ship ahead in line counts among its own
				# ships astern in our own fleet keep clear of us, not we of them -- unless we have turned towards them
				if of == f and oi > i:
					var my_fwd := Vector2(-sin(s.heading), -cos(s.heading))
					if (o.pos - s.pos).dot(my_fwd) < float(s.L) * 0.5: continue
				var od := Vector2(-sin(o.heading), -cos(o.heading))
				out.append([o.pos, od * float(o.speed), o.B, o.L, od, "npc:%d:%d:%s" % [of.id, oi, o.state]])
	for w in wrecks:
		if (w[0] as Vector2).distance_to(s.pos) < 400.0:
			var wd := Vector2(-sin(w[1]), -cos(w[1]))
			out.append([w[0], Vector2.ZERO, w[3], w[2], wd, "wreck"])
	if player and is_instance_valid(player):
		var pp := Vector2(player.position.x, player.position.z)
		if pp.distance_to(s.pos) < 400.0:
			var ph: float = player.heading
			var pd := Vector2(-sin(ph), -cos(ph))
			out.append([pp, pd * float(player.speed), float(player.beam), float(player.length), pd, "player"])
	return out


## Shortest distance from point p to a ship's keel line (centre c, direction d, length L).
static func _capsule_point_dist(c: Vector2, d: Vector2, L: float, p: Vector2, _pd: Vector2, _pl: float) -> float:
	var half := L * 0.4
	var t := clampf((p - c).dot(d), -half, half)
	return p.distance_to(c + d * t)


## Sail round an obstruction: a waypoint abeam of whatever holds the leader up, on the side with open water,
## then back onto the route; the fleet scatters while it goes round.
func _detour(f: Dictionary, s: Dictionary) -> void:
	f.blocked = 0.0
	var pos: Vector2 = s.pos
	var fwd := Vector2(-sin(s.heading), -cos(s.heading))
	var block := pos + fwd * (float(s.L) + 40.0)
	if s.blocker == "player" and player and is_instance_valid(player):
		block = Vector2(player.position.x, player.position.z)
	var side := Vector2(-fwd.y, fwd.x)
	var best := Vector2.INF
	for sgn: float in [1.0, -1.0]:
		for dist: float in [70.0, 110.0, 160.0]:
			var c := block + side * sgn * dist + fwd * 20.0
			if World.height_at(c.x, c.y) < -2.5 and _clear_line(pos, c):
				best = c
				break
		if best != Vector2.INF: break
	if best == Vector2.INF:
		return
	var path: PackedVector2Array = f.path
	path.insert(int(f.seg), best)
	f.path = path
	f.scatter = 25.0
	f.detours = int(f.detours) + 1


## Stuck for good (beating against a lee shore, boxed in): find a fresh sea route from where the fleet is.
func _reroute(f: Dictionary) -> void:
	f.stuck = 0.0
	var lead: Dictionary = f.ships[0]
	var b := World.port_by_id(f.to)
	var goal := _nearest_open(_cell_of(roads(b)))
	var cells := _astar(_nearest_open(_cell_of(lead.pos)), goal)
	if cells.is_empty():
		return
	var pts := PackedVector2Array([lead.pos])
	for c in cells: pts.append(_cell_pos(c.x, c.y))
	pts.append(roads(b))
	f.path = _smooth(pts)
	f.seg = 1
	f.scatter = 20.0


# ------------------------------------------------------------------ collisions
## Hulls that touch are pushed apart, lose way, and take damage by how hard they meet.
func _collide(all: Array, buckets: Dictionary, delta: float) -> void:
	var hulls: Array = []        # [pos, fwd, speed, L, B, tons, ref, uid, name]
	for e in all:
		var s: Dictionary = e[0].ships[e[1]]
		if s.state == "sinking" and float(s.sink) > 0.5: continue
		hulls.append([s.pos, Vector2(-sin(s.heading), -cos(s.heading)), float(s.speed), float(s.L), float(s.B), float(s.tons), s, "n%d" % s.uid, World.ships[s.type].name])
	var pl := player if player and is_instance_valid(player) else null
	if pl:
		var ph: float = pl.heading
		hulls.append([Vector2(pl.position.x, pl.position.z), Vector2(-sin(ph), -cos(ph)), float(pl.speed), float(pl.length), float(pl.beam),
			float(pl.stats.tons), pl, "player", "your ship"])
	var grid := {}
	for k in hulls.size():
		var p: Vector2 = hulls[k][0]
		var key := Vector2i(int(floor(p.x / 80.0)), int(floor(p.y / 80.0)))
		if not grid.has(key): grid[key] = []
		grid[key].append(k)
	for a in hulls.size():
		var A: Array = hulls[a]
		var key: Vector2i = Vector2i(int(floor(A[0].x / 80.0)), int(floor(A[0].y / 80.0)))
		for dj in range(-1, 2):
			for di in range(-1, 2):
				var k2 := Vector2i(key.x + di, key.y + dj)
				if not grid.has(k2): continue
				for b in grid[k2]:
					if b <= a: continue
					_resolve(A, hulls[b])


func _segment_closest(a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2) -> Array:
	# closest points between two segments (2D)
	var d1 := a1 - a0
	var d2 := b1 - b0
	var r := a0 - b0
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	var c := d1.dot(r)
	var b := d1.dot(d2)
	var denom := a * e - b * b
	if denom > 1e-6:
		s = clampf((b * f - c * e) / denom, 0.0, 1.0)
	t = (b * s + f) / e if e > 1e-6 else 0.0
	if t < 0.0:
		t = 0.0
		s = clampf(-c / a, 0.0, 1.0) if a > 1e-6 else 0.0
	elif t > 1.0:
		t = 1.0
		s = clampf((b - c) / a, 0.0, 1.0) if a > 1e-6 else 0.0
	return [a0 + d1 * s, b0 + d2 * t]


func _resolve(A: Array, B: Array) -> void:
	var pa: Vector2 = A[0]
	var pb: Vector2 = B[0]
	if pa.distance_to(pb) > (float(A[3]) + float(B[3])) * 0.5 + 2.0:
		return
	# hulls as capsules along the keel: ends a half-beam in from bow and stern
	var ha := maxf(0.0, float(A[3]) * 0.5 - float(A[4]) * 0.5)
	var hb := maxf(0.0, float(B[3]) * 0.5 - float(B[4]) * 0.5)
	var fa: Vector2 = A[1]
	var fb: Vector2 = B[1]
	var cp := _segment_closest(pa - fa * ha, pa + fa * ha, pb - fb * hb, pb + fb * hb)
	var qa: Vector2 = cp[0]
	var qb: Vector2 = cp[1]
	var dist := qa.distance_to(qb)
	var reach := (float(A[4]) + float(B[4])) * 0.5 * 0.9
	if dist >= reach:
		return
	var n := (qa - qb) / dist if dist > 0.01 else Vector2(-fa.y, fa.x)
	var va: Vector2 = fa * float(A[2])
	var vb: Vector2 = fb * float(B[2])
	var closing := -(va - vb).dot(n)            # how fast they are coming together along the contact normal
	var ma := float(A[5]) + 10.0
	var mb := float(B[5]) + 10.0
	var pen := reach - dist
	# push apart, the lighter hull moving more
	_shift(A, n * pen * mb / (ma + mb))
	_shift(B, -n * pen * ma / (ma + mb))
	# while hulls are pressed together neither can drive on through the other: whatever part of each ship's
	# headway points into the contact is stopped (otherwise a ship pinned against another keeps "full speed"
	# on paper, and the next shift of the contact turns that into a phantom ram)
	_press(A, -n)
	_press(B, n)
	if closing <= 0.0:
		return
	# lose way: the part of each ship's speed driving into the other is taken off
	_slow(A, closing * mb / (ma + mb), n, -1.0)
	_slow(B, closing * ma / (ma + mb), n, 1.0)
	var key: String = A[7] + ":" + B[7]
	if _contact.has(key):
		return
	_contact[key] = 1.2
	collisions += 1
	impact.emit((qa + qb) * 0.5, n, closing, A[7] == "player" or B[7] == "player")
	var same: bool = A[6] is Dictionary and B[6] is Dictionary and _fleet_of(A[6]) == _fleet_of(B[6])
	var tag := ("same fleet " if same else "") + (_ship_state(A[6]) + "/" + _ship_state(B[6]))
	collision_log[tag] = collision_log.get(tag, 0) + 1
	if closing > 4.0:
		var hk := "HARD " + tag + (" i%s/i%s" % [_idx_of(A[6]), _idx_of(B[6])])
		collision_log[hk] = collision_log.get(hk, 0) + 1
	var dmg := DAMAGE_K * pow(maxf(0.0, closing - SAFE_CLOSING), 2.0)
	var da := dmg * 2.0 * mb / (ma + mb)
	var db := dmg * 2.0 * ma / (ma + mb)
	_hurt(A, da)
	_hurt(B, db)
	collision.emit(A[8], B[8], closing, da, db, A[7] == "player" or B[7] == "player")


func _fleet_of(s: Dictionary) -> int:
	for f in fleets:
		if (f.ships as Array).has(s): return int(f.id)
	return -1


func _idx_of(ref) -> String:
	if ref is Dictionary:
		for f in fleets:
			var k := (f.ships as Array).find(ref)
			if k >= 0: return str(k)
	return "p"


func _ship_state(ref) -> String:
	if ref is Dictionary:
		var f_id := _fleet_of(ref)
		for f in fleets:
			if int(f.id) == f_id: return "%s:%s" % [f.state, ref.state]
	return "player"


func _shift(H: Array, v: Vector2) -> void:
	var ref = H[6]
	if ref is Dictionary:
		if (ref as Dictionary).state == "anchor":
			v *= 0.3
		ref.pos = (ref.pos as Vector2) + v
	else:
		var n3 := ref as Node3D
		n3.position += Vector3(v.x, 0.0, v.y)


func _press(H: Array, into_dir: Vector2) -> void:
	var fwd: Vector2 = H[1]
	var ref = H[6]
	var v := float(ref.speed)
	var into := (fwd * signf(v)).dot(into_dir)
	if into <= 0.05:
		return
	var keep := clampf(1.0 - into * 0.9, 0.0, 1.0)
	ref.speed = v * keep


func _slow(H: Array, dv: float, n: Vector2, sgn: float) -> void:
	var fwd: Vector2 = H[1]
	var into := absf(fwd.dot(n))
	var ref = H[6]
	var lose := dv * (0.4 + 0.6 * into)
	if ref is Dictionary:
		ref.speed = maxf(0.0, float(ref.speed) - lose)
	else:
		ref.speed = signf(float(ref.speed)) * maxf(0.0, absf(float(ref.speed)) - lose)


func _hurt(H: Array, dmg: float) -> void:
	if dmg <= 0.0:
		return
	var ref = H[6]
	if ref is Dictionary:
		ref.hp = float(ref.hp) - dmg
		if float(ref.hp) <= 0.0 and ref.state != "sinking":
			ref.state = "sinking"
			sunk += 1
	elif ref.has_method("apply_damage"):
		ref.apply_damage(dmg)


# ------------------------------------------------------------------ queries for drawing and debugging
## Every ship of a fleet as [position, heading, sink 0..1, uid, type, sailing?].
func ship_poses(f: Dictionary) -> Array:
	var out: Array = []
	for s in f.ships:
		out.append([s.pos, float(s.heading), float(s.sink), int(s.uid), s.type, s.state == "sail"])
	return out


func lead_pos(f: Dictionary) -> Vector2:
	return (f.ships[0] as Dictionary).pos


func lead_heading(f: Dictionary) -> float:
	return float((f.ships[0] as Dictionary).heading)


func describe(f: Dictionary) -> String:
	var counts := {}
	for s in f.ships:
		if s.state != "sinking": counts[s.type] = counts.get(s.type, 0) + 1
	var parts: Array = []
	for t in counts:
		var nm: String = World.ships[t].name
		parts.append(("%d %ss" % [counts[t], nm]) if counts[t] > 1 else nm)
	var dest := World.port_by_id(f.to)
	var where := ("bound for %s" % dest.name) if f.state == "sail" else ("at anchor off %s" % dest.name)
	if f.state == "sail" and float(f.scatter) > 0.0:
		where += " · keeping clear"
	return "%s · %s\n%s · %s" % [KINDS[f.kind].name, NATION_ADJ.get(f.nation, f.nation), ", ".join(parts), where]


## Developer tool: a fleet of the given kind leaving a port now, n ships long (for screenshots and tests).
func debug_fleet_from(port_id: String, kind: String, n := 0, depart := true) -> Dictionary:
	var route := _pick_route(kind, port_id)
	if route.is_empty():
		return {}
	var K: Dictionary = KINDS[kind]
	var f := _make_fleet(kind, route, n if n > 0 else int(K.size[1]))
	fleets.append(f)
	f.to = port_id
	_enter_port(f, true)
	if depart:
		f.wait = 0.0
		_depart(f)
	return f


static func _heading_to(a: Vector2, b: Vector2) -> float:
	var d := b - a
	return atan2(-d.x, -d.y)


## The open water off a port where routes begin and end, clear of the anchorage rows.
func roads(p: Dictionary) -> Vector2:
	var town := Vector2(p.town[0], p.town[1])
	var dock := Vector2(p.dock[0], p.dock[1])
	var out := (dock - town).normalized()
	var c := dock + out * 200.0
	for push in 25:
		if World.height_at(c.x, c.y) < -3.0 and not World.hull_blocked(c, 0.0, 40.0, 10.0): break
		c += out * 15.0
	return c


## Where ships lie at anchor off a port: in the roads beyond the pier head, in rows either side of the
## approach; `first` skips the berths other ships already hold.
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
	var sa: Vector2 = roads(a)
	var sb: Vector2 = roads(b)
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
