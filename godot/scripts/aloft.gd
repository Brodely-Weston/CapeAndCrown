class_name Aloft
extends Node3D
## Stage 2.17: the men aloft. In every fighting top (crow's nest) a lookout: he walks round it, leans on the rim, shades his eyes, points, sits down on the rim for a while; in a fight
## he spans a crossbow there. And one or two topmen, who go over the rail and up the ratlines, hand over foot, to see to the rigging; on a mast with a square sail one gets
## astride her yard, shuffles out along it and sees to the lashings, and comes down again. When sail is made or taken in they are up at once; in a fight they stay on deck.
##
## Where the shrouds, tops and yards are is read from the model's markers (tools/blender/ship_rig.py): Line_<n>_50_<mast><R|L>_A/_B a shroud's two ends, Line_<n>_340_top_A/_B
## across a top, Pivot_<mast> with Yard_<mast>. Only shrouds with ratlines (three or more) are climbed. One Aloft belongs to one Crew, which spawns and dresses the men.

const RUNG := 0.45
const UP := 0.62                     # m/s up the shrouds
const DOWN := 0.80
const HOLD_OFF := 0.25               # how far his feet's line is from the ropes

var crew: Node3D
var men: Array = []                  # lookouts and topmen
var _ways: Array = []                # {a, b, side, mast, aft: the aftermost shroud's b, foot: Vector2 on deck, yard: Node3D or null, reach}
var _tops: Array = []                # {at: Vector3 (its floor's middle), r}
var _sail := -1.0
var _t := 0.0


func setup(c: Node3D) -> void:
	crew = c
	_read()
	var hands: int = int(World.ships.get(String(c.ship.get("type_id")), {}).get("crew_max", 1))
	var mine: bool = (c.opts as Dictionary).is_empty()
	var rng := RandomNumberGenerator.new()
	rng.seed = 217 + int(c.opts.get("seed", 0))
	if hands >= 14:
		for i in mini(_tops.size(), 2 if mine else 1): _man("lookout", rng)["top"] = _tops[i]
	if not _ways.is_empty() and hands >= 14:
		for i in (2 if mine and hands >= 30 else 1): _man("topman", rng)
	for m: Dictionary in men:
		if m.job == "lookout":
			m.ang = rng.randf_range(-1.7, 1.7)
			m.node.position = m.top.at + Vector3(sin(m.ang), 0, cos(m.ang)) * float(m.top.r) * 0.6
			m.act = "look"
			m.left = rng.randf_range(3.0, 9.0)
		else:
			var w: Dictionary = _ways[men.find(m) % _ways.size()]
			m.way = w
			m.act = "deck"
			m.back = false
			m.left = rng.randf_range(2.0, 14.0)
			m.bp = w.foot
			m.node.position = _deck(w.foot)


func _man(job: String, rng: RandomNumberGenerator) -> Dictionary:
	var m: Dictionary = crew._spawn(Clothing.look(crew.opts.get("region", "iberia"), "man", crew.opts.get("sailor", "sailor"), rng))
	m.merge({"job": job, "offset": rng.randf() * 40.0, "wphase": 0.0, "br": BodySpace.R, "bw": 0.0, "bp": Vector2.ZERO, "s": 0.0, "rank": 0.5}, true)
	CharacterRig.set_gait(m, "easy", rng)
	CharacterRig.randomize_face(m, rng)
	men.append(m)
	return m


