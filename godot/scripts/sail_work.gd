class_name SailWork
extends RefCounted
## Stage 2.84: the hands at the ropes. When the captain orders sail made or taken in, those nearest drop what they are at, run to the foot of each mast and to the sheets, and
## haul: all together on the beat when canvas is hoisted (a long pull with the whole back), hand over hand when it is brought in. The sail moves as they pull and waits until the
## first of them is there (WAIT; after that it goes slowly, as if somebody had come after all). When the yards have to swing round, a man or two at the braces. What has been
## hauled is made fast round its pin and coiled, and they go back to what they were doing. Everything that runs slack meanwhile is taken in: ShipRopes._work.
##
## Only the captain's own ship; in a fight, or too far off to be seen, or with nobody to spare, the sails go by themselves as they always did. One of these to a Crew.

const WAIT := 4.0                 # seconds the canvas waits for somebody to get there
const STROKE := 1.75              # seconds to a pull
const BELAY := 2.2
const COIL := 4.5
const SHARE := 0.7                # of those on deck, called away at most
const MOST := 8
const OFF := 0.30                 # radians a yard is out before somebody goes to its brace
const TRIM := 9.0                 # ... and for how long they see to it
const RUN := 2.3

var crew: Node3D
var places: Array = []            # {kind: mast | sheet | brace, a: where he stands, face, rope: index or -1, pin, dir, hold, who}
var beat := 0.0
var pull := 0.0                   # how hard they pull just now, 0..1
var at_sail := 0                  # how many are at it
var at_brace := 0
var nobody := false               # there is none who could get to any of them (everybody paddles, or sits between those who do)
var yards_off := 0.0              # how far the yard that is furthest out has to go (told by the ship)
var _up := true
var _sail_on := false
var _brace_on := false
var _brace_t := 0.0
var _waited := 0.0
var _for := 0                     # the ropes they were worked out for
var _idle := 0.0
var _asked := 0


func _init(c: Node3D) -> void: crew = c


func _ropes() -> ShipRopes: return crew.ship.get("_ropes") as ShipRopes


## May they? (Not in a fight, when everybody has a post already.)
func active() -> bool:
	return crew._near and not crew.to_quarters and float(crew.manning) > 0.0 and not places.is_empty()


## How fast the canvas moves, against what her crew can do.
func sail_pace() -> float:
	_asked += 1
	if _asked > 4 or not active(): return 1.0                # (nobody aboard is moving just now: her crew is not being worked out)
	if nobody: return 0.75
	if at_sail == 0: return 0.0 if _waited < WAIT else 0.6
	return (0.25 + 0.75 * pull) * (0.9 + 0.1 * minf(at_sail, 4))


## And the yards, as they swing.
func brace_pace() -> float:
	return 1.0 if not active() else (0.75 if at_brace > 0 else 0.40)


## (Stage 2.87) Her deck has been changed: look for the places again.
func forget() -> void:
	release_all()
	places.clear()
	_for = 0


