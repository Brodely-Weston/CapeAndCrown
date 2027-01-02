class_name BattleStations
extends RefCounted
## Stage 2.16: what the whole people of a crew (scripts/crew.gd) do in a fight, and only then.
##
## At a gun: a loader, a gunner and, at the heavier ones, a mate. Everything they do keeps time with the gun's own loading (ShipGuns.drill: 0 the moment it is
## fired .. 1 loaded), which is Combat's reload timer: it runs back; it is sponged, or its chamber knocked out; powder goes in; a ball is lifted from the pile and put in at
## the muzzle; it is rammed home; the gun is heaved out to the port again; the gunner primes the vent, blows on his match and holds it over the vent until the captain fires.
## Along the rails: the rest of them, weapon in hand. (Crossbows are for boarding, not for open water: Stage 2.35, scripts/boarding.gd.) By the helm the boatswain, pointing and bawling. From the hatch to the guns the powder boy with his keg.
## All of them duck when a broadside goes off or a ball strikes, and cheer when it is over.

const GUNS_MANNED := {true: 7, false: 2}          # on the player's own ship, on another's
const PILE := 5                                   # balls in the pile by a gun

static var _mats := {}


# ------------------------------------------------------------------ who goes where
## The posts for `n` whole people on this ship, the most wanted first: {job, at, yaw, gun (of ShipGuns._guns), side}.
static func posts(c: Node3D, n: int, whole: bool) -> Array:
	return _posts(c, n + 3, whole).filter(func(p: Dictionary) -> bool: return c.muster.can_reach(p.at)).slice(0, n)


static func _posts(c: Node3D, n: int, whole: bool) -> Array:
	var out: Array = []
	var guns := ShipGuns.on(c.get_parent())
	var sp: DeckSpace = c.space
	var helm := Vector2(c._stand_home.x, c._stand_home.z)
	if guns:
		var list: Array = guns.manned_first(helm)
		var crews := 0
		for g: Dictionary in list:
			if crews >= int(GUNS_MANNED[whole]) or out.size() + 2 > n: break
			var set_: Array = _gun_crew(c, guns, g, out).filter(func(p: Dictionary) -> bool: return c.muster.can_reach(p.at))
			if set_.is_empty(): continue
			out += set_
			crews += 1
		if out.size() + 1 <= n and crews > 0:
			out.append({"job": "powder", "at": c.muster.doors()[1 % c.muster.doors().size()], "yaw": 0.0})
	if n > out.size() + 1:
		var b := sp.nearest(helm + Vector2(0.9, -1.5), 2, 4.0)
		if _free(out, b, 0.6) and b.distance_to(helm) > 1.0 and sp.over(b) == 0: out.insert(mini(out.size(), 6), {"job": "boatswain", "at": b, "yaw": 0.0})
	# the rest along the rails, well apart, ready for whoever comes over them
	var rail: Array = c.muster.rail_places()
	var side := 1.0
	var tries := 0
	while out.size() < n and tries < rail.size() * 2:
		tries += 1
		for s: Dictionary in rail:
			if signf(s.at.x) != side or not _free(out, s.at, 1.15) or _in_the_way(guns, out, s.at): continue
			out.append({"job": "arms", "at": s.at, "yaw": -side * PI * 0.5, "low": s.get("low", false)})
			break
		side = -side
	if out.size() < n:                    # (no more room at the rails: wherever they can stand, weapon in hand)
		for gap: float in [1.0, 0.62]:
			for s: Dictionary in c.muster.anywhere():
				if out.size() < n and _free(out, s.at, gap) and not _in_the_way(guns, out, s.at): out.append({"job": "arms", "at": s.at, "yaw": s.yaw, "low": s.low})
	return out


static func _free(out: Array, p: Vector2, gap: float) -> bool:
	for o: Dictionary in out: if (o.at as Vector2).distance_to(p) < gap: return false
	return true


## Is this where a gun runs back, or its crew work?
static func _in_the_way(guns: ShipGuns, taken: Array, p: Vector2) -> bool:
	if guns == null: return false
	for g: Dictionary in guns.on_deck:
		var q: Vector3 = (g.rest as Transform3D).affine_inverse() * Vector3(p.x, (g.rest as Transform3D).origin.y, p.y)
		var manned: bool = taken.any(func(o: Dictionary) -> bool: return o.has("gun") and is_same(o.gun, g))
		if absf(q.x) < float(g.half) + (0.62 if manned else 0.30) and q.z > -0.3 and q.z < float(g.back) + float(g.run) + (0.75 if manned else 0.32): return true
	return false


