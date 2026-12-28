class_name Helmsman
extends Node
## Stage 2.38: somebody else at the helm. While the captain is about the deck (DeckWalk), the officer who steers best (Officers.helm_role) sails the ship: on the course she had, or, once a
## destination is set (Game.destination: from the World Map or the officers' screen), along the same sea roads the merchants use (Merchants._leg: A* over the routing grid, drawn taut), tacking
## where the wind is foul, keeping off the land and out of other ships' way, with the oars out in a calm if she has any. He works her only through what the captain himself has: the helm, the
## order to the sails, the oars. How true a course he keeps goes by his skill. Off the port he heaves to and says so.

signal told(text: String)
signal at_port(p: Dictionary)          # Stage 2.44: he has brought her to the port he was to make for: she is to be docked

const THINK := 0.25                    # seconds between looks round
const WANDER := [0.20, 0.09, 0.05, 0.02, 0.0]      # radians either side of the course, by skill
const NEAR_PORT := 58.0                # so near the port's ring she is brought to (the captain can dock at 70)

var ship: Ship
var on := false
var state := ""                        # course (no destination), route, arrived, waiting, lost
var course := 0.0                      # the heading he was given
var path := PackedVector2Array()
var at := 0
var wind_ahead := false                # she is beating to windward
var _for := ""                         # the port `path` leads to
var _t := 0.0
var _think := 0.0
var _plan_cd := 0.0
var _see_cd := 0.0
var _want := 0.0                       # the heading he steers now
var _tack := 0.0
var _boxed := 0.0
var _stuck := 0.0
var _mark := Vector2.ZERO
var _others: Array = []
var tactics := MateTactics.new()        # Stage 2.44: what he does about an enemy
var _before := ""                       # what he was doing when they came


func who() -> Dictionary:
	var r := Officers.helm_role()
	return Officers.aboard(r) if r != "" else {}


func skill() -> int:
	return clampi(int(who().get("skill", 1)), 1, 5)


func _ready() -> void:
	tactics.ship = ship
	tactics.told.connect(func(t: String) -> void: told.emit(t))


func take() -> void:
	on = true
	course = ship.heading
	_want = course
	_stuck = 0.0
	_boxed = 0.0
	_mark = _pos()
	state = "course"
	_for = ""
	path = PackedVector2Array()
	_plan_cd = 0.0
	_think = 0.0


func give_back() -> void:
	on = false
	tactics.mode = ""
	ship.turn_input = 0.0


## To make for another port, or ("") for none.
func set_destination(id: String) -> void:
	Game.destination = id
	_for = ""
	path = PackedVector2Array()
	_plan_cd = 0.0
	if on:
		course = ship.heading
		state = "course"


func _pos() -> Vector2:
	return Vector2(ship.position.x, ship.position.z)


## The round of the world has been gone about by dx (main.gd, _wrap_player).
func shift(dx: float) -> void:
	for i in path.size(): path[i] += Vector2(dx, 0.0)
	_mark.x += dx


## Metres still to go (INF without a way).
func left() -> float:
	if path.is_empty() or at >= path.size(): return INF
	var d := _pos().distance_to(path[at])
	for k in range(at + 1, path.size()): d += path[k - 1].distance_to(path[k])
	return d


func status() -> String:
	var o := who()
	var name_ := "%s %s" % [String(Officers.info(o.role).name), o.name] if not o.is_empty() else "Nobody"
	if o.is_empty(): return "Nobody has the helm: she lies as she is"
	match state:
		"route":
			var p := World.port_by_id(Game.destination)
			var d := left()
			var kn := maxf(ship.speed, 4.0)
			var days := d / kn * Settings.sea_clock() / 1440.0
			return "%s has the helm  ·  for %s, %s%s" % [name_, p.name, _far(d), "" if d == INF else ("  ·  about %s" % _long(days))] + ("  ·  beating to windward" if wind_ahead else "")
		"arrived": return "%s has the helm  ·  hove to off %s" % [name_, World.port_by_id(Game.destination).name]
		"fight": return "%s has the helm  ·  %s" % [name_, {"run": "running from the enemy", "guns": "standing off, broadside to them", "board": "closing, to board"}.get(tactics.mode, "")]
		"waiting": return "%s has the helm  ·  waiting for room to pass" % name_
		"lost": return "%s has the helm  ·  sees no way there by sea; keeps the course" % name_
	return "%s has the helm  ·  keeps the course" % name_