# ------------------------------------------------------------------ where they work
func _find() -> void:
	release_all()
	places.clear()
	var r := _ropes()
	_for = r.get_instance_id() if r else 0
	var sp: DeckSpace = crew.space
	if sp == null or r == null: return
	var taken: Array = crew._helm.map(func(o: Dictionary) -> Vector2: return o.bp) + crew._benches.map(func(o: Dictionary) -> Vector2: return o.bp)
	# the foot of every mast that carries a sail
	var lines: Array = (crew.ship.get("_lines") as Array).filter(func(l: Dictionary) -> bool: return l.group == "mast")
	var model := crew.get_parent() as Node3D
	var inv := model.global_transform.affine_inverse()
	for s: Dictionary in crew.ship.get("_sails"):
		if s.get("sprit", false) or not is_instance_valid(s.pivot): continue
		var at: Vector3 = inv * (s.pivot as Node3D).global_position
		var best := {}
		var bd := 2.5
		for l: Dictionary in lines:
			var lo: Vector3 = l.A if l.A.y < l.B.y else l.B
			var hi: Vector3 = l.B if l.A.y < l.B.y else l.A
			var y: float = crew.deck_height(lo.z)
			if lo.y > y + 1.5 or hi.y < y + 3.0: continue
			var d := Vector2(lo.x - at.x, lo.z - at.z).length()
			if d < bd:
				bd = d
				best = {"lo": lo, "hi": hi, "r": float(l.r), "y": y}
		if best.is_empty() or places.any(func(p: Dictionary) -> bool: return p.kind == "mast" and Vector2(p.pin.x - best.lo.x, p.pin.z - best.lo.z).length() < 1.3): continue
		var foot := Vector2(best.lo.x, best.lo.z)
		var spot := _spot(foot, float(best.r) + 0.50, float(best.r) + 0.34, float(best.r) + 0.95, taken)
		if spot == Vector2.INF: continue
		taken.append(spot)
		var way := (spot - foot).normalized()
		places.append({"kind": "mast", "a": spot, "face": atan2(way.x, way.y), "rope": -1, "pin": Vector3(foot.x + way.x * float(best.r), float(best.y) + 0.95, foot.y + way.y * float(best.r)),
			"who": null})
	# and wherever a rope comes down within a man's reach
	for i in r.rope_count():
		var rp: Dictionary = r._ropes[i]
		var low_a: bool = (rp.la as Vector3).y < (rp.lb as Vector3).y
		var p: Vector3 = rp.la if low_a else rp.lb
		var q: Vector3 = rp.lb if low_a else rp.la
		if q.y - p.y < 1.5 or _moves(rp.a if low_a else rp.b): continue
		var dir := (q - p).normalized()
		var y: float = crew.deck_height(p.z)
		var s := clampf((y + 1.15 - p.y) / maxf(dir.y, 0.2), 0.28, 1.3)
		var hold := p + dir * s
		if hold.y < y + 0.5 or hold.y > y + 1.75: continue
		var spot := _spot(Vector2(hold.x, hold.z), 0.40, 0.26, 0.58, taken)
		if spot == Vector2.INF: continue
		taken.append(spot)
		var to := Vector2(hold.x, hold.z) - spot
		places.append({"kind": "sheet" if _of_sail(rp.b if low_a else rp.a) else "brace", "a": spot, "face": atan2(-to.x, -to.y), "rope": i, "low_a": low_a, "pin": p, "s": s, "who": null})


## Is this end made fast to something that swings?
func _moves(n: Node) -> bool:
	while n != null and n != crew.get_parent():
		if String(n.name).begins_with("Pivot_"): return true
		n = n.get_parent()
	return false


func _of_sail(n: Node) -> bool:
	while n != null and n != crew.get_parent():
		if String(n.name).begins_with("Sail_"): return true
		n = n.get_parent()
	return false


## Room for a man about so far from there.
func _spot(at: Vector2, want: float, least: float, most: float, taken: Array) -> Vector2:
	var sp: DeckSpace = crew.space
	var c := sp.cell_of(at)
	var best := Vector2.INF
	var bd := INF
	var n := ceili(most / sp.cell) + 1
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var q := c + Vector2i(i, j)
			if sp.at_cell(q) == 0: continue
			var w := sp.point(q)
			var d := w.distance_to(at)
			if d < least or d > most or sp.by_ladder(w): continue
			d = absf(d - want) + (0.15 if sp.at_cell(q) == 1 else 0.0) + absf(w.x) * 0.02
			if d < bd and crew._clear(w, taken, -0.02) and crew._can_get_to(w):
				bd = d
				best = w
	return best


# ------------------------------------------------------------------ who goes, and when
func update(delta: float) -> void:
	_asked = 0
	var r := _ropes()
	if r == null or crew.ship.get("_sails") == null: return
	if r.get_instance_id() != _for:
		if (crew.ship.get("_sails") as Array).is_empty(): return
		_find()
	at_sail = 0
	at_brace = 0
	if not active():
		release_all()
		r.haste = 1.5 if float(crew.manning) > 0.0 else 0.0
		return
	var ship: Object = crew.ship
	var left: float = float(ship.get("sail")) / 3.0 - float(ship.get("sail_set"))
	var still: bool = ship.get("docked") or ship.get("held") or ship.get("wrecked")
	_sail_on = absf(left) > 0.004 and not still
	if _sail_on: _up = left > 0.0
	_brace_t -= delta
	if yards_off > OFF: _brace_t = TRIM
	_brace_on = not still and float(ship.get("sail_set")) > 0.05 and _brace_t > 0.0
	beat = fposmod(beat + delta / STROKE, 1.0)
	pull = sin(PI * clampf(beat / 0.58, 0.0, 1.0))
	var away := 0
	var ready := 0
	for m: Dictionary in crew.sailors:
		if not m.get("aboard", true) or m.has("fight"): continue
		ready += 1
		if not m.has("sw"): continue
		away += 1
		if m.sw_do == "coil": away -= 1                     # (he can leave that)
		if m.mode == "work" and m.sw_do == "haul":
			if m.sw.kind == "brace": at_brace += 1
			if m.sw.kind != "brace" or _sail_on: at_sail += 1
	_waited = _waited + delta if _sail_on and at_sail == 0 else 0.0
	r.haste = 1.0 + 0.6 * (at_sail + at_brace)
	if not _sail_on and not _brace_on: return
	if away >= mini(MOST, maxi(1, int(ready * SHARE))): return
	# one more of them in a frame: the place that matters most, and whoever is nearest to it
	_idle -= delta
	if _idle > 0.0: return
	nobody = false
	for p: Dictionary in _wanted():
		if p.who != null: continue
		var best := {}
		var bd := 14.0
		for m: Dictionary in crew.sailors:
			if not m.get("aboard", true) or m.has("fight") or (m.has("sw") and m.sw_do != "coil"): continue
			var d := (m.bp as Vector2).distance_to(p.a) + (1.5 if m.job == "lookout" else 0.0)
			if d < bd:
				bd = d
				best = m
		if best.is_empty(): continue
		if _send(best, p): return
		_idle = 0.5
	nobody = away == 0


