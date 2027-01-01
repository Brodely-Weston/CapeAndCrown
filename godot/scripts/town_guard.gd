class_name TownGuard
## Stage 2.68: the guards of a town: where they stand (either side of a gate, before a castle, a palace or a town hall, on the quay), the rounds they go between, and the tops of its walls, along which some
## of them walk. A shelter of boards with a rack of arms stands by the first of the posts. TownWalk.guard holds all of it: {posts: [place..], beats: [place..], tracks: [{pts, foot}..]}; who has the watch, and
## when, is the townsfolk's business (role "guard", act "guard").

const SIZES := {"capital": {"men": 16, "wall": 4, "posts": 9, "huts": 3}, "port": {"men": 10, "wall": 2, "posts": 6, "huts": 2}, "village": {"men": 4, "wall": 0, "posts": 2, "huts": 1}}
const WALL_TOP := 8.2                # of the piece of wall (town_walls.gd)

static var _hut: ArrayMesh


static func size_of(walk: TownWalk) -> Dictionary:
	var s: String = walk.plan.layout.spec.get("size", "port") if walk.plan.layout else "port"
	return SIZES.get(s, SIZES.port)


static func _meets(walk: TownWalk) -> Array:
	if walk.plan.layout == null: return []
	var out: Array = []
	for m: Array in walk.plan.layout.meets:
		if not m[2] in ["square", "quay"] or out.size() > 14: continue
		for r: float in [0.0, 1.5, 3.0, 5.0]:
			var q := (m[0] as Vector2) + Vector2(r, r * 0.4)
			if walk.free_at(q):
				if not out.any(func(o: Dictionary) -> bool: return (o.c as Vector2).distance_to(q) < 12.0): out.append({"c": q})
				break
	return out


static func yaw(f: Vector2) -> float: return atan2(-f.x, -f.y)