static func _far(d: float) -> String:
	return "" if d == INF else ("%d m" % (roundi(d / 10.0) * 10) if d < 1000.0 else "%.1f km" % (d / 1000.0))


static func _long(days: float) -> String:
	if days < 0.12: return "an hour or two"
	if days < 1.0: return "%d hours" % roundi(days * 24.0)
	return "a day" if days < 1.5 else "%d days" % roundi(days)


func steer(delta: float) -> void:
	if not on or ship.docked or ship.wrecked or ship.held: return
	_t += delta
	_think -= delta
	_plan_cd -= delta
	_see_cd -= delta
	if who().is_empty():                       # (left lying to, with nobody at the helm)
		ship.sail = 0
		ship.turn_input = 0.0
		return
	if _think <= 0.0:
		_think = THINK
		_look()
	var w: float = WANDER[skill() - 1]
	var to := _want + w * (sin(_t * 0.23) * 0.6 + sin(_t * 0.087 + 1.7) * 0.4)
	var e := angle_difference(ship.heading, to)
	var helm := clampf(e * 1.9 - ship.yaw_rate * 5.0, -1.0, 1.0)
	var u := clampf((helm - ship.helm) * 6.0, -1.0, 1.0)
	ship.turn_input = u if absf(u) > 0.01 else 0.01 * (signf(ship.helm) if ship.helm != 0.0 else 1.0)


func _look() -> void:
	if _fight(): return
	var pos := _pos()
	if Game.destination != "" and state in ["course", "waiting", "route"] and (_for != Game.destination or path.is_empty()) and _plan_cd <= 0.0: _plan()
	var want := course
	var reach := INF
	if state in ["route", "waiting"] and not path.is_empty():
		while at < path.size() - 1 and pos.distance_to(path[at]) < 45.0 + ship.length: at += 1
		if _see_cd <= 0.0:                                    # (the next mark in clear sight, or this one no longer?)
			_see_cd = 2.0
			if at < path.size() - 1 and pos.distance_to(path[at]) < 4000.0 and Merchants._clear_line(pos, path[at + 1]): at += 1
			elif pos.distance_to(path[at]) > 150.0 and pos.distance_to(path[at]) < 6000.0 and not Merchants._clear_line(pos, path[at]) and _plan_cd <= 0.0: _plan()
		reach = left()
		if _there(pos):
			state = "arrived"
			var p := World.port_by_id(Game.destination)
			if Renown.refuses(p.nation): told.emit("Off %s, Captain, but they'll not let us in. We are hove to." % p.name)
			else:                                             # (Stage 2.44: he brings her in himself)
				at_port.emit(p)
				return
		want = atan2(-(path[at].x - pos.x), -(path[at].y - pos.y))
		var drift := ship.drift                               # (allowing for the current)
		if ship.speed > 2.0 and drift.length() > 0.2:
			var across := drift.dot(Vector2(-cos(want), sin(want)))
			want -= clampf(asin(clampf(across / ship.speed, -0.5, 0.5)), -0.5, 0.5)
	if state == "arrived":
		ship.sail = 0
		if ship.rowing: ship.rowing = false
		_want = ship.heading
		if not _there(pos, 160.0): state = "route"            # (carried off again)
		return
	# is she getting anywhere?
	_stuck += THINK
	if _mark.distance_to(pos) > 25.0:
		_mark = pos
		_stuck = 0.0
	_near()
	var picked := _pick(want, minf(reach, 9999.0))
	if picked == INF:
		_boxed += THINK
		if state == "route": state = "waiting"
		if _boxed > 5.0: picked = _openest()
	elif state == "waiting": state = "route"
	if picked != INF:
		_want = picked
		if state != "waiting": _boxed = 0.0
	# sails and oars
	if ship.undermanned: return
	var order := 3 if World.storm < 0.75 else 2
	if state == "course": order = ship.sail if picked != INF and _boxed <= 0.0 else 0
	elif state == "lost": order = ship.sail
	elif state == "waiting": order = 1 if _boxed > 5.0 else 0
	elif reach < 90.0 + ship.length: order = 1
	elif reach < 320.0: order = 2
	if absf(angle_difference(ship.heading, _want)) > 1.2 and state != "course" and ship.speed > ship.max_speed * 0.5: order = mini(order, 2)
	ship.sail = order
	if ship.oar_speed > 0.0 and state != "course":
		var by_sail: float = ship.max_speed * Ship.sail_efficiency(ship.rig, angle_difference(ship._wind.x, _want)) * ship._wind.y
		if not ship.rowing and ship.stamina > 0.7 and (by_sail < ship.oar_speed * 0.7 or _stuck > 20.0): ship.rowing = true
		elif ship.rowing and (ship.stamina < 0.08 or by_sail > ship.oar_speed * 1.1 and _stuck < 5.0): ship.rowing = false