func needed(p: Dictionary) -> bool:
	return (_sail_on and p.kind != "brace") or (_brace_on and p.kind == "brace" and p.get("run", false))


func _wanted() -> Array:
	var out: Array = []
	if _sail_on:
		out.append_array(places.filter(func(p: Dictionary) -> bool: return p.kind == "mast"))
		out.append_array(places.filter(func(p: Dictionary) -> bool: return p.kind == "sheet"))
	if _brace_on:
		var b := places.filter(func(p: Dictionary) -> bool: return p.kind == "brace")
		if b.is_empty(): b = places.filter(func(p: Dictionary) -> bool: return p.kind == "sheet")
		# (those with most to take in)
		var r := _ropes()
		for p: Dictionary in b:
			var rp: Dictionary = r._ropes[p.rope]
			p.loose = float(rp.rest) - (rp.la as Vector3).distance_to(rp.lb) * float(rp.give)
			p.run = p.who != null
		b.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.loose) > float(y.loose))
		b = b.slice(0, 2)
		for p: Dictionary in b: p.run = true          # (the others stay at it)
		out.append_array(b)
	return out


func _send(m: Dictionary, p: Dictionary) -> bool:
	if m.has("sw"): release(m)
	if m.mode == "walk": m.station = m.next_station
	var was: Dictionary = m.station
	var st := {"job": "ropes", "a": p.a, "b": p.a, "face": p.face, "who": null}
	if not crew._walk_to(m, st): return false
	m.sw_quiet = was
	m.sw = p
	m.sw_do = "haul"
	m.sw_t = 0.0
	p.who = m
	return true


func release(m: Dictionary) -> void:
	if not m.has("sw"): return
	m.sw.who = null
	m.erase("sw")
	m.work_t = randf_range(crew.WORK_MIN, crew.WORK_MAX)
	var home: Dictionary = m.sw_quiet
	m.erase("sw_quiet")
	if m.mode == "walk": m.station = m.next_station
	var to: Array = [home] if home.who == null or is_same(home.who, m) else []
	to.append_array(crew.stations.filter(func(st: Dictionary) -> bool: return st.who == null and not is_same(st, home)))
	for st: Dictionary in to: if crew._walk_to(m, st): return
	# (no way to any of them just now: he waits where he is, and tries again in a while)
	crew._take_station(m, {"job": "idle", "a": m.bp, "b": m.bp, "face": (m.node as Node3D).rotation.y, "who": null})
	m.work_t = 3.0


func release_all() -> void:
	for m: Dictionary in crew.sailors: if m.has("sw"): release(m)