func _read() -> void:
	var model: Node3D = crew.get_parent()
	var by := {}
	for n: Node3D in model.find_children("Line_*_A", "", true, false):
		var p := String(n.name).split("_")
		if p.size() < 5: continue
		var other := n.get_parent().get_node_or_null(String(n.name).trim_suffix("A") + "B") as Node3D
		if other == null: continue
		var a: Vector3 = crew._model_pos(n)
		var b: Vector3 = crew._model_pos(other)
		if p[3] == "top":
			if absf(a.x - b.x) > 0.5: _tops.append({"at": (a + b) * 0.5 - Vector3(0, 0.255, 0), "r": absf(a.x - b.x) * 0.5})
		elif p[2] == "50" and p[3].right(1) in ["R", "L"]: by.get_or_add(p[3], []).append([a, b])
	_tops.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.at.y > q.at.y)
	var sp: DeckSpace = crew.space
	for k: String in by:
		var list: Array = by[k]
		if list.size() < 3: continue
		list.sort_custom(func(p: Array, q: Array) -> bool: return p[1].z < q[1].z)
		var side := 1.0 if k.ends_with("R") else -1.0
		var mid: Array = list[list.size() / 2]
		var last: Array = list[-1]
		var foot := sp.nearest(Vector2(last[1].x - side * 0.95, last[1].z + 0.35), 2, 1.6)
		if sp.at(foot) != 2 or foot.distance_to(Vector2(last[1].x, last[1].z)) > 2.4: continue
		var mast := k.left(-1)
		var piv := model.find_child("Pivot_" + mast, true, false) as Node3D
		var yard: Node3D = null
		var reach := 0.0
		if piv and mast.begins_with("Sq"):
			var y := piv.find_child("Yard_" + mast, false, false) as MeshInstance3D
			if y:
				yard = piv
				reach = y.mesh.get_aabb().size.x * 0.5
		var w := {"a": mid[0], "b": mid[1], "side": side, "mast": mast, "aft": last, "foot": foot, "yard": yard, "reach": reach, "swings": piv if piv and not mast.begins_with("Sq") else null}
		# (Stage 2.36: the shrouds that are cast off when a lateen sail comes over to their side, and the sail that then lies there)
		w.ropes = model.find_child("Shrouds_%s_%s" % [mast, "R" if side > 0.0 else "L"], true, false)
		var sail := piv.find_child("Sail_" + mast, false, false) as MeshInstance3D if w.swings else null
		w.cloth = SailCloth.of(sail, false) if sail else null
		w.long = (mid[0] as Vector3).distance_to(mid[1])
		w.low = clampf((crew.deck_height(foot.y) + 0.95 - mid[1].y) / maxf(0.2, (mid[0].y - mid[1].y)), 0.02, 0.5) * float(w.long)
		if float(w.long) - 1.9 > float(w.low) + 1.5: _ways.append(w)
	_ways.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p.long) > float(q.long))


## (Stage 2.87) Her deck has been changed: the places at the foot of the shrouds are still to be clear.
func find_feet() -> void:
	var sp: DeckSpace = crew.space
	for w: Dictionary in _ways: if sp.at(w.foot) != 2: w.foot = sp.nearest(w.foot, 2, 1.6)
	for m: Dictionary in men:
		if m.job == "topman" and m.act in ["deck", "walk"] and m.has("bp") and sp.at(m.bp) == 0: m.bp = sp.nearest(m.bp, 2, 3.0)


func count() -> int:
	return men.size()


## Those of them who stand on deck just now, for the others to go round.
func on_deck() -> Array:
	return men.filter(func(m: Dictionary) -> bool: return m.job == "topman" and m.act in ["deck", "walk"])


func feet() -> Array:
	return _ways.map(func(w: Dictionary) -> Vector2: return w.foot)


func update(delta: float, near: bool) -> void:
	_t += delta
	visible = float(crew.manning) > 0.0
	for m: Dictionary in men: (m.node as Node3D).visible = visible
	if not visible: return
	var now = crew.ship.get("sail")                      # (sail made, or taken in: all of them up)
	if now != null:
		if _sail >= 0.0 and float(now) != _sail and not crew.to_quarters:
			for m: Dictionary in men: if m.job == "topman" and m.act == "deck": m.left = minf(float(m.left), 0.3)
		_sail = float(now)
	for m: Dictionary in men:
		if m.job == "lookout": _lookout(m, delta)
		else: _topman(m, delta)
		if m.get("is_far", false) == near:
			CharacterRig.cloth_update(m)
			CharacterRig.set_far(m, not near)
		if near:
			CharacterRig.ease_in(m, delta, 13.0)
			CharacterRig.cloth_update(m)
			CharacterRig.face_update(m, delta, _t + float(m.offset))