## Stage 2.44: an enemy is after us (MateTactics): true if that is what he is about now.
func _fight() -> bool:
	if not tactics.look():
		if state == "fight":                                  # they are gone: back to what he was about
			state = "course"                                  # (with a destination he looks for the way there afresh)
			_for = ""
			_plan_cd = 0.0
			path = PackedVector2Array()
			if _before != "course": course = ship.heading
			told.emit("“That's the last of them, Captain. I'll put her back on her course.”")
		return false
	if state != "fight":
		_before = state
		state = "fight"
	var o := tactics.orders(THINK)
	_near()
	if not o[2]: _others = _others.filter(func(x: Array) -> bool: return (x[0] as Vector2).distance_to(tactics.foe.pos) > 1.0)          # (her he means to touch)
	var picked := _pick(o[0], 9999.0) if tactics.mode != "board" or _pos().distance_to(tactics.foe.pos) > 90.0 else float(o[0])
	if picked == INF: picked = _openest()
	if picked != INF: _want = picked
	if not ship.undermanned:
		ship.sail = o[1]
		if ship.oar_speed > 0.0: ship.rowing = bool(o[3]) and ship.stamina > (0.05 if ship.rowing else 0.4)
	return true


func _there(pos: Vector2, more := 0.0) -> bool:
	var p := World.port_by_id(Game.destination)
	if p.is_empty(): return false
	return pos.distance_to(Vector2(p.ring[0], p.ring[1])) < NEAR_PORT + more or (at >= path.size() - 1 and not path.is_empty() and pos.distance_to(path[path.size() - 1]) < 50.0 + more)


## The way there, from where she is.
func _plan() -> void:
	_plan_cd = 20.0
	var p := World.port_by_id(Game.destination)
	if p.is_empty(): return
	var roads := Merchants.roads(p)
	path = Merchants._leg(_pos(), roads, 0.0)
	at = 1
	_for = Game.destination
	if path.size() < 2:
		state = "lost"
		told.emit("I know of no way by sea to %s from here, Captain. I shall keep her as she goes." % p.name)
		return
	var ring := Vector2(p.ring[0], p.ring[1])                  # (from the roads in to the berth, if it can be seen from there)
	var last: Vector2 = path[path.size() - 1]
	ring.x = last.x + World.wrap_dx(ring.x - last.x)
	if Merchants._clear_line(last, ring): path.append(ring)
	state = "route"


## The best heading to make good `want`: as near it as the wind and what lies ahead allow. INF if nothing is clear.
func _pick(want: float, reach: float) -> float:
	var w := ship._wind
	var list: Array = []
	var direct := Ship.sail_efficiency(ship.rig, angle_difference(w.x, want))
	for k in range(-11, 12):
		var off := k * 0.17
		var h := wrapf(want + off, -PI, PI)
		var rel := angle_difference(w.x, h)
		var go: float = Ship.sail_efficiency(ship.rig, rel) * maxf(0.1, w.y) if state != "course" else 1.0
		if ship.rowing and ship.max_speed > 0.0: go = maxf(go, ship.oar_speed / ship.max_speed)
		elif ship.rowing or ship.max_speed <= 0.0: go = 1.0
		var worth := go * cos(off) - 0.02 * absf(off)
		if absf(rel) > 1.2 and signf(rel) == _tack: worth += 0.15                  # (he doesn't go about for nothing)
		if absf(angle_difference(h, _want)) < 0.1: worth += 0.02
		list.append([worth, h, rel, off])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for c: Array in list.slice(0, 16):
		if _clear(c[1], reach):
			_tack = signf(c[2])
			wind_ahead = absf(c[3]) > 0.45 and direct < 0.4 and state == "route"
			return c[1]
	return INF


## Is the water clear that way for as far as matters?
func _clear(h: float, reach: float) -> bool:
	return _open(h, minf(ship.length * 0.6 + maxf(ship.speed, 3.0) * 9.0 + 45.0, maxf(reach, ship.length * 0.5 + 10.0))) == INF