static func _gun_crew(c: Node3D, guns: ShipGuns, g: Dictionary, taken: Array) -> Array:
	var sp: DeckSpace = c.space
	var t: Transform3D = g.rest
	var at := func(x: float, z: float) -> Vector2:
		var p := t * Vector3(x, 0.0, z)
		return Vector2(p.x, p.z)
	var ok := func(p: Vector2) -> bool: return sp.serves(p) and sp.over(p) < 2 and _free(taken, p, 0.55) and not guns.on_a_gun(p, g) and not c.rowers.any(func(m: Dictionary) -> bool: return (m.bp as Vector2).distance_to(p) < 0.52)
	var half: float = g.half
	var z_load: float = 0.5 if g.swivel else (float(g.back) * 0.5 + 0.1 if g.breech else 0.42)
	var side := 0.0
	for s: float in [1.0, -1.0]:
		if ok.call(at.call(s * (half + 0.32), z_load)) and (ok.call(at.call(-s * (half + 0.32), float(g.back) * 0.55)) or g.swivel):
			side = s
			break
	var tail: Vector2 = at.call(0.0, float(g.back) + 0.30)
	if side == 0.0:             # (too close to her neighbours for a loader: the gunner by himself, behind her)
		if not ok.call(tail) or g.swivel: return []
		return [{"job": "gunner", "at": tail, "yaw": _yaw(-t.basis.z), "gun": g, "side": 0.0}]
	var out: Array = [{"job": "loader", "at": at.call(side * (half + 0.32), z_load), "yaw": _yaw(-t.basis.x * side), "gun": g, "side": side},
		{"job": "gunner", "at": tail if g.swivel else at.call(-side * (half + 0.32), float(g.back) * 0.55), "yaw": _yaw(-t.basis.z if g.swivel else t.basis.x * side), "gun": g, "side": side}]
	if g.swivel and not ok.call(tail): return []
	if int(Guns.gun(g.kind).lb) >= 6 and not g.swivel:
		var p: Vector2 = at.call(side * 0.45, float(g.back) + float(g.run) + 0.45)
		if ok.call(p): out.append({"job": "mate", "at": p, "yaw": _yaw(-t.basis.z), "gun": g, "side": side})
	return out