# ------------------------------------------------------------------ in the top
func _lookout(m: Dictionary, delta: float) -> void:
	var top: Dictionary = m.top
	var t: float = _t + float(m.offset)
	var node: Node3D = m.node
	m.left = float(m.left) - delta
	var stand := func(a: float, r: float, lift := 0.0) -> Vector3: return (top.at as Vector3) + Vector3(sin(a) * r, lift, cos(a) * r)
	var ro: float = float(top.r) * 0.60
	if float(m.left) <= 0.0:
		var r := randf()
		if m.act == "round" or r < 0.35:
			m.act = ["look", "lean", "point"][randi() % 3]
			m.left = randf_range(6.0, 14.0) if m.act != "point" else 4.0
		elif r < 0.75:
			m.act = "round"
			m.to = randf_range(-1.7, 1.7)          # (abaft the mast: her topsail draws across the fore side of the top)
			m.left = 30.0
		else:
			m.act = "sit"
			m.left = randf_range(12.0, 26.0)
	var out: float = float(m.ang) + PI                    # (the yaw with which he looks outward)
	match m.act:
		"round":
			var d: float = float(m.to) - float(m.ang)
			var go: float = minf(absf(d), 0.55 * delta / ro) * signf(d)
			m.ang = float(m.ang) + go
			node.position = node.position.move_toward(stand.call(float(m.ang), ro), delta * 1.1)
			node.rotation = Vector3(0, lerp_angle(node.rotation.y, float(m.ang) + PI * (0.5 if d < 0.0 else -0.5) + PI, minf(1.0, delta * 6.0)), 0)
			crew._stride(m, absf(go) * ro, 0.55)
			CharacterRig.walk_pose(m, float(m.wphase), 1.0, t)
			if absf(d) < 0.02: m.left = 0.0
		"sit":
			node.position = node.position.move_toward(stand.call(float(m.ang), float(top.r) * 1.06, 0.16), delta * 0.8)
			node.rotation = Vector3(0, lerp_angle(node.rotation.y, float(m.ang), minf(1.0, delta * 4.0)), 0)
			CharacterRig.sit_pose(m, t)
			m.parts.Head.rotation = Vector3(0.05, 0.9 * sin(t * 0.31), 0)
			CharacterRig.arms(m, Vector3(-0.15, 0, 0.35), Vector3(-0.15, 0, -0.35), 0.25, 0.25)
			CharacterRig.hand(m, "LR", "top")
		_:
			node.position = node.position.move_toward(stand.call(float(m.ang), ro), delta * 1.1)
			node.rotation = Vector3(0, lerp_angle(node.rotation.y, out + (0.0 if m.act == "lean" else 0.35 * sin(t * 0.4)), minf(1.0, delta * 4.0)), 0)
			var scan := sin(t * 0.5) * 0.7
			if m.act == "look":        # shading his eyes
				CharacterRig.stand_pose(m, t, Vector3(0.5, 0, 0.15), Vector3(1.5, 0, -0.45), 0.6, 1.9, Vector3(-0.05, scan * 0.3, 0), Vector3(-0.1, scan * 0.6, 0))
				CharacterRig.hand(m, "L", "top")
				CharacterRig.hand(m, "R", "brow")
			elif m.act == "lean":      # both hands on the rim
				CharacterRig.stand_pose(m, t, Vector3(0.7, 0, 0.2), Vector3(0.7, 0, -0.2), 0.3, 0.3, Vector3(-0.32, 0, 0), Vector3(0.18, scan * 0.8, 0), 0.02)
				CharacterRig.hand(m, "LR", "top")
				var rim: Vector3 = stand.call(float(m.ang), float(top.r) * 1.08, 0.68)
				var x: Vector3 = node.basis.x.normalized() * 0.24
				crew._bend_arm(m, "L", rim - x)
				crew._bend_arm(m, "R", rim + x)
			else:                      # a sail!
				CharacterRig.stand_pose(m, t, Vector3(0.6, 0, 0.15), Vector3(1.55 + 0.05 * sin(t * 6.0), 0, -0.05), 0.7, 0.08, Vector3(-0.08, 0.12, 0), Vector3(0.0, 0.5 * sin(t * 1.3), 0))
				CharacterRig.hand(m, "L", "top")
				CharacterRig.hand(m, "R", "point")


# ------------------------------------------------------------------ on the canvas (Stage 2.36)
# A lateen sail swings over the shrouds on her new lee side, and those are cast off for her. Whoever is on them then used to come down through thin air. Now he
# takes hold of the canvas that has come to him, goes with it as it swings and fills, and climbs down it; from its foot he slides down a line to the deck.

func _cast_off(w: Dictionary) -> bool:
	return w.ropes != null and not (w.ropes as Node3D).visible


## His place on the canvas at the height he has reached, or [] if there is no canvas there: [frame, where, out, up].
func _cloth_frame(m: Dictionary, w: Dictionary, s: float) -> Array:
	if w.cloth == null: return []
	var side := Vector3(float(w.side), 0, 0)
	var c: Array = (w.cloth as SailCloth).at(_on(w, s + 0.8), crew.get_parent(), side)
	if c.is_empty(): return []
	var n: Vector3 = c[1]
	var up: Vector3 = (Vector3.UP - n * n.y).normalized()
	var b := Basis(up.cross(n), up, n)
	return [Transform3D(b.scaled_local(Vector3.ONE * float(m.scale)), (c[0] as Vector3) - up * 0.8 + n * HOLD_OFF), c[0], n, up]


