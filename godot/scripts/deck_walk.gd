class_name DeckWalk
extends RefCounted
## Stage 2.38: the captain away from the helm: about the deck on his own feet, over the rail and up the ratlines into the top (the crow's nest) and down again. Crew owns one and lets it
## move the captain while `on`; scripts/main.gd says which way he is to go (`input`, seen from the camera, whose yaw against the ship's head is `yaw`). Everything is reckoned in the
## model's space, so that he goes with the ship however she rolls; where he may set foot is DeckSpace's business, and the shrouds and tops are those the topmen use (Aloft).

const WALK := 1.7
const RUN := 3.4
const CLIMB := 1.05                    # m/s up the shrouds (he is in more of a hurry than the topmen)

var crew: Node3D
var on := false
var mode := "deck"                     # deck, over (the rail), climb, rim (into the top), top
var input := Vector2.ZERO
var yaw := 0.0
var run := false
var going_back := false                # to the helm, by himself
var _path: Array = []
var _up := true
var _u := 0.0
var _s := 0.0
var _s_top := 0.0
var _way := {}
var _top := {}
var _speed := 0.0
var _left := Vector3.ZERO                # where he stood in the top, and which way he looked, when he set about coming down
var _left_facing := Quaternion.IDENTITY
var _phase := 0.0
var _t := 0.0


func _init(c: Node3D) -> void:
	crew = c


func leave() -> void:
	on = true
	mode = "deck"
	going_back = false
	input = Vector2.ZERO
	var n: Node3D = crew.captain.node
	var p: Vector2 = crew.space.nearest(Vector2(n.position.x, n.position.z), 1, 2.5)
	n.position = _deck(p)


## At once, wherever he is (a fight, a wreck, the ship in port).
func stop() -> void:
	if not on: return
	on = false
	going_back = false
	mode = "deck"
	var n: Node3D = crew.captain.node
	n.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(crew.captain.scale)), crew._stand_home)


func call_back() -> void:
	going_back = true
	_path = []


func aloft() -> bool:
	return on and mode != "deck"


func in_top() -> bool:
	return on and mode == "top"


func at() -> Vector2:
	var p: Vector3 = crew.captain.node.position
	return Vector2(p.x, p.z)


func near_helm() -> bool:
	return mode == "deck" and at().distance_to(Vector2(crew._stand_home.x, crew._stand_home.z)) < 2.6


## The shrouds he could go up from where he stands, if there is a top over them: [way, top] or [].
func shrouds() -> Array:
	if crew.aloft == null or mode != "deck": return []
	var best: Array = []
	var bd := 1.9
	for w: Dictionary in crew.aloft._ways:
		var top := top_of(w)
		if top.is_empty(): continue
		var d: float = (w.foot as Vector2).distance_to(at())
		if d < bd and crew.aloft._tops.has(top):
			bd = d
			best = [w, top]
	return best


func top_of(w: Dictionary) -> Dictionary:
	for top: Dictionary in crew.aloft._tops:
		var a: Vector3 = w.a
		if Vector2(a.x - top.at.x, a.z - top.at.z).length() < float(top.r) + 1.3 and top.at.y > w.b.y + 3.5 and top.at.y < a.y + 2.5: return top
	return {}


## Has she a top he can get into at all?
func has_top() -> bool:
	return crew.aloft != null and crew.aloft._ways.any(func(w: Dictionary) -> bool: return not top_of(w).is_empty())


func prompt() -> String:
	if not on or going_back: return ""
	if mode == "top": return "F  —  Climb down to the deck      E  —  Back to the helm"
	if mode != "deck": return ""
	var s := shrouds()
	if not s.is_empty(): return "F  —  Climb the shrouds to the crow's nest" if not crew.aloft._cast_off(s[0]) else "The shrouds on this side are cast off for the sail: try the other"
	return ""