static func _yaw(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


# ------------------------------------------------------------------ what they do
## One frame of a man at his post. True if he has moved from it (and must be set down on the deck again).
static func act(c: Node3D, m: Dictionary, delta: float) -> void:
	var post: Dictionary = m.fight
	var t: float = c._t + float(m.offset)
	if c.cheer_t > 0.0:
		_cheer(m, t)
	elif post.job in ["loader", "gunner", "mate"]:
		_at_gun(c, m, post, t, delta)
	elif c.duck_t > float(m.offset) * 0.008 and post.job != "boatswain":
		CharacterRig.pose(m, Vector3(1.9, 0, 0.35), Vector3(1.9, 0, -0.35), 1.1, 0.9, Vector3(-0.45, 0, 0), Vector3(-0.35, 0, 0), 0.0, -1.9, -1.75, 1.9, 1.9)
	else:
		match post.job:
			"shooter": _shoot(c, m, post, t, delta)
			"boatswain": _command(c, m, post, t, delta)
			"powder": _powder(c, m, post, t, delta)
			_:
				_turn(m, float(post.yaw), delta)
				Muster.stand_to(m, int(m.get("arms", 0)), t)
	CharacterRig.ease_in(m, delta, 11.0)


static func _turn(m: Dictionary, yaw: float, delta: float, rate := 6.0) -> void:
	m.node.rotation.y = lerp_angle(m.node.rotation.y, yaw, minf(1.0, delta * rate))


## A few steps over the deck. True when he is there.
static func _step_to(c: Node3D, m: Dictionary, to: Vector2, yaw: float, t: float, delta: float, speed := 1.7) -> bool:
	var d := (m.bp as Vector2).distance_to(to)
	if d < 0.05:
		_turn(m, yaw, delta, 8.0)
		return true
	var go := minf(d, speed * delta)
	var dir := (to - (m.bp as Vector2)) / d
	m.bp = (m.bp as Vector2) + dir * go
	c._stride(m, go, speed)
	if d > 0.5: _turn(m, atan2(-dir.x, -dir.y), delta, 9.0)
	else: _turn(m, yaw, delta, 6.0)
	CharacterRig.walk_pose(m, float(m.wphase), 1.0, t)
	return false


static func _cheer(m: Dictionary, t: float) -> void:
	var u := absf(sin(t * 5.0))
	CharacterRig.stand_pose(m, t, Vector3(2.6 + 0.3 * u, 0, 0.35), Vector3(2.7 + 0.3 * u, 0, -0.30), 0.5 - 0.4 * u, 0.4 - 0.3 * u, Vector3(0.08 * u, 0, 0), Vector3(0.25, 0, 0), 0.05 * u)


## Hands (model space) on something; INF: leave that hand as it is.
static func _hands(c: Node3D, m: Dictionary, l: Vector3, r: Vector3) -> void:
	if l.is_finite(): c._bend_arm(m, "L", l)
	if r.is_finite(): c._bend_arm(m, "R", r)


static func _hold(c: Node3D, m: Dictionary, a: Vector3, b: Vector3, bend: float, lean: float) -> void:
	CharacterRig.stand_pose(m, 0.0, Vector3(0.6, 0, 0.1), Vector3(0.6, 0, -0.1), 0.6, 0.6, Vector3(-lean, 0, 0), Vector3(-0.1, 0, 0), bend)
	# (he sees to the one on his left with his left)
	var inv := (m.node as Node3D).transform.affine_inverse()
	if (inv * a).x > (inv * b).x: _hands(c, m, b, a)
	else: _hands(c, m, a, b)


# ---- a gun's crew
static func _at_gun(c: Node3D, m: Dictionary, post: Dictionary, t: float, delta: float) -> void:
	var g: Dictionary = post.gun
	var f := ShipGuns.drill(g)
	var P: Transform3D = g.rest
	var off: float = g.off                      # how far she has run back at this moment
	var side: float = post.side
	var half: float = g.half
	var muz: Vector3 = g.muzzle
	var kit := _kit(c, m, post)
	var to2 := func(v: Vector3) -> Vector2:
		var p := P * v
		return Vector2(p.x, p.z)
	var across := P.basis.x * side              # from the gun to the loader
	var ahead := -P.basis.z                     # out of the port
	var heave: float = ShipGuns.heave(f)       # 0 .. 1 .. 0 as each pull is made while she is run out
	match post.job:
		"loader":
			if g.breech: _breech(c, m, post, kit, f, t, delta)
			else:
				var zm := muz.z + off
				var near: Vector2 = to2.call(Vector3(side * 0.50, 0, clampf(zm + 0.12, 0.34, 0.8)))
				var clear: Vector2 = post.at
				var staff: Node3D = kit.staff
				var ball: Node3D = kit.ball
				staff.visible = false
				ball.visible = false
				(kit.bag as Node3D).visible = false
				if f < 0.05 or f > 0.62:
					if not _step_to(c, m, clear, _yaw(-across + ahead * 0.4), t, delta): return
					if f < 0.05: CharacterRig.pose(m, Vector3(2.2, 0, 0.5), Vector3(2.2, 0, -0.5), 0.35, 0.2, Vector3(-0.3, 0, 0), Vector3(-0.3, 0, 0), 0.0, -0.7, -0.6, 2.3, 2.3)      # hands over his ears
					elif f < ShipGuns.OUT_TO:           # hauling on her cheek
						var cheek := P * Vector3(side * half * 0.9, 0.42, 0.55 + off)
						_hold(c, m, cheek + P.basis.z * 0.12, cheek - P.basis.z * 0.14, 0.10 + 0.05 * heave, 0.35 + 0.15 * heave)
					else: CharacterRig.stand_pose(m, t, Vector3(0.15, 0, 0.1), Vector3(0.1, 0, -0.05), 0.4, 0.3, Vector3(0, 0.1 * sin(t * 0.7), 0), Vector3(-0.05, -0.5 * side + 0.3 * sin(t * 0.5), 0))
					return
				if not _step_to(c, m, near, _yaw(-across + ahead * 0.35), t, delta, 2.2): return
				if f < 0.22 or (f > 0.50 and f <= 0.62):               # the staff: sponge at one end, rammer at the other
					var deep := 0.5 - 0.5 * cos((f * g.T) * (5.5 if f < 0.22 else 4.2))
					var head := zm + 0.55 + 0.42 * deep
					staff.visible = true
					staff.transform = Transform3D(P.basis * (Basis(Vector3.UP, PI) if f < 0.22 else Basis()), P * Vector3(0, muz.y, head - 0.85))
					_hold(c, m, P * Vector3(0, muz.y, head - 0.82), P * Vector3(0, muz.y, head - 1.18), 0.04, 0.10 + 0.32 * deep)
				elif f < 0.31:                                          # powder
					var u := (f - 0.22) / 0.09
					var bag: Node3D = kit.bag
					bag.visible = u < 0.85
					bag.position = (P * Vector3(side * 0.42, 0.95, 0.35)).lerp(P * Vector3(0, muz.y, zm - 0.10 + 0.3 * maxf(0.0, u - 0.6)), smoothstep(0.1, 0.6, u))
					bag.basis = P.basis
					_hold(c, m, bag.position + ahead * 0.10, bag.position - ahead * 0.10, 0.04, 0.22)
				else:                                                   # the ball, from the pile to the muzzle
					var u := (f - 0.31) / 0.19
					var pile: Vector3 = kit.pile_at + Vector3(0, 0.16, 0)
					var chest: Vector3 = P * Vector3(side * 0.44, 1.0, 0.30)
					var mouth: Vector3 = P * Vector3(0, muz.y, zm - 0.09)
					ball.visible = u < 0.93
					var at := pile
					if u > 0.25: at = pile.lerp(chest, smoothstep(0.25, 0.5, u)).lerp(mouth, smoothstep(0.5, 0.78, u))
					if u > 0.80: at = mouth + P.basis.z * 0.34 * smoothstep(0.80, 0.93, u)
					ball.position = at
					var grip: float = float(kit.r) + 0.015
					var down := 1.0 - smoothstep(0.25, 0.45, u)
					if down > 0.02:
						_turn(m, _yaw(pile - Vector3(m.bp.x, 0, m.bp.y)), delta, 9.0)
						CharacterRig.pose(m, Vector3(0.8, 0, 0.1), Vector3(0.8, 0, -0.1), 1.25 * down, 1.15 * down, Vector3(-0.75 * down, 0, 0), Vector3(-0.2, 0, 0), 0.0, -2.0 * down, -1.9 * down, 0.4, 0.4)
						_hands(c, m, at + m.node.basis.x.normalized() * -grip, at + m.node.basis.x.normalized() * grip)
					else: _hold(c, m, at + ahead * grip * (0.2 if u > 0.8 else 1.0) , at - ahead * grip, 0.04, 0.26)
		"gunner":
			var match_: Node3D = kit.match
			var horn: Node3D = kit.horn
			var vent := P * Vector3(0, muz.y + float(kit.r) + 0.10, float(g.vent) + off)
			var by: Vector2 = post.at if side == 0.0 or g.swivel else to2.call(Vector3(-side * (half + 0.32), 0, float(g.back) * 0.55 + off))
			horn.visible = false
			match_.visible = true
			if g.swivel:                                                 # he has the tail of her in his hand, and lays her
				_turn(m, float(post.yaw), delta)
				CharacterRig.stand_pose(m, t, Vector3(0.9, 0, 0.1), Vector3(0.9, 0, 0), 0.5, 0.6, Vector3(-0.12, 0, 0), Vector3(-0.05, 0, 0), 0.03)
				c._bend_arm(m, "L", P * Vector3(0, muz.y - 0.02, float(g.back) - 0.06))
				if f > 0.85: _touch(c, m, match_, vent, f, t)
				else: _rest_match(c, m, match_)
				return
			if f >= ShipGuns.OUT_FROM - 0.03 and f < ShipGuns.OUT_TO:
				match_.visible = false
				_push(c, m, g, to2, -side * 0.22 if side != 0.0 else 0.0, heave, t, delta)
				return
			if side == 0.0 and f < ShipGuns.OUT_FROM: by = to2.call(Vector3(0, 0, float(g.back) + off + 0.42))
			if not _step_to(c, m, by, _yaw(ahead) if side == 0.0 else _yaw(across * 1.0 + ahead * 0.25), t, delta, 2.2):
				_rest_match(c, m, match_)
				return
			if f < 0.05:
				CharacterRig.pose(m, Vector3(2.0, 0, 0.5), Vector3(0.7, 0, 0.35), 0.4, 0.1, Vector3(0.12, 0.35 * side, 0), Vector3(-0.2, 0.5 * side, 0), 0.0, -0.75, -0.5, 2.3, 0.4)      # turned away
				_rest_match(c, m, match_)
			elif f < ShipGuns.OUT_FROM:                                  # a thumb over the vent while she is sponged and loaded
				CharacterRig.stand_pose(m, t, Vector3(0.7, 0, 0.1), Vector3(0.3, 0, -0.1), 0.6, 0.5, Vector3(-0.22, 0, 0), Vector3(-0.25, 0.2 * sin(t * 0.8), 0), 0.03)
				c._bend_arm(m, "L", vent)
				_rest_match(c, m, match_)
			elif f < 0.93:                                              # priming powder out of his horn
				horn.visible = true
				var tip := vent + Vector3(0, 0.10, 0)
				horn.position = tip + across * -0.10 + Vector3(0, 0.05, 0)
				CharacterRig.stand_pose(m, t, Vector3(0.9, 0, 0.1), Vector3(0.3, 0, -0.1), 0.9, 0.5, Vector3(-0.28, 0, 0), Vector3(-0.35, 0, 0), 0.04)
				c._bend_arm(m, "L", horn.position + Vector3(0.0, 0.03 + 0.015 * sin(t * 14.0), 0.0))
				_rest_match(c, m, match_)
			else: _touch(c, m, match_, vent, f, t)
		"mate":
			if f >= ShipGuns.OUT_FROM - 0.03 and f < ShipGuns.OUT_TO:
				_push(c, m, g, to2, side * 0.22, heave, t, delta)
			elif _step_to(c, m, post.at, _yaw(ahead), t, delta, 2.0):
				if f < 0.05: CharacterRig.pose(m, Vector3(2.2, 0, 0.5), Vector3(2.2, 0, -0.5), 0.3, 0.2, Vector3(-0.3, 0, 0), Vector3(-0.3, 0, 0), 0.0, -0.6, -0.5, 2.3, 2.3)
				elif f < 0.98: CharacterRig.stand_pose(m, t, Vector3(0.75, 0, 0.35), Vector3(0.75, 0, -0.35), 0.4, 0.4, Vector3(-0.35 - 0.06 * sin(t * 2.0), 0, 0), Vector3(0.15, 0, 0), 0.12)      # hands on his knees, ready to heave
				else: Muster.stand_to(m, 2, t)


## Shoulders to her tail.
static func _push(c: Node3D, m: Dictionary, g: Dictionary, to2: Callable, x: float, heave: float, t: float, delta: float) -> void:
	var P: Transform3D = g.rest
	var tail := float(g.back) + float(g.off)
	if not _step_to(c, m, to2.call(Vector3(x, 0, tail + 0.36)), _yaw(-P.basis.z), t, delta, 2.6): return
	CharacterRig.pose(m, Vector3(1.2, 0, 0.1), Vector3(1.2, 0, -0.1), 0.75 + 0.25 * heave, -0.35 - 0.15 * heave, Vector3(-0.72 - 0.12 * heave, 0, 0), Vector3(0.35, 0, 0), 0.0, -0.95, -0.35, 0.3, 0.3)
	_hands(c, m, P * Vector3(x - 0.13, 0.38, tail - 0.04), P * Vector3(x + 0.13, 0.38, tail - 0.04))


## The match held over the vent; down on it as she fires.
static func _touch(c: Node3D, m: Dictionary, match_: Node3D, vent: Vector3, f: float, t: float) -> void:
	var blow := 1.0 - smoothstep(0.955, 0.985, f)
	CharacterRig.stand_pose(m, t, Vector3(0.05, 0, 0.25), Vector3(1.0, 0, 0), 0.9, 0.3, Vector3(-0.10, 0, 0), Vector3(-0.15 - 0.15 * blow, 0, 0), 0.04)
	var face: Vector3 = (m.node as Node3D).transform * Vector3(0.10, 1.42 / float(m.scale), -0.42 / float(m.scale))
	var tip := (vent + Vector3(0, 0.05 + 0.01 * sin(t * 3.0), 0)).lerp(face, blow)
	var from: Vector3 = (m.node as Node3D).transform * (Vector3(0.24, 1.12, -0.28) / float(m.scale))
	var hand := tip + (from - tip).normalized() * 0.58
	c._bend_arm(m, "R", hand)
	_lay(match_, hand, tip)


## ... or carried upright, out of harm's way.
static func _rest_match(c: Node3D, m: Dictionary, match_: Node3D) -> void:
	var hand: Vector3 = (m.node as Node3D).transform * (Vector3(0.44, 0.98, -0.12) / float(m.scale))
	c._bend_arm(m, "R", hand)
	_lay(match_, hand, hand + Vector3(0, 0.58, 0) + (m.node as Node3D).basis.x.normalized() * 0.22)


## A staff (its length along its own -Z, its hand at the origin) from the hand to where its tip is to be.
static func _lay(n: Node3D, hand: Vector3, tip: Vector3) -> void:
	var d := (tip - hand).normalized()
	n.transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT), hand)