## (TownWalk._step_pieces, before the lamps are set up and the ways are laid.)
static func lay(walk: TownWalk) -> Dictionary:
	var plan := walk.plan
	var S := size_of(walk)
	var posts: Array = []
	var stands: Array = []                                            # [where, which way it looks, how much it matters]
	for g: Array in plan.gates:
		var o: Vector2 = g[1]
		for e: float in [-1.0, 1.0]: stands.append([(g[0] as Vector2) - o * 2.6 + o.orthogonal() * e * 2.5, -o, 0])
	var spec: Dictionary = plan.layout.spec if plan.layout else {}
	if spec.has("castle") and plan.castle != Vector2.INF:
		var k: Array = spec.castle
		var o := plan.side * float(k[4][0]) - plan.out * float(k[4][1])
		var h := Vector2(absf(float(k[2]) - float(k[0])), absf(float(k[3]) - float(k[1]))) * 0.5
		if float(k[4][0]) != 0.0: h = Vector2(h.y, h.x)
		for e: float in [-1.0, 1.0]: stands.append([plan.castle + o * (h.y + 1.3) + o.orthogonal() * e * 3.3, o, 0])
	for b: Dictionary in plan.buildings:
		if not b.role in ["Palace", "Council", "Bank", "Guild", "Guard"]: continue
		var az: Vector2 = b.az
		for e: float in [-1.0, 1.0]: stands.append([(b.sill as Vector2) + az * 1.0 + az.orthogonal() * e * 1.7, az, {"Palace": 1, "Guard": 1, "Council": 2}.get(b.role, 4)])
	if plan.quay.size() > 4:
		for t: float in [-14.0, 16.0]:
			var best: Array = plan.quay[0]
			for q: Array in plan.quay: if absf(float(q[2]) - t) < absf(float(best[2]) - t): best = q
			stands.append([(best[0] as Vector2) - (best[1] as Vector2) * 4.2, -(best[1] as Vector2), 3])
	for r: Dictionary in _meets(walk): stands.append([r.c + Vector2(3.4, 0.6), Vector2(-1, 0), 5])
	stands.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	var huts := 0
	var doors: Array = []                # (a step out from each house's door)
	for b: Dictionary in walk.plan.buildings:
		doors.append((b.sill as Vector2) + (b.az as Vector2) * 0.9)          # (Stage 2.79: and one across the door of a tower in Lisbon's wall)
		if not (b.meta.has("door") and b.meta.has("front")): continue
		var d: Vector3 = b.at * Vector3(float(b.meta.door[0]), 0, -float(b.meta.front) - 0.7)
		doors.append(Vector2(d.x, d.z))
	for s: Array in stands:
		if posts.size() >= int(S.posts): break
		var q: Vector2 = s[0]
		var f: Vector2 = s[1]
		if not _clear(walk, q, 0.45) or posts.any(func(p: Dictionary) -> bool: return Vector2(p.pos.x, p.pos.z).distance_to(q) < 1.6): continue
		posts.append({"pos": Vector3(q.x, walk.ground_y(q), q.y), "yaw": yaw(f), "pose": "stand", "post": true})
		if huts < int(S.huts) and (posts.size() % 2 == 1 or int(S.posts) <= 2):
			for off: Vector2 in [f.orthogonal() * 1.5, f.orthogonal() * -1.5, f.orthogonal() * 2.1 - f * 0.6, f.orthogonal() * -2.1 - f * 0.6, -f * 1.6]:
				var c := q + off
				if not _clear(walk, c, 0.95) or posts.any(func(p: Dictionary) -> bool: return Vector2(p.pos.x, p.pos.z).distance_to(c) < 1.0): continue
				if doors.any(func(d: Vector2) -> bool: return d.distance_to(c) < 2.2): continue          # (Stage 2.73: a shelter stood across the door of Bonotsu's bank)
				if absf(walk.ground_y(c + f * 0.6) - walk.ground_y(c - f * 0.6)) > 0.25: continue
				_set_up(walk, c, f)
				huts += 1
				break
	# the rounds: gates, doors, quay and squares, in order round the middle of the town, so that they go about and not to and fro
	var beats: Array = []
	for r: Dictionary in _meets(walk): beats.append({"pos": Vector3(r.c.x, walk.ground_y(r.c), r.c.y), "yaw": 0.0, "pose": "idle"})
	for p: Dictionary in posts:
		var back := Vector3(sin(float(p.yaw)), 0, cos(float(p.yaw))) * -1.3
		beats.append({"pos": Vector3(p.pos.x + back.x, walk.ground_y(Vector2(p.pos.x + back.x, p.pos.z + back.z)), p.pos.z + back.z), "yaw": p.yaw, "pose": "idle"})
	beats = beats.filter(func(p: Dictionary) -> bool: return _clear(walk, Vector2(p.pos.x, p.pos.z), 0.3))
	var mid := Vector3.ZERO
	for p: Dictionary in beats: mid += (p.pos as Vector3) / maxf(1.0, beats.size())
	beats.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return atan2(a.pos.z - mid.z, a.pos.x - mid.x) < atan2(b.pos.z - mid.z, b.pos.x - mid.x))
	return {"posts": posts, "beats": beats, "tracks": _tracks(walk) if int(S.wall) > 0 or spec.has("castle") else []}


static func _clear(walk: TownWalk, q: Vector2, r: float) -> bool:
	if not walk.free_at(q): return false
	for i in 8: if not walk.free_at(q + Vector2.from_angle(i * TAU / 8.0) * r): return false
	return true


## The tops of the walls, in stretches one can walk: from tower to tower, and as long as one piece is level with the next. foot: the ground inside, by the middle of it.
static func _tracks(walk: TownWalk) -> Array:
	var plan := walk.plan
	var out: Array = []
	var towers: Array = []
	for it: Array in plan.bp.items:
		if String(it[0]).begins_with("Tower"): for x: Transform3D in it[1]: towers.append(Vector2(x.origin.x, x.origin.z) - plan.origin)
	for it: Array in plan.bp.items:
		if not String(it[0]).begins_with("Wall") or String(it[0]).trim_prefix("Wall") in Props.LOW: continue
		var run := PackedVector3Array()
		var ends := func() -> void:
			if run.size() >= 2:
				var L := 0.0
				for i in run.size() - 1: L += run[i].distance_to(run[i + 1])
				if L > 9.0: out.append({"pts": run.duplicate(), "long": L})
			run.clear()
		for x0: Transform3D in it[1]:
			var x := x0
			var q := Vector2(x.origin.x, x.origin.z) - plan.origin
			if x.basis.y.length() < 0.9:
				ends.call()
				continue
			if plan.quay.is_empty() or plan.quay_at(q)[0] > plan.quay_w: x.origin.y += plan.raised(q)
			x.origin -= Vector3(plan.origin.x, 0, plan.origin.y)
			for k in 7:
				var p: Vector3 = x * Vector3(-5.5 + k * 11.0 / 6.0, WALL_TOP, 0)
				if towers.any(func(t: Vector2) -> bool: return t.distance_to(Vector2(p.x, p.z)) < 4.1) or not plan.ground_rect().has_point(Vector2(p.x, p.z)):
					ends.call()
					continue
				if not run.is_empty() and (absf(run[-1].y - p.y) > 0.8 or run[-1].distance_to(p) > 3.2): ends.call()
				run.append(p)
		ends.call()
	for t: Dictionary in out:
		var m: Vector3 = t.pts[t.pts.size() / 2]
		var best := Vector2.INF
		for r: float in [2.6, 3.4, 4.4, 6.0, 8.0]:
			for i in 16:
				var q := Vector2(m.x, m.z) + Vector2.from_angle(i * TAU / 16.0) * r
				if best == Vector2.INF and _clear(walk, q, 0.4) and plan.inside_outline(q): best = q
		t.foot = best
	out = out.filter(func(t: Dictionary) -> bool: return t.foot != Vector2.INF)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.long) > float(b.long))
	return out