## F. What to tell him, if anything.
func act() -> String:
	if mode == "top":
		_up = false
		_u = 1.0
		_left = crew.captain.node.position
		_left_facing = crew.captain.node.basis.get_rotation_quaternion()
		mode = "rim"
		return ""
	var s := shrouds()
	if s.is_empty(): return ""
	if crew.aloft._cast_off(s[0]): return "The shrouds on this side are cast off while the sail lies over them. The other side is standing."
	_way = s[0]
	_top = s[1]
	_up = true
	_u = 0.0
	_s = _way.low
	var rise: float = (_way.a as Vector3).y - (_way.b as Vector3).y
	_s_top = clampf((float(_top.at.y) - 1.75 - (_way.b as Vector3).y) / maxf(0.5, rise) * float(_way.long), float(_way.low) + 0.5, float(_way.long) - 0.9)
	mode = "over"
	return ""


func _deck(p: Vector2) -> Vector3:
	return Vector3(p.x, crew.space.height(p, crew.deck_height(p.y)), p.y)


func update(delta: float) -> void:
	_t += delta
	var m: Dictionary = crew.captain
	if not _way.is_empty() and mode in ["over", "climb", "rim"] and _way.ropes: (_way.ropes as Node3D).visible = true      # (nobody casts off the shrouds he is on)
	if going_back and mode == "top": act()
	match mode:
		"deck": _on_deck(m, delta)
		"over":
			_u = clampf(_u + (delta if _up else -delta) / 2.2, 0.0, 1.0)
			crew.aloft._over(m, _way, _u, _t)
			if _up and _u >= 1.0: mode = "climb"
			elif not _up and _u <= 0.0:
				mode = "deck"
				m.node.transform = Transform3D(Basis(Vector3.UP, m.node.rotation.y).scaled(Vector3.ONE * float(m.scale)), _deck(_way.foot))
		"climb":
			_s = move_toward(_s, _s_top if _up else float(_way.low), CLIMB * delta)
			crew.aloft._climb(m, _way, _s, _t)
			if _up and _s >= _s_top:
				mode = "rim"
				_u = 0.0
			elif not _up and _s <= float(_way.low):
				mode = "over"
				_u = 1.0
		"rim": _over_rim(m, delta)
		"top": _in_top(m, delta)


func _on_deck(m: Dictionary, delta: float) -> void:
	var n: Node3D = m.node
	var p := at()
	var want := Vector2.ZERO
	var quick := RUN if run else WALK
	if going_back:
		var home := Vector2(crew._stand_home.x, crew._stand_home.z)
		if input.length() > 0.3 and p.distance_to(home) > 1.5:              # (he has thought better of it)
			going_back = false
		else:
			if _path.is_empty(): _path = crew.space.way(p, crew.space.nearest(home, 1), [], [])
			while not _path.is_empty() and p.distance_to(_path[0]) < 0.12: _path.pop_front()
			if _path.is_empty() or p.distance_to(home) < 0.5:
				on = false
				going_back = false
				return
			want = ((_path[0] as Vector2) - p).normalized()
			quick = RUN
			m.bp = p                                                      # (Stage 2.43: and if something keeps him from it)
			if Unstuck.busy(m):
				var s: Dictionary = Unstuck.step(m, delta, crew._bodies, crew._on_deck)
				p = m.bp
				n.position = _deck(p)
				n.rotation = Vector3(0, lerp_angle(n.rotation.y, atan2(-(s.face as Vector2).x, -(s.face as Vector2).y), minf(1.0, delta * 6.0)), 0)
				_phase += CharacterRig.steps(m, s.went, absf(s.went) / maxf(delta, 0.001))
				CharacterRig.walk_pose(m, _phase, 0.75 if absf(s.went) > 0.0 else 0.0, _t)
				if s.done: _path = []
				_speed = 0.0
				return
			if Unstuck.watch(m, delta) and not Unstuck.begin(m, _path[0]):
				var to: Vector2 = Unstuck.landing(m, _path, crew._bodies, func(q: Vector2) -> bool: return crew.space.at(q) > 0)
				Unstuck.reset(m)
				_path = []
				if to != Vector2.INF:
					n.position = _deck(to)
					return
	else: want = input.limit_length(1.0).rotated(-yaw)
	_speed = lerpf(_speed, quick * want.length(), minf(1.0, delta * 9.0))
	if want.length() < 0.05 and _speed < 0.05: _speed = 0.0
	var dir := want.normalized() if want.length() > 0.05 else Vector2(-sin(n.rotation.y), -cos(n.rotation.y))
	var rough: float = 0.6 if crew.space.at(p) == 1 else 1.0
	var rise := (_deck(p + dir * 0.12).y - _deck(p - dir * 0.12).y) / 0.24            # (a ladder from one deck to the next: a rung at a time)
	var ladder := absf(rise) > 0.9 and absf(rise) < 12.0
	if ladder: rough = 1.25 / absf(rise) / maxf(0.5, _speed)
	var left := _speed * rough * delta
	var gone := 0.0
	while left > 0.0001:                                                   # (by short steps, along whatever he comes up against)
		var step := minf(left, 0.05)
		left -= step
		var q := p + dir * step
		if not _free(q, p):
			var on := _to_ladder(p, dir, step)
			if on != Vector2.INF:
				gone += step
				p = on
				continue
			var sx := Vector2(q.x, p.y)
			var sz := Vector2(p.x, q.y)
			if absf(dir.x) > 0.15 and _free(sx, p): q = sx
			elif absf(dir.y) > 0.15 and _free(sz, p): q = sz
			else: break
		gone += p.distance_to(q)
		p = q
	if gone < 0.3 * _speed * rough * delta: _speed *= 0.8
	var y := _deck(p).y
	n.position = Vector3(p.x, y if absf(y - n.position.y) > 1.2 else lerpf(n.position.y, y, minf(1.0, delta * 14.0)), p.y)
	var face := yaw if crew.pov_hidden and not going_back else atan2(-dir.x, -dir.y)
	if ladder and rise < 0.0 and not crew.pov_hidden: face = wrapf(face + PI, -PI, PI)       # (down it backwards)
	if want.length() > 0.05 or crew.pov_hidden: n.rotation = Vector3(0, lerp_angle(n.rotation.y, face, minf(1.0, delta * 9.0)), 0)
	else: n.rotation = Vector3(0, n.rotation.y, 0)
	var v := gone / maxf(delta, 0.0001)
	_phase += CharacterRig.steps(m, gone, v)
	if ladder:
		_phase += absf(rise) * gone * 5.0
		CharacterRig.walk_pose(m, _phase, 0.6, _t)
		crew.on_rungs(m, _phase)
	else: CharacterRig.walk_pose(m, _phase, clampf(v / 1.2, 0.0, 1.0), _t, v > 2.6)
	m.wphase = _phase