## A gun that loads at the breech: the chamber is knocked loose and lifted out, the ball put in, another chamber wedged up behind it.
static func _breech(c: Node3D, m: Dictionary, post: Dictionary, kit: Dictionary, f: float, t: float, delta: float) -> void:
	var g: Dictionary = post.gun
	var P: Transform3D = g.rest
	var side: float = post.side
	var off: float = g.off
	var ball: Node3D = kit.ball
	var mug: Node3D = kit.mug
	(kit.staff as Node3D).visible = false
	(kit.bag as Node3D).visible = false
	ball.visible = false
	mug.visible = false
	var bz: float = float(g.vent) + off
	var y: float = (g.muzzle as Vector3).y
	var here := P * Vector3(side * (float(g.half) + 0.32), 0, bz)
	if g.swivel: here = Vector3(post.at.x, 0, post.at.y)
	if not _step_to(c, m, Vector2(here.x, here.z), _yaw(-P.basis.x * side), t, delta, 2.2): return
	var mouth := P * Vector3(0, y + 0.10, bz)
	if f < 0.05: CharacterRig.pose(m, Vector3(2.2, 0, 0.5), Vector3(2.2, 0, -0.5), 0.35, 0.2, Vector3(-0.3, 0, 0), Vector3(-0.3, 0, 0), 0.0, -0.7, -0.6, 2.3, 2.3)
	elif f < 0.18 or (f > 0.52 and f < 0.62):                               # the wedge, out and in again
		var hit := pow(maxf(0.0, sin(f * float(g.T) * 7.0)), 2.0)
		CharacterRig.stand_pose(m, t, Vector3(0.8, 0, 0.1), Vector3(0.7, 0, 0), 0.6, 0.6, Vector3(-0.30, 0, 0), Vector3(-0.3, 0, 0), 0.06)
		_hands(c, m, mouth + P.basis.z * 0.12, mouth + Vector3(0, 0.04 + 0.30 * hit, 0) + P.basis.x * side * 0.08)
	elif f < 0.30 or (f > 0.44 and f <= 0.52):                              # the old chamber out, the new one in
		var u := smoothstep(0.18, 0.28, f) if f < 0.35 else 1.0 - smoothstep(0.44, 0.52, f)
		mug.visible = true
		mug.position = mouth.lerp(P * Vector3(side * (float(g.half) + 0.10), 0.72 if not g.swivel else y - 0.25, bz + 0.12), u)
		mug.basis = P.basis
		_hold(c, m, mug.position + P.basis.z * 0.11, mug.position - P.basis.z * 0.11, 0.05, 0.25)
	elif f <= 0.44:                                                          # the ball
		var u := (f - 0.30) / 0.14
		ball.visible = u < 0.95
		var pile: Vector3 = kit.pile_at + Vector3(0, 0.16, 0)
		ball.position = pile.lerp(mouth, smoothstep(0.3, 0.9, u))
		var down := 1.0 - smoothstep(0.3, 0.6, u)
		CharacterRig.pose(m, Vector3(0.8, 0, 0.1), Vector3(0.8, 0, -0.1), 1.25 * down, 1.15 * down, Vector3(-0.25 - 0.5 * down, 0, 0), Vector3(-0.2, 0, 0), 0.0, -2.0 * down, -1.9 * down, 0.4, 0.4)
		var a: Vector3 = m.node.basis.x.normalized() * (float(kit.r) + 0.015)
		_hands(c, m, ball.position - a, ball.position + a)
	elif f < ShipGuns.OUT_TO and not g.swivel:
		var cheek := P * Vector3(side * float(g.half) * 0.9, 0.42, bz)
		_hold(c, m, cheek + P.basis.z * 0.12, cheek - P.basis.z * 0.14, 0.12, 0.35 + 0.15 * ShipGuns.heave(f))
	else: CharacterRig.stand_pose(m, t, Vector3(0.15, 0, 0.1), Vector3(0.1, 0, -0.05), 0.4, 0.3, Vector3(0, 0.1 * sin(t * 0.7), 0), Vector3(-0.05, 0.6 * sin(t * 0.5), 0))