## Hand over hand down the canvas, a fistful of it at a time; `u`: how far he has gone over from the shrouds to it.
func _cling(m: Dictionary, w: Dictionary, s: float, f: Array, u: float) -> void:
	var node: Node3D = m.node
	var a := _frame(m, w, s)
	var b: Transform3D = f[0]
	var e := smoothstep(0.0, 1.0, u)
	node.transform = Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), e)).scaled(Vector3.ONE * float(m.scale)), a.origin.lerp(b.origin, e))
	CharacterRig.pose(m, Vector3(2.2, 0, 0.15), Vector3(2.2, 0, -0.15), 0.8, 0.8, Vector3(-0.10, 0, 0.06 * sin(s / RUNG * TAU)), Vector3(0.18, 0.2 * sin(_t * 0.9), 0), 0.0, -1.1, -1.1, 0.5, 0.5, false)
	var inv := node.transform.affine_inverse()
	var x: Vector3 = (f[3] as Vector3).cross(f[2])
	for j in 4:
		var g := s / RUNG + (0.5 if j == 1 or j == 2 else 0.0)
		var k := g - floorf(g)
		var swing := smoothstep(0.45, 1.0, k)
		var h := (swing - k) * RUNG + (1.50 if j < 2 else 0.26) - 0.8
		var to: Vector3 = (f[1] as Vector3) + (f[3] as Vector3) * h + x * (-0.20 if j % 2 == 0 else 0.20) * (1.0 if j < 2 else 0.8)
		var on: Array = (w.cloth as SailCloth).at(to, crew.get_parent(), f[2])
		for lower in 4 if j < 2 else 0:                        # (above the slanting yard there is no canvas: a hand's breadth or two further down, then)
			if not on.is_empty() and (on[0] as Vector3).distance_to(to) < 0.45: break
			to -= (f[3] as Vector3) * 0.16
			on = (w.cloth as SailCloth).at(to, crew.get_parent(), f[2])
		if not on.is_empty() and (on[0] as Vector3).distance_to(to) < 0.6: to = on[0]
		to += (f[2] as Vector3) * (0.02 + 0.09 * sin(PI * swing))
		if e < 1.0: to = _on(w, s + h + 0.8, -0.17 if j % 2 == 0 else 0.17).lerp(to, e)
		if j < 2: crew._bend_arm(m, "LR"[j], to, "rung")
		else: CharacterRig._reach(m, j - 2, inv * (to + (f[2] as Vector3) * 0.10), 0.35, 0.16)


## From the foot of the canvas down a line to the deck.
func _slide(m: Dictionary, w: Dictionary, delta: float, t: float) -> void:
	var node: Node3D = m.node
	var top: Vector3 = m.line_from
	var foot := _deck(w.foot)
	var long := top.distance_to(foot)
	m.u = minf(1.0, float(m.u) + (1.7 if float(m.u) * long < long - 0.8 else 0.9) * delta / maxf(0.5, long))
	var p := top.lerp(foot, float(m.u))
	var line: MeshInstance3D = m.get("let_line")
	var far := top + (top - foot).normalized() * 1.9
	if line == null:
		line = MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.014
		cy.bottom_radius = 0.014
		cy.height = 1.0
		cy.radial_segments = 5
		cy.rings = 0
		line.mesh = cy
		line.material_override = ToonMaterials.make(Color(0.62, 0.52, 0.36), false)
		add_child(line)
		m.let_line = line
	var d := far - foot
	line.transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())).scaled_local(Vector3(1, d.length(), 1)), foot + d * 0.5)
	var land := smoothstep(0.86, 1.0, float(m.u))
	node.transform = Transform3D(Basis(Vector3.UP, lerp_angle(float(m.line_yaw), -float(w.side) * PI * 0.5, float(m.u))).scaled(Vector3.ONE * float(m.scale)), p + Vector3(-float(w.side) * 0.0, 0, 0))
	CharacterRig.pose(m, Vector3(2.6, 0, 0.1), Vector3(2.6, 0, -0.1), lerpf(0.75, 0.25, land), lerpf(0.55, 0.15, land), Vector3(-0.08, 0, 0), Vector3(0.1, 0.3 * sin(t), 0), 0.0, lerpf(-1.1, -0.4, land), lerpf(-0.9, -0.3, land), 0.5, 0.5, false)
	var up := d.normalized()
	crew._bend_arm(m, "L", p + up * 1.62 + Vector3(0, 0, 0))
	crew._bend_arm(m, "R", p + up * 1.42)
	if float(m.u) >= 1.0:
		line.queue_free()
		m.erase("let_line")
		m.act = "deck"
		m.cling = 0.0
		m.bp = w.foot
		m.left = randf_range(10.0, 32.0)