## A shelter of boards, open before, under a little roof, with halberds and a shield in a rack at its side.
static func _set_up(walk: TownWalk, c: Vector2, f: Vector2) -> void:
	if _hut == null:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var W := HandProps.WOOD
		var P := HandProps.PALE.darkened(0.12)
		for x: float in [-0.55, 0.55]:
			for z: float in [-0.5, 0.5]: HandProps._box(s, Vector3(x, 1.05, z), Vector3(0.09, 2.1, 0.09), W)
			for i in 5: HandProps._box(s, Vector3(x, 1.03, -0.36 + i * 0.18), Vector3(0.035, 1.98, 0.17), P.darkened(0.05 * (i % 2)))
		for i in 6: HandProps._box(s, Vector3(-0.42 + i * 0.168, 1.03, 0.5), Vector3(0.16, 1.98, 0.035), P.darkened(0.05 * (i % 2)))
		HandProps._box(s, Vector3(0, 0.03, 0), Vector3(1.1, 0.06, 1.0), P.darkened(0.15))
		HandProps._box(s, Vector3(0, 2.08, -0.5), Vector3(1.2, 0.09, 0.09), W)
		# its roof, two slopes of boards
		s.set_smooth_group(-1)
		for e: float in [-1.0, 1.0]:
			var q := [Vector3(0, 2.62, -0.72), Vector3(0, 2.62, 0.68), Vector3(e * 0.78, 2.06, 0.68), Vector3(e * 0.78, 2.06, -0.72)]
			for lift: float in [0.0, -0.05]:
				var n := Vector3(e * 0.58, 0.81, 0) * (1.0 if lift == 0.0 else -1.0)
				var a := q.map(func(v: Vector3) -> Vector3: return v + Vector3(0, lift, 0))
				for t: Array in [[0, 1, 2], [0, 2, 3]]:
					var o: Array = t.duplicate()
					if ((a[o[1]] as Vector3) - a[o[0]]).cross((a[o[2]] as Vector3) - a[o[0]]).dot(n) > 0.0: o = [t[0], t[2], t[1]]
					for i: int in o:
						s.set_color(W.lightened(0.06))
						s.set_normal(n)
						s.add_vertex(a[i])
		for z: float in [-0.52, 0.5]:
			for e: Array in [[Vector3(-0.60, 2.12, z), Vector3(0.60, 2.12, z), Vector3(0, 2.58, z)]]:
				for o: Array in [[0, 1, 2], [0, 2, 1]]:
					for i: int in o:
						s.set_color(P)
						s.set_normal(Vector3(0, 0, -1 if o[1] == 2 else 1))
						s.add_vertex(e[i])
		# the rack
		HandProps._box(s, Vector3(0.78, 0.95, -0.18), Vector3(0.10, 0.06, 0.62), W)
		HandProps._box(s, Vector3(0.78, 0.16, -0.18), Vector3(0.16, 0.08, 0.66), W)
		for i in 3:
			var z := -0.40 + i * 0.22
			HandProps._box(s, Vector3(0.82, 1.05, z), Vector3(0.035, 2.05, 0.035), P)
			HandProps._box(s, Vector3(0.82, 2.18, z), Vector3(0.03, 0.26, 0.05), Color(0.62, 0.64, 0.66))
			HandProps._box(s, Vector3(0.82, 1.98, z - 0.07), Vector3(0.025, 0.17, 0.12), Color(0.55, 0.57, 0.60))
		_hut = s.commit()
	var mi := MeshInstance3D.new()
	mi.name = "GuardPost"
	mi.mesh = _hut
	mi.material_override = HandProps._material()
	mi.visibility_range_end = 170.0
	mi.transform = Transform3D(Basis(Vector3.UP, yaw(f)), Vector3(c.x, minf(walk.ground_y(c), minf(walk.ground_y(c + f * 0.5), walk.ground_y(c - f * 0.5))) + 0.01, c.y))
	walk.add_child(mi)
	walk._stand_box(mi.transform, AABB(Vector3(-0.62, -0.2, -0.56), Vector3(1.5, 2.6, 1.12)), "guard_post")