# ---- the rest
static func _shoot(c: Node3D, m: Dictionary, post: Dictionary, t: float, delta: float) -> void:
	var bow: Node3D = _kit(c, m, post).bow
	if not post.get("still", false): _turn(m, float(post.yaw) + 0.25 * sin(t * 0.21), delta)
	var B: Transform3D = (m.node as Node3D).transform.orthonormalized()
	var f := fposmod(t, 9.5) / 9.5
	if f < 0.34:                                                             # his foot in the stirrup, the string hauled up to the nut
		var u := smoothstep(0.05, 0.30, f)
		var dip := 1.0 - u
		CharacterRig.pose(m, Vector3(0.6, 0, 0.1), Vector3(0.6, 0, -0.1), 0.55 * dip + 0.1, 0.10, Vector3(-0.85 * dip - 0.12, 0, 0), Vector3(-0.1, 0, 0), 0.0, -0.9 * dip - 0.1, -0.35 * dip, 0.2, 0.2)
		bow.transform = B * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.02, 0.62, -0.30))
		_hands(c, m, B * Vector3(-0.07, 0.26 + 0.34 * u, -0.30), B * Vector3(0.11, 0.26 + 0.34 * u, -0.30))
	elif f < 0.46:                                                           # a bolt laid in the groove
		CharacterRig.stand_pose(m, t, Vector3(0.7, 0, 0.1), Vector3(0.7, 0, 0), 1.0, 1.0, Vector3(-0.08, 0, 0), Vector3(-0.4, 0, 0))
		bow.transform = B * Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.05, 1.05, -0.30))
		_hands(c, m, bow.transform * Vector3(0, -0.04, -0.18), bow.transform * Vector3(0.0, 0.05, 0.02 - 0.12 * smoothstep(0.36, 0.44, f)))
	else:                                                                    # up, aim .. and loose
		var kick := maxf(0.0, 1.0 - absf(f - 0.90) / 0.018)
		var up := smoothstep(0.46, 0.54, f) * (1.0 - smoothstep(0.95, 1.0, f))
		CharacterRig.stand_pose(m, t, Vector3(1.3, 0, 0), Vector3(1.2, 0, 0), 0.4, 1.4, Vector3(-0.05 + 0.10 * kick, 0.0, 0), Vector3(-0.06, 0.0, 0.12 * up))
		bow.transform = B * Transform3D(Basis(Vector3.RIGHT, lerpf(-0.35, 0.02 + 0.05 * kick, up)), Vector3(0.08, lerpf(1.05, 1.42, up), -0.30 + 0.05 * kick))
		_hands(c, m, bow.transform * Vector3(0, -0.04, -0.20), bow.transform * Vector3(0, -0.06, 0.12))
	(bow.get_node("Drawn") as Node3D).visible = f > 0.28 and f < 0.90
	(bow.get_node("Slack") as Node3D).visible = not (f > 0.28 and f < 0.90)
	(bow.get_node("Bolt") as Node3D).visible = f > 0.42 and f < 0.90