func _let_down(m: Dictionary) -> void:
	m.act = "slide"
	m.u = 0.0
	m.line_from = (m.node as Node3D).position
	m.line_yaw = ((m.node as Node3D).basis.orthonormalized()).get_euler().y


# ------------------------------------------------------------------ up the shrouds
func _topman(m: Dictionary, delta: float) -> void:
	var w: Dictionary = m.way
	if m.act in ["up", "work", "down"]:
		var off := _cast_off(w)
		if off or float(m.get("cling", 0.0)) > 0.0:
			m.cling = move_toward(float(m.get("cling", 0.0)), 1.0 if off else 0.0, delta / 0.8)
			var f := _cloth_frame(m, w, float(m.s))
			if f.is_empty() and off:                       # (no canvas so low, or it is being taken in)
				_let_down(m)
			else:
				if off:
					m.act = "down"
					m.s = maxf(float(m.s) - DOWN * 0.8 * delta * float(m.cling), float(w.low))
				if not f.is_empty(): _cling(m, w, float(m.s), f, float(m.cling))
				if off and float(m.s) <= float(w.low): _let_down(m)
				return
	elif m.act == "over" and _cast_off(w): m.act = "back"
	var t: float = _t + float(m.offset)
	var node: Node3D = m.node
	m.left = float(m.left) - delta
	var stay: bool = crew.to_quarters
	match m.act:
		"deck":
			node.position = _deck(m.bp)
			node.rotation = Vector3(0, lerp_angle(node.rotation.y, -float(w.side) * PI * 0.5 if stay else -float(w.side) * PI * 0.5 + 0.9 * sin(t * 0.13), minf(1.0, delta * 3.0)), 0)
			if stay:
				if not m.get("aside", false): _step_aside(m)
				Muster.stand_to(m, 2, t)
			else: CharacterRig.stand_pose(m, t, Vector3(0.15, 0, 0.05), Vector3(0.2, 0, -0.05), 0.4, 0.5, Vector3.ZERO, Vector3(0.25 * maxf(0.0, sin(t * 0.21)), 0.5 * sin(t * 0.37), 0))
			if m.get("aside", false) and not stay:
				m.aside = false
				m.left = randf_range(4.0, 20.0)
				m.path = crew.space.way(m.bp, w.foot, [], crew._benches + crew._helm)
				m.act = "walk"
				m.back = true
				if (m.path as Array).is_empty(): m.bp = w.foot
				return
			if float(m.left) <= 0.0 and not stay:
				var others: Array = men.filter(func(o: Dictionary) -> bool: return not is_same(o, m) and o.has("way")).map(func(o: Dictionary) -> Dictionary: return o.way)
				var free: Array = _ways.filter(func(q: Dictionary) -> bool: return _fair(q) and not others.any(func(o: Dictionary) -> bool: return is_same(o, q)))
				var to: Dictionary = free[randi() % free.size()] if not free.is_empty() else w
				if not _fair(to): to = w
				if not _fair(to):
					m.left = 6.0
					return
				var path: Array = crew.space.way(m.bp, to.foot, [], crew._benches + crew._helm)
				if is_same(to, w) or path.is_empty(): _go_up(m)
				else:
					m.way = to
					m.path = path
					m.act = "walk"
		"walk":
			var left := 0.85 * delta
			while left > 0.0 and not (m.path as Array).is_empty():
				var to: Vector2 = m.path[0]
				var d := (m.bp as Vector2).distance_to(to)
				if d > 0.001: node.rotation = Vector3(0, lerp_angle(node.rotation.y, atan2(-(to.x - m.bp.x), -(to.y - m.bp.y)), minf(1.0, delta * 6.0)), 0)
				var go := minf(d, left)
				m.bp = (m.bp as Vector2).move_toward(to, go)
				crew._stride(m, go, 0.85)
				left -= go
				if d <= go + 0.0001: m.path.pop_front()
			node.position = _deck(m.bp)
			CharacterRig.walk_pose(m, float(m.wphase), 1.0, t)
			crew.on_rungs(m)
			if (m.path as Array).is_empty():
				if stay or m.get("aside", false) or m.get("back", false):
					m.act = "deck"
					m.back = false
				else: _go_up(m)
		"over", "back":                                  # over the rail, round the aftermost shroud, and on to the ratlines; or that way back
			m.u = move_toward(float(m.u), 1.0 if m.act == "over" else 0.0, delta / 2.4)
			_over(m, w, float(m.u), t)
			if m.act == "over" and float(m.u) >= 1.0:
				m.act = "up"
				m.s = w.low
			elif m.act == "back" and float(m.u) <= 0.0:
				m.act = "deck"
				node.rotation = Vector3(0, node.rotation.y, 0)
				m.left = randf_range(10.0, 32.0)
		"up":
			m.s = minf(float(m.s) + UP * delta, float(m.goal))
			if stay: m.act = "down"
			_climb(m, w, float(m.s), t)
			if float(m.s) >= float(m.goal):
				m.act = "cross" if m.yard else "work"
				m.u = 0.0
				m.x = _near_x(w)
				m.left = randf_range(12.0, 24.0)
		"work":
			_climb(m, w, float(m.s), t)
			var hand := _on(w, float(m.s) + 1.45 + 0.22 * sin(t * 1.9), 0.10) + Vector3(-float(w.side) * (0.22 + 0.14 * sin(t * 1.9 + 1.0)), 0.0, -0.10)
			crew._bend_arm(m, "R", hand)
			m.parts.Torso.rotation = Vector3(-0.10, 0.25 * sin(t * 0.6), 0)
			m.parts.Head.rotation = Vector3(0.15, 0.4 * sin(t * 0.45), 0)
			if float(m.left) <= 0.0 or stay: m.act = "down"
		"cross", "uncross":                              # from the ratlines to the yard, and back
			m.u = move_toward(float(m.u), 1.0 if m.act == "cross" else 0.0, delta / 2.0)
			var u := smoothstep(0.0, 1.0, float(m.u))
			var a := _frame(m, w, float(m.goal))
			var b := _astride(m, w, float(m.x))
			var q := a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), u)
			node.transform = Transform3D(Basis(q).scaled(Vector3.ONE * float(m.scale)), a.origin.lerp(b.origin, u) + Vector3(0, 0.30 * sin(PI * u), 0))
			CharacterRig.pose(m, Vector3(1.7, 0, 0.2), Vector3(1.7, 0, -0.2), 0.9 - 0.5 * u, 0.5 - 0.1 * u, Vector3(-0.2, 0, 0), Vector3(0.1, 0, 0), 0.0, -1.1 + 0.5 * u, -0.8 + 0.3 * u, 0.3, 0.3, false)
			_spread(m, u)
			crew._bend_arm(m, "L", _yard(w, float(m.x) + 0.25))
			crew._bend_arm(m, "R", _yard(w, float(m.x) + 0.45))
			if m.act == "cross" and float(m.u) >= 1.0:
				m.act = "yard"
				m.to = randf_range(_near_x(w) + 0.25, _out(w))
				m.left = randf_range(16.0, 30.0)
			elif m.act == "uncross" and float(m.u) <= 0.0:
				m.act = "down"
				m.s = m.goal
		"yard":
			var home := float(m.left) <= 0.0 or stay
			var to: float = _near_x(w) if home else float(m.to)
			var d := to - float(m.x)
			var going := absf(d) > 0.02
			var hitch := maxf(0.0, sin(t * 4.0))
			if going: m.x = float(m.x) + signf(d) * minf(absf(d), 0.62 * hitch * delta)
			elif home:
				m.act = "uncross"
				m.u = 1.0
			elif randf() < delta * 0.12: m.to = clampf(float(m.x) + randf_range(-0.9, 0.9), _near_x(w) + 0.2, _out(w))
			node.transform = _astride(m, w, float(m.x))
			CharacterRig.pose(m, Vector3(1.0, 0, 0.1), Vector3(1.0, 0, -0.1), 0.25, 0.10, Vector3(-0.42 - (0.12 * hitch if going else 0.0), 0, 0), Vector3(0.22, 0.25 * sin(t * 0.5), 0), 0.0, -0.55, -0.45, 0.3, 0.3, false)
			_spread(m, 1.0)
			crew._bend_arm(m, "L", _yard(w, float(m.x) + 0.38 + (0.10 * hitch if going else 0.0)))
			var c := t * 2.6
			crew._bend_arm(m, "R", _yard(w, float(m.x) + 0.50) + (Vector3.ZERO if going else (w.yard as Node3D).basis * Vector3(0, 0.06 * sin(c) - 0.02, 0.12 * cos(c))))      # passing a lashing round the yard
		"slide": _slide(m, w, delta, t)
		"down":
			m.s = maxf(float(m.s) - DOWN * delta, float(w.low))
			_climb(m, w, float(m.s), t)
			if float(m.s) <= float(w.low):
				m.act = "back"
				m.u = 1.0
				m.bp = w.foot