# ------------------------------------------------------------------ the men
## Where the next of his rounds takes him. Those with a post stand at it between one round and the next; the others stop at one now and then.
static func next(folk: Townsfolk, p: Dictionary) -> Dictionary:
	var G: Dictionary = folk.walk.guard
	if p.get("track", -1) >= 0:
		var t: Dictionary = G.tracks[p.track]
		return {"pos": Vector3(t.foot.x, folk.walk.ground_y(t.foot), t.foot.y), "yaw": 0.0, "pose": "stand"}
	p.beat = int(p.get("beat", int(p.id) * 3)) + 1
	var every := 3 if int(p.id) % 2 == 0 else 7
	if int(p.beat) % every == 0 and not G.posts.is_empty():
		var v: Dictionary = folk._pick(G.posts, p, false)
		if not v.is_empty(): return v
	if G.beats.is_empty(): return folk._pick(folk.shop_points + folk.dock_points, p)
	if not p.has("leg"): p.leg = int(p.id) * 5 % G.beats.size()
	p.leg = posmod(int(p.leg) + (1 if int(p.id) % 4 < 2 else -1), G.beats.size())
	return G.beats[p.leg]


## One who has the walls: up when nobody is looking, and then to and fro between the towers, with a look over the edge at each end.
static func on_wall(folk: Townsfolk, p: Dictionary, delta: float) -> void:
	var t: Dictionary = folk.walk.guard.tracks[p.track]
	var pts: PackedVector3Array = t.pts
	var node: Node3D = p.node
	if not p.has("along"):
		p.along = fmod(float(p.id) * 13.7, float(t.long))
		p.way = 1.0
		p.rests = 0.0
	if float(p.rests) > 0.0:
		p.rests = float(p.rests) - delta
		p.arrived = true
		if p.seen: folk._pose(p, false, delta)
		if float(p.rests) > 0.0: return
		p.arrived = false
	var go := 0.95 * delta
	p.along = float(p.along) + go * float(p.way)
	if float(p.along) <= 0.0 or float(p.along) >= float(t.long):
		p.along = clampf(float(p.along), 0.0, float(t.long))
		p.way = -float(p.way)
		p.rests = 6.0 + fmod(float(p.id) * 3.1 + folk._t, 9.0)
	var s: float = p.along
	var at := pts[-1]
	var f := pts[-1] - pts[-2]
	for i in pts.size() - 1:
		var d := pts[i].distance_to(pts[i + 1])
		if s <= d:
			at = pts[i].lerp(pts[i + 1], s / maxf(d, 0.001))
			f = pts[i + 1] - pts[i]
			break
		s -= d
	f *= float(p.way) if float(p.rests) <= 0.0 else -float(p.way)
	node.global_position = at
	if float(p.rests) > 0.0:                                         # (out over the country)
		var mid := Vector3(folk.walk.plan.shore.x, 0, folk.walk.plan.shore.y)
		var n := Vector3(-f.z, 0, f.x)
		f = n if n.dot(at - mid) > 0.0 else -n
	node.rotation = Vector3(0, lerp_angle(node.rotation.y, atan2(-f.x, -f.z), minf(1.0, delta * 4.0)), 0)
	p.bp = Vector2(at.x, at.z)
	p.stand = p.bp
	p.phase = float(p.phase) + CharacterRig.steps(p, go, 0.95)
	if p.seen and float(p.rests) <= 0.0: folk._walk_show(p, delta)


## Down again, or not up yet.
static func down(folk: Townsfolk, p: Dictionary) -> void:
	p.aloft = false
	var q: Vector2 = folk.walk.guard.tracks[p.track].foot
	(p.node as Node3D).global_position = Vector3(q.x, folk.walk.ground_y(q), q.y)
	p.bp = q
	p.stand = q
	p.arrived = true