static func _command(c: Node3D, m: Dictionary, post: Dictionary, t: float, delta: float) -> void:
	_kit(c, m, post)
	var f := fposmod(t, 12.0)
	var side := 1.0 if fposmod(t, 24.0) < 12.0 else -1.0
	if f < 5.0:                                          # there! at them!
		_turn(m, -side * 1.1, delta, 4.0)
		var u := smoothstep(0.0, 0.5, f) * (1.0 - smoothstep(4.3, 5.0, f))
		CharacterRig.stand_pose(m, t, Vector3(0.1, 0, 0.3), Vector3(0.3 + 1.35 * u, 0, -0.1), 1.2, 0.9 - 0.8 * u, Vector3(-0.08 * u, 0, 0), Vector3(0.05, 0, 0))
	elif f < 8.0:                                        # his sword over his head, for all to see
		_turn(m, 0.0, delta, 4.0)
		var u := smoothstep(5.0, 5.5, f) * (1.0 - smoothstep(7.5, 8.0, f))
		CharacterRig.stand_pose(m, t, Vector3(0.6 * u, 0, 0.3), Vector3(0.3 + 2.4 * u + 0.15 * sin(t * 7.0) * u, 0, -0.15), 1.6, 0.4, Vector3(0.05 * u, 0, 0), Vector3(0.12 * u, 0.3 * sin(t * 1.4), 0))
	else:
		_turn(m, PI if side > 0.0 else 0.0, delta, 4.0)
		CharacterRig.stand_pose(m, t, Vector3(1.6, 0, 0.45), Vector3(0.12, 0, -0.1), 1.9, 0.4, Vector3(0, 0.15 * sin(t), 0), Vector3(0.05, 0.35 * sin(t * 0.9), 0))      # a hand to his mouth
	m.shout = f < 8.0 and sin(t * 1.9) > -0.3