var _aside_at := 0
## In a fight: out of the way of the guns and of everybody who has a post.
func _step_aside(m: Dictionary) -> void:
	if crew.muster == null or not crew.muster._posted or crew.muster._want < 0: return
	if Engine.get_process_frames() < _aside_at: return             # (Stage 2.25: one of them at a time)
	_aside_at = Engine.get_process_frames() + 3
	m.aside = true
	var taken: Array = crew.muster.posts.map(func(p: Dictionary) -> Vector2: return p.at) + crew.muster.men.map(func(o: Dictionary) -> Vector2: return o.at)
	for o: Dictionary in men: if o.job == "topman" and not is_same(o, m): taken.append(o.get("spot", o.bp))
	var best := Vector2.INF
	for s: Dictionary in crew.muster.clear_places():
		if (s.at as Vector2).distance_to(m.bp) > (best.distance_to(m.bp) if best.is_finite() else 99.0): continue
		if taken.any(func(q: Vector2) -> bool: return q.distance_to(s.at) < 0.62): continue
		best = s.at
	if not best.is_finite(): return
	var path: Array = crew.space.way(m.bp, best, [], crew._benches + crew._helm)
	if path.is_empty(): return
	m.spot = best
	m.path = path
	m.act = "walk"


func _go_up(m: Dictionary) -> void:
	var w: Dictionary = m.way
	m.act = "over"
	m.u = 0.0
	m.goal = float(w.long) - 1.85 - randf() * 0.25 * maxf(0.0, float(w.long) - float(w.low) - 4.0)
	m.yard = false
	if w.yard != null and _out(w) > _near_x(w) + 0.35 and randf() < 0.6:
		var y := (_yard(w, 0.6).y - 1.05 - (w.b as Vector3).y) / maxf(0.1, (w.a as Vector3).y - (w.b as Vector3).y) * float(w.long)
		if y > float(w.low) + 1.0 and y < float(w.long) - 1.2:
			m.goal = y
			m.yard = true