# ------------------------------------------------------------------ what he does there
func act(m: Dictionary, delta: float) -> void:
	var p: Dictionary = m.sw
	var t: float = crew._t + float(m.offset)
	if m.mode == "walk":
		if not needed(p):                                   # (called off before he got there)
			release(m)
			return
		if (m.path as Array).is_empty(): m.path = [p.a]
		crew._follow(m, m.path, RUN, delta)
		CharacterRig.walk_pose(m, float(m.wphase), float(m.get("gait_amt", 1.0)), t, true)
		crew.on_rungs(m)
		m.sw_t = float(m.sw_t) + delta
		if (m.path as Array).is_empty() or (m.bp as Vector2).distance_to(p.a) < 0.10: 
			m.path.clear()
			crew._take_station(m, m.next_station)
			m.sw_t = 0.0
		elif float(m.sw_t) > 9.0: release(m)                # (somebody is in the way, and stays there)
		return
	var node: Node3D = m.node
	if (m.bp as Vector2).distance_to(p.a) > 0.05:
		var on := (m.bp as Vector2).move_toward(p.a, 0.5 * delta)
		if crew.space.at(on) > 0: m.bp = on
	node.rotation.y = lerp_angle(node.rotation.y, float(p.face), minf(1.0, delta * 7.0))
	m.sw_t = float(m.sw_t) + delta
	if m.sw_do == "haul":
		if not needed(p):
			if float(m.sw_t) > 1.0:
				m.sw_do = "belay"
				m.sw_t = 0.0
		else: m.sw_t = maxf(float(m.sw_t), 1.5)
	elif needed(p):
		m.sw_do = "haul"
		m.sw_t = 0.0
	elif m.sw_do == "belay" and float(m.sw_t) > BELAY:
		m.sw_do = "coil"
		m.sw_t = 0.0
	elif m.sw_do == "coil" and float(m.sw_t) > COIL + 2.0 * fposmod(float(m.offset), 1.0):
		release(m)
		return
	match m.sw_do:
		"belay": _belay(m, p, t)
		"coil": TownPoses.act(m, "coil", t)
		_:
			if p.kind != "mast": _rope(m, p, t)
			elif _up: _sway(m, t)
			else:
				TownPoses.act(m, "haul", t * 1.25)
				crew._halyard(m)
	CharacterRig.ease_in(m, delta, 14.0)


## Hoisting: both hands high, and down with all his weight; the whole watch on the same beat.
func _sway(m: Dictionary, t: float) -> void:
	var down := smoothstep(0.0, 0.55, beat) - smoothstep(0.66, 1.0, beat)
	CharacterRig.stand_pose(m, t, Vector3.ZERO, Vector3.ZERO, 0.3, 0.3, Vector3(lerpf(-0.06, 0.20, down), 0.06, 0), Vector3(lerpf(0.30, -0.08, down), 0, 0), 0.10 * down)
	var hi := Vector3(0.02, lerpf(1.86, 1.12, down), lerpf(-0.30, -0.34, down))
	var lo := Vector3(0.02, lerpf(1.62, 0.90, down), lerpf(-0.30, -0.33, down))
	TownPoses.hand(m, "L", hi, Vector3(0.7, -1.0, 0.1))
	TownPoses.hand(m, "R", lo, Vector3(0.7, -1.0, 0.1))
	CharacterRig.hand(m, "LR", "rope")
	crew._halyard(m, hi)


## At a sheet or a brace: hand over hand along the rope itself, where it comes down to its pin.
func _rope(m: Dictionary, p: Dictionary, t: float) -> void:
	var c := t * (3.1 if p.kind == "brace" else 2.7)
	CharacterRig.stand_pose(m, t, Vector3.ZERO, Vector3.ZERO, 0.4, 0.4, Vector3(0.05 + 0.05 * sin(c * 2.0), 0.16 * sin(c), 0), Vector3(0.12, 0, 0), 0.05 + 0.03 * sin(c * 2.0))
	var rp: Dictionary = _ropes()._ropes[p.rope]
	var pin: Vector3 = rp.la if p.low_a else rp.lb
	var dir := ((rp.lb if p.low_a else rp.la) as Vector3 - pin).normalized()
	for k in 2:
		var u := sin(c + PI * k)
		var s: float = maxf(0.12, float(p.s) + 0.17 * u)
		crew._grasp(m, "LR"[k], pin + dir * s, dir, 0.020, 0.6)
		CharacterRig.hand(m, "LR"[k], "rope" if cos(c + PI * k) < 0.0 else "cup")


## Made fast: turns of it round the pin, over and under.
func _belay(m: Dictionary, p: Dictionary, t: float) -> void:
	var n: Node3D = m.node
	var at: Vector3 = n.transform.affine_inverse() * (p.pin as Vector3)
	var low := clampf(1.15 - at.y, 0.0, 0.9)
	CharacterRig.stand_pose(m, t, Vector3.ZERO, Vector3.ZERO, 0.4, 0.4, Vector3(-0.12 - 0.62 * low, 0.05 * sin(t * 4.0), 0), Vector3(-0.30, 0, 0), 0.02 + 0.22 * low)
	var a := t * 6.0
	TownPoses.hand(m, "L", at + Vector3(-0.07, -0.05, 0.06))
	TownPoses.hand(m, "R", at + Vector3(0.06 * sin(a), 0.10 * sin(a * 0.5), 0.07 + 0.03 * cos(a)))
	CharacterRig.hand(m, "L", "grip")
	CharacterRig.hand(m, "R", "rope")
	if p.kind == "mast": crew._halyard(m, at + Vector3(0, 0.05, 0.04))