## To and fro between the hatch and the guns, running; full one way, empty the other.
static func _powder(c: Node3D, m: Dictionary, post: Dictionary, t: float, delta: float) -> void:
	var keg: Node3D = _kit(c, m, post).keg
	var path: Array = m.get("run", [])
	if path.is_empty():
		m.wait = float(m.get("wait", 0.0)) - delta
		if float(m.wait) > 0.0:
			CharacterRig.pose(m, Vector3(0.7, 0, 0.1), Vector3(0.7, 0, -0.1), 0.7, 0.6, Vector3(-0.6, 0, 0), Vector3(-0.1, 0, 0), 0.0, -1.1, -1.0, 0.5, 0.5)
			keg.visible = false
			return
		var full: bool = not m.get("full", false)
		var to: Vector2 = post.at
		if full:
			var g: Array = c.sailors.filter(func(o: Dictionary) -> bool: return o.has("fight") and o.fight.job == "gunner")
			if g.is_empty(): return
			var o: Dictionary = g[randi() % g.size()]
			to = c.space.nearest((o.bp as Vector2).lerp(m.bp, clampf(0.75 / maxf(0.1, (o.bp as Vector2).distance_to(m.bp)), 0.0, 1.0)), 2, 1.5)
		path = c.space.way(m.bp, to)
		if path.is_empty():
			m.wait = 1.0
			return
		m.full = full
		m.run = path
	keg.visible = m.get("full", false)
	c._follow_run(m, delta)
	if keg.visible:
		CharacterRig.arms(m, Vector3(0.5, 0, 0.35), Vector3(0.5, 0, -0.35), 1.25, 1.25)
		CharacterRig.hand(m, "LR", "cup")
	if (m.path as Array).is_empty(): m.wait = randf_range(1.0, 2.2)


# ------------------------------------------------------------------ what they have in their hands
static func mat(col: Color) -> ShaderMaterial:
	if not _mats.has(col): _mats[col] = ToonMaterials.make(col)
	return _mats[col]