## Is the way clear? A lateen sail swings out over the lee shrouds of its mast: then it is the weather side or nothing.
func _fair(w: Dictionary) -> bool:
	if w.swings == null: return true
	var lee: float = ((crew.get_parent() as Node3D).global_basis.inverse() * (w.swings as Node3D).global_basis * Vector3(0, 0, 1)).normalized().x
	return lee * float(w.side) < 0.06


## How far out on her yard there is room for him under the lift, which comes down from the masthead to the yard's end.
func _out(w: Dictionary) -> float:
	var rise := (w.a as Vector3).y - _yard(w, 0.0).y + 0.5
	return float(w.reach) * 0.96 - 0.35 - 1.10 / maxf(0.05, rise / (float(w.reach) * 0.96))


func _deck(p: Vector2) -> Vector3:
	return Vector3(p.x, crew.space.height(p, crew.deck_height(p.y)), p.y)


## A place on the ratlines: s metres up the shroud, `across` to his right as he faces them.
func _on(w: Dictionary, s: float, across := 0.0) -> Vector3:
	var u := ((w.a as Vector3) - (w.b as Vector3)).normalized()
	return (w.b as Vector3) + u * s + _basis(w).x * across


## His own axes on the shroud: up along it, his back to the sea.
func _basis(w: Dictionary) -> Basis:
	var u := ((w.a as Vector3) - (w.b as Vector3)).normalized()
	var o := Vector3(float(w.side), 0, 0)
	var n := (o - u * u.dot(o)).normalized()
	return Basis(u.cross(n), u, n)


func _frame(m: Dictionary, w: Dictionary, s: float) -> Transform3D:
	var b := _basis(w)
	return Transform3D(b.scaled_local(Vector3.ONE * float(m.scale)), _on(w, s) + b.z * HOLD_OFF)