## Stage 2.87: he makes for a ladder and is a hand's breadth to one side of it: he finds the middle of it by himself.
func _to_ladder(p: Vector2, dir: Vector2, step: float) -> Vector2:
	if absf(dir.y) < 0.35: return Vector2.INF
	for l: Array in crew.space.ladders:
		if l.size() < 7 or absf(p.x - float(l[0])) > 0.55 or absf(p.x - float(l[0])) < 0.02: continue
		var end: float = l[1] if dir.y > 0.0 else l[2]
		if (end - p.y) * dir.y < -0.1 or absf(end - p.y) > 0.5: continue
		var q := Vector2(move_toward(p.x, float(l[0]), step), p.y)
		if _free(q, p): return q
	return Vector2.INF


## Room for him there: the deck, and nobody in the way (somebody he is already touching doesn't hold him fast).
func _free(q: Vector2, from: Vector2) -> bool:
	if crew.space.at(q) == 0: return false
	for o: Dictionary in crew._bodies:
		if is_same(o, crew.captain): continue
		var d := (o.bp as Vector2).distance_to(q)
		if d < 0.36 and d < (o.bp as Vector2).distance_to(from): return false
	return true


## From the shrouds out round the edge of the top and in over its rim.
func _over_rim(m: Dictionary, delta: float) -> void:
	_u = clampf(_u + (delta if _up else -delta) / 2.4, 0.0, 1.0)
	var n: Node3D = m.node
	var c: Vector3 = _top.at
	var r: float = _top.r
	var f: Transform3D = crew.aloft._frame(m, _way, _s_top)
	var d := Vector3(f.origin.x - c.x, 0, f.origin.z - c.z).normalized()
	var pts := [f.origin, c + d * (r * 1.22) + Vector3(0, -0.85, 0), c + d * (r * 1.12) + Vector3(0, 0.42, 0), c + d * r * 0.62 if _up else _left]
	var k := _u * 3.0
	var i := mini(2, int(k))
	var e := smoothstep(0.0, 1.0, k - i)
	var inward := Basis(Vector3.UP, atan2(d.x, d.z))
	var turn := f.basis.get_rotation_quaternion().slerp(inward.get_rotation_quaternion(), smoothstep(0.0, 0.5, _u))
	if not _up: turn = turn.slerp(_left_facing, smoothstep(0.7, 1.0, _u))
	n.transform = Transform3D(Basis(turn).scaled(Vector3.ONE * float(m.scale)), (pts[i] as Vector3).lerp(pts[i + 1], e))
	var bend := sin(PI * _u)
	CharacterRig.pose(m, Vector3(1.9, 0, 0.2), Vector3(1.9, 0, -0.2), 0.35 + 0.9 * bend, 0.2 + 0.5 * absf(sin(TAU * _u)), Vector3(-0.35 * bend, 0, 0), Vector3(0.1, 0, 0), 0.0, -0.4 - 1.0 * bend, -0.3 - 0.7 * absf(sin(TAU * _u)), 0.4, 0.4, false)
	var x := Vector3.UP.cross(d) * 0.21
	var rim := c + d * r * 1.04 + Vector3(0, 0.70, 0)
	if _u < 0.88:
		crew._bend_arm(m, "L", rim - x, "rung")
		crew._bend_arm(m, "R", rim + x, "rung")
	if _up and _u >= 1.0:
		mode = "top"
		n.transform = Transform3D(inward.scaled(Vector3.ONE * float(m.scale)), pts[3])
	elif not _up and _u <= 0.0: mode = "climb"