static func _part(to: Node3D, mesh: Mesh, at: Vector3, col: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.rotation = rot
	mi.material_override = mat(col)
	to.add_child(mi)
	return mi


static func _rod(r: float, l: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = l
	c.radial_segments = 8
	c.rings = 1
	return c


static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func shot_radius(kind: String) -> float:
	var G := Guns.gun(kind)
	var stone: bool = (G.takes as Array)[0] == "stone"
	return clampf(0.0236 * pow(float(G.lb) * (2.9 if stone else 1.0), 1.0 / 3.0) * 1.15, 0.03, 0.11)


## A man's things for his post: made when he first takes it up, children of the crew (so that they lie in the ship's space), gone with drop().
static func _kit(c: Node3D, m: Dictionary, post: Dictionary) -> Dictionary:
	var k: Dictionary = m.get("kit", {})
	if not k.is_empty():
		if k.of == post.job: return k
		drop(m)                                  # (he has been given another's place: another's tools)
	var root := Node3D.new()
	root.name = "Kit"
	c.add_child(root)
	k = {"root": root, "of": post.job}
	const WOOD := Color(0.45, 0.30, 0.17)
	const STEEL := Color(0.62, 0.65, 0.68)
	var new := func(name: String) -> Node3D:
		var n := Node3D.new()
		n.name = name
		n.visible = false
		root.add_child(n)
		k[name.to_lower()] = n
		return n
	if post.has("gun"):
		var g: Dictionary = post.gun
		var r := shot_radius(g.kind)
		k.r = r
		var stone: bool = (Guns.gun(g.kind).takes as Array)[0] == "stone"
		var col := Color(0.62, 0.60, 0.55) if stone else Color(0.17, 0.17, 0.19)
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 14
		s.rings = 7
		if post.job == "loader":
			_part(new.call("Ball"), s, Vector3.ZERO, col)
			var staff: Node3D = new.call("Staff")
			_part(staff, _rod(0.020, 1.7), Vector3.ZERO, WOOD, Vector3(PI * 0.5, 0, 0))
			_part(staff, _rod(maxf(0.035, r * 0.85), 0.12), Vector3(0, 0, 0.85), WOOD.darkened(0.25), Vector3(PI * 0.5, 0, 0))
			_part(staff, _rod(maxf(0.040, r * 0.95), 0.24), Vector3(0, 0, -0.80), Color(0.78, 0.74, 0.64), Vector3(PI * 0.5, 0, 0))
			_part(new.call("Bag"), _rod(maxf(0.035, r * 0.9), 0.26), Vector3.ZERO, Color(0.80, 0.74, 0.58), Vector3(PI * 0.5, 0, 0))
			_part(new.call("Mug"), _rod(maxf(0.05, r * 1.1), 0.24), Vector3.ZERO, STEEL.darkened(0.35), Vector3(PI * 0.5, 0, 0))
			# the pile, on the deck by the bulwark on his side (by his feet, at a gun that loads at the breech)
			var P: Transform3D = g.rest
			var sp: DeckSpace = c.space
			var at := P * Vector3(float(post.side) * (float(g.half) + 0.68), 0, 0.14)
			if g.breech or g.swivel: at = P * Vector3(float(post.side) * (float(g.half) + 0.78), 0, float(g.vent) + (-0.25 if not g.swivel else 0.45))
			var tries := [Vector3(0.75, 0, 0.3), Vector3(0.80, 0, 0.7), Vector3(0.80, 0, 1.1), Vector3(0.75, 0, 1.5), Vector3(0.42, 0, 0.12), Vector3(0.35, 0, 1.0)]
			for v: Vector3 in ([at] if sp.at(Vector2(at.x, at.z)) == 2 else tries.map(func(v: Vector3) -> Vector3: return P * Vector3(float(post.side) * (float(g.half) + v.x), 0, v.z))):
				if sp.at(Vector2(v.x, v.z)) == 2:
					at = v
					break
			at.y = sp.height(Vector2(at.x, at.z), c.deck_height(at.z))
			k.pile_at = at
			var pile := Node3D.new()
			root.add_child(pile)
			pile.position = at
			for i in PILE:
				_part(pile, s, Vector3((-r if i < 2 else r) * 1.02, r, (r if i % 2 == 0 else -r) * 1.02) if i < 4 else Vector3(0, r * 2.42, 0), col)
		else:
			var l: Node3D = new.call("Match")
			_part(l, _rod(0.013, 0.86), Vector3(0, 0, -0.15), WOOD, Vector3(PI * 0.5, 0, 0))
			_part(l, _rod(0.010, 0.10), Vector3(0, 0.0, -0.57), Color(0.70, 0.62, 0.45), Vector3(PI * 0.5, 0, 0))
			var glow := _part(l, _box(Vector3.ONE * 0.028), Vector3(0, 0, -0.62), Color(1.0, 0.45, 0.12))
			var gm := StandardMaterial3D.new()
			gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			gm.albedo_color = Color(1.0, 0.42, 0.10)
			glow.material_override = gm
			var horn: Node3D = new.call("Horn")
			var cone := _rod(0.008, 0.20)
			cone.top_radius = 0.035
			_part(horn, cone, Vector3(0, 0.02, 0), Color(0.80, 0.70, 0.50), Vector3(0, 0, 0.5))
	match post.job:
		"shooter":
			var b: Node3D = new.call("Bow")
			b.visible = true
			_part(b, _box(Vector3(0.036, 0.045, 0.74)), Vector3(0, -0.02, 0.05), WOOD)
			_part(b, _box(Vector3(0.05, 0.06, 0.12)), Vector3(0, -0.01, 0.36), WOOD.darkened(0.2))
			for sx: float in [-1.0, 1.0]: _part(b, _box(Vector3(0.36, 0.022, 0.030)), Vector3(sx * 0.17, 0.0, -0.28), STEEL.darkened(0.3), Vector3(0, -sx * 0.22, 0))
			var ring := TorusMesh.new()
			ring.inner_radius = 0.045
			ring.outer_radius = 0.058
			ring.rings = 12
			ring.ring_segments = 5
			_part(b, ring, Vector3(0, 0, -0.38), STEEL.darkened(0.3))
			for on: bool in [true, false]:
				var st := Node3D.new()
				st.name = "Drawn" if on else "Slack"
				b.add_child(st)
				var nut := Vector3(0, 0.012, 0.06 if on else -0.17)
				for sx: float in [-1.0, 1.0]:
					var tip := Vector3(sx * 0.34, 0.012, -0.24)
					var line := _part(st, _box(Vector3(0.006, 0.006, tip.distance_to(nut))), (tip + nut) * 0.5, Color(0.82, 0.78, 0.66))
					line.basis = Basis.looking_at(nut - tip, Vector3.UP)
			var bolt := Node3D.new()
			bolt.name = "Bolt"
			b.add_child(bolt)
			_part(bolt, _rod(0.007, 0.34), Vector3(0, 0.016, -0.12), Color(0.70, 0.58, 0.40), Vector3(PI * 0.5, 0, 0))
		"powder":
			var keg: Node3D = new.call("Keg")
			_part(keg, _rod(0.11, 0.30), Vector3.ZERO, WOOD, Vector3(0, 0, PI * 0.5))
			for x: float in [-0.11, 0.0, 0.11]: _part(keg, _rod(0.115, 0.022), Vector3(x, 0, 0), Color(0.25, 0.22, 0.20), Vector3(0, 0, PI * 0.5))
			keg.reparent(m.parts.Torso, false)
			keg.position = Vector3(0, 0.20, -0.27)
	m.kit = k
	return k


static func drop(m: Dictionary) -> void:
	if not m.has("kit"): return
	for k in m.kit: if m.kit[k] is Node3D and k != "root": (m.kit[k] as Node3D).queue_free()
	(m.kit.root as Node3D).queue_free()
	m.erase("kit")


## Is he doing anything that makes him open his mouth?
static func shouting(m: Dictionary) -> bool:
	return m.get("shout", false)