## How far she could go on that heading before something is in the way (INF: nothing within d).
func _open(h: float, d: float) -> float:
	var f := Vector2(-sin(h), -cos(h))
	var pos := _pos()
	var n := maxi(3, int(d / 14.0))
	for k in range(1, n + 1):
		var x := d * k / n
		var p := pos + f * x
		var bow := p + f * ship.length * 0.5
		if World.height_at(bow.x, bow.y) > -1.8 or World.hull_blocked(p, h, ship.length + 6.0, ship.beam + 5.0): return x
		var secs := minf(x / maxf(ship.speed, 1.5), 9.0)
		for o: Array in _others:
			if Merchants._capsule_point_dist(o[0] + o[1] * secs, o[4], o[3], p, f, ship.length) < (ship.beam + float(o[2])) * 0.5 + 9.0 + ship.length * 0.25 + float(o[3]) * 0.2: return x
	return INF


func _openest() -> float:
	var best := INF
	var top := -1.0
	for k in 16:
		var h := wrapf(k * TAU / 16.0, -PI, PI)
		var o := minf(_open(h, 220.0), 221.0) - 12.0 * absf(angle_difference(ship.heading, h))
		if o > top:
			top = o
			best = h
	return best


func _near() -> void:
	_others.clear()
	var pos := _pos()
	for f: Dictionary in Merchants.fleets:
		if f.get("abstract", false): continue
		for s: Dictionary in f.ships:
			if (s.pos as Vector2).distance_squared_to(pos) > 160000.0 or (s.state == "sinking" and float(s.sink) > 0.6): continue
			var d := Vector2(-sin(s.heading), -cos(s.heading))
			if f.role == "escort" and ((s.pos as Vector2) - pos).dot(Vector2(-sin(ship.heading), -cos(ship.heading))) < ship.length * 0.6: continue
			_others.append([s.pos, d * float(s.speed), float(s.B), float(s.L), d])


# ------------------------------------------------------------------ the lookout
var _watch := 0.0
var _called := {}
var _open_sea := 0.0

## What the man at the masthead calls down. It goes by his eyes (Officers "sight"); a poor one can't tell what she is.
func watch(delta: float) -> void:
	_watch -= delta
	if _watch > 0.0: return
	_watch = 2.0
	var o := Officers.aboard("scout")
	if o.is_empty() or ship.docked or ship.wrecked: return
	var sight := Officers.effect("sight") * (1.0 - 0.5 * clampf(World.storm, 0.0, 1.0)) * (0.45 if Game.minutes < 330.0 or Game.minutes > 1170.0 else 1.0)
	var pos := _pos()
	for f: Dictionary in Merchants.fleets:
		var d: float = Merchants.lead_pos(f).distance_to(pos)
		if not f.role in ["pirate", "patrol"]: continue
		if d > sight * 1.4: _called.erase(f.id)
		if d > sight or _called.has(f.id) or f.get("remove", false): continue
		_called[f.id] = true
		var p: Vector2 = Merchants.lead_pos(f)
		var n: int = f.ships.size()
		var what := "a strange sail" if int(o.skill) <= 1 else (("a corsair" if n == 1 else "%d corsairs" % n) if f.role == "pirate" else ("a patrol" if n == 1 else "a patrol of %d" % n))
		told.emit("“Sail ho!  %s, %s, %s off.”  (%s, aloft)" % [what.substr(0, 1).to_upper() + what.substr(1), bearing(p), _far(d), o.name])
		return
	# land, after some time out of sight of it
	if _nearest_land(1200.0) == INF: _open_sea += 2.0
	else: _open_sea = 0.0
	if _open_sea > 60.0:
		var l := _nearest_land(sight)
		if l != INF:
			_open_sea = -240.0
			told.emit("“Land ho!  Ahead, %s off.”  (%s, aloft)" % [_far(l), o.name])


func _nearest_land(reach: float) -> float:
	var pos := _pos()
	for k in range(1, int(reach / 100.0) + 1):
		for a: float in [0.0, 0.3, -0.3]:
			var h := ship.heading + a
			if World.height_at(pos.x - sin(h) * k * 100.0, pos.y - cos(h) * k * 100.0) > 2.0: return k * 100.0
	return INF


## Where it lies from the ship, as a sailor would say.
func bearing(p: Vector2) -> String:
	var a := angle_difference(ship.heading, atan2(-(p.x - ship.position.x), -(p.y - ship.position.z)))
	var side := "to larboard" if a > 0.0 else "to starboard"
	a = absf(a)
	if a < 0.2: return "dead ahead"
	if a < 0.8: return "on the bow " + side
	if a < 2.0: return "abeam " + side
	if a < 2.9: return "on the quarter " + side
	return "astern"