## Round the masthead, as far as the rim.
func _in_top(m: Dictionary, delta: float) -> void:
	var n: Node3D = m.node
	var c: Vector3 = _top.at
	var r: float = _top.r
	var q := Vector2(n.position.x - c.x, n.position.z - c.z)
	var want := input.limit_length(1.0).rotated(-yaw)
	var was := q
	q += want * 0.95 * delta
	for o: Dictionary in crew.aloft.men:                                      # (the lookout has the other side of the mast)
		if o.job == "lookout" and is_same(o.top, _top):
			var l := Vector2(o.node.position.x - c.x, o.node.position.z - c.z)
			if l.distance_to(q) < 0.42: q = l + (q - l).normalized() * 0.42
			if l.distance_to(q) < 0.75 and o.act != "round":                      # (who makes room for him)
				o.act = "round"
				o.to = clampf(float(o.ang) + (1.4 if angle_difference(atan2(q.x, q.y), float(o.ang)) >= 0.0 else -1.4), -2.4, 2.4)
				o.left = 30.0
	var lo := minf(0.40, r * 0.45)
	if q.length() < lo: q = (q.normalized() if q.length() > 0.01 else Vector2(0, 1)) * lo
	q = q.limit_length(maxf(lo + 0.02, r * 0.76))
	n.position = Vector3(c.x + q.x, c.y, c.z + q.y)
	var go := was.distance_to(q)
	if crew.pov_hidden: n.rotation = Vector3(0, lerp_angle(n.rotation.y, yaw, minf(1.0, delta * 9.0)), 0)
	else: n.rotation = Vector3(0, lerp_angle(n.rotation.y, atan2(-want.x, -want.y) if go > 0.1 * delta else atan2(-q.x, -q.y), minf(1.0, delta * 5.0)), 0)
	_phase += CharacterRig.steps(m, go, 0.9)
	if go > 0.1 * delta: CharacterRig.walk_pose(m, _phase, 1.0, _t)
	else:
		CharacterRig.stand_pose(m, _t, Vector3(0.7, 0, 0.2), Vector3(0.7, 0, -0.2), 0.3, 0.3, Vector3(-0.10, 0, 0), Vector3(0.02, 0.5 * sin(_t * 0.4), 0))
		var out := q.normalized()
		var rim := c + Vector3(out.x, 0, out.y) * r * 1.02 + Vector3(0, 0.68, 0)
		if (rim - n.position).length() < 1.0:
			var x := n.basis.x.normalized() * 0.23
			crew._bend_arm(m, "L", rim - x, "top")
			crew._bend_arm(m, "R", rim + x, "top")