## Hand over hand: each hand and foot goes from one ratline to the next, the right hand with the left foot.
func _climb(m: Dictionary, w: Dictionary, s: float, _time: float) -> void:
	var node: Node3D = m.node
	node.transform = _frame(m, w, s)
	CharacterRig.pose(m, Vector3(2.2, 0, 0.1), Vector3(2.2, 0, -0.1), 0.6, 0.6, Vector3(-0.06, 0, 0.05 * sin(s / RUNG * TAU)), Vector3(0.22, 0, 0), 0.0, -0.9, -0.9, 0.4, 0.4, false)
	var inv := node.transform.affine_inverse()
	for j in 4:
		var u := s / RUNG + (0.5 if j == 1 or j == 2 else 0.0)
		var k := u - floorf(u)
		var swing := smoothstep(0.45, 1.0, k)
		var at := s + (swing - k) * RUNG + (1.52 if j < 2 else 0.24)
		var p := _on(w, at, (-0.17 if j % 2 == 0 else 0.17) * (1.0 if j < 2 else 0.75)) + _basis(w).z * (0.03 + 0.09 * sin(PI * swing))
		if j < 2: crew._bend_arm(m, "LR"[j], p, "rung")
		else: CharacterRig._reach(m, j - 2, inv * (p + _basis(w).z * 0.10), 0.15, 0.10)


func _over(m: Dictionary, w: Dictionary, u: float, t: float) -> void:
	var node: Node3D = m.node
	var aft: Array = w.aft
	var side: float = w.side
	var from := _deck(w.foot)
	var on := _frame(m, w, float(w.low))
	var back: Vector3 = (aft[1] as Vector3).lerp(aft[0], float(w.low) / float(w.long))
	var rail := back + Vector3(side * 0.02, 0.10, 0.48)                       # on the rail, abaft the last shroud
	var p: Vector3
	if u < 0.45: p = from.lerp(rail, smoothstep(0.0, 1.0, u / 0.45)) + Vector3(0, 0.25 * sin(PI * u / 0.45), 0)
	else: p = rail.lerp(on.origin, smoothstep(0.0, 1.0, (u - 0.45) / 0.55)) + Vector3(side * 0.16 * sin(PI * (u - 0.45) / 0.55), 0, 0)
	var stand := Basis(Vector3.UP, -side * PI * 0.5)                          # facing outboard ..
	var q := stand.get_rotation_quaternion().slerp(Basis(Vector3.UP, 0.0).get_rotation_quaternion(), smoothstep(0.2, 0.5, u)).slerp(on.basis.get_rotation_quaternion(), smoothstep(0.55, 1.0, u))      # .. then forward .. then in to the ropes
	node.transform = Transform3D(Basis(q).scaled(Vector3.ONE * float(m.scale)), p)
	var c := sin(u * TAU * 2.0)
	CharacterRig.pose(m, Vector3(1.8, 0, 0.2), Vector3(1.8, 0, -0.2), 0.55 + 0.55 * c, 0.55 - 0.55 * c, Vector3(-0.15, 0, 0), Vector3(0.05, 0, 0), 0.0, -0.9 - 0.4 * c, -0.9 + 0.4 * c, 0.4, 0.4, false)
	var hold := (aft[1] as Vector3).lerp(aft[0], (float(w.low) + 1.25) / float(w.long))
	crew._bend_arm(m, "L" if side > 0.0 else "R", hold)
	crew._bend_arm(m, "R" if side > 0.0 else "L", hold.lerp(_on(w, float(w.low) + 1.5, 0.17 if side > 0.0 else -0.17), smoothstep(0.45, 0.9, u)) + Vector3(0, 0.12, 0))


# ------------------------------------------------------------------ out on the yard
func _yard(w: Dictionary, x: float) -> Vector3:
	var piv: Node3D = w.yard
	return crew._model_pos_of(piv, Vector3(float(w.side) * x, 0.10, 0.0))


func _near_x(w: Dictionary) -> float:
	return 0.75 if w.yard == null else clampf(absf(_on(w, float(w.long) * 0.8).x) + 0.1, 0.6, float(w.reach) * 0.4)


## Astride it, looking out along it.
func _astride(m: Dictionary, w: Dictionary, x: float) -> Transform3D:
	var at := _yard(w, x)
	var out := (_yard(w, x + 1.0) - at).normalized()
	var z := -out
	var side_ := Vector3.UP.cross(z).normalized()
	var up := z.cross(side_)
	return Transform3D(Basis(side_, up, z).scaled_local(Vector3.ONE * float(m.scale)), at - up * (float(m.hip_z) * float(m.scale) - 0.10))


func _spread(m: Dictionary, u: float) -> void:
	(m.parts.LegL as Node3D).rotation.z = -0.03 - 0.30 * u
	(m.parts.LegR as Node3D).rotation.z = 0.03 + 0.30 * u
