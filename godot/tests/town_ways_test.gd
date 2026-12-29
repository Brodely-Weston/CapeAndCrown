extends SceneTree
## Stage 2.49: is every way in a town open? Captains with real bodies go down every street from end to end, over every square, along the whole quay, out on every jetty and back, and from the quay to the far
## end of every street, by the ways the townsfolk have. Whoever is held up says where and by what. Then: nothing unseen stands in a street; the ground meets the quay's deck; no ledge lies across a street;
## every street leads somewhere; every room of every house can be reached from the ship.
##   PORT=lagos godot --headless --path godot --fixed-fps 30 -s tests/town_ways_test.gd
const AT_ONCE := 28
var bad := 0
var s: Node
var plan
var lay
var map: RID


func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


func _top(q: Vector2, from := 2.2, mask := 1) -> float:
	var y: float = s.town.ground_y(q)
	var hit: Dictionary = s.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, y + from, q.y), Vector3(q.x, y - 6.0, q.y), mask))
	return hit.position.y if hit else -INF


func _tu(q: Vector2) -> String: return "(%.0f, %.0f)" % [lay.tu(q).x, lay.tu(q).y]


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var way: Callable = load("res://scripts/town_walk.gd").way
	G.port_id = OS.get_environment("PORT") if OS.has_environment("PORT") else "lisbon"
	G.arrival = "in_town"
	G.minutes = 660.0
	G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame
	await process_frame
	s = current_scene
	while not s.ready_to_play: await process_frame
	plan = s.town.plan
	lay = plan.layout
	map = s.get_world_3d().navigation_map
	for i in 5: await physics_frame
	var ship: Vector3 = s.town.ship_at.spawn
	for i in 200:
		if not way.call(map, ship, ship + Vector3(-3, 0, -3)).is_empty(): break
		await physics_frame
	s.folk.process_mode = Node.PROCESS_MODE_DISABLED
	s.player.collision_layer = 0
	# ---- where to go
	var trips: Array = []                                    # [name, [points]]
	var v3 := func(q: Vector2) -> Vector3: return Vector3(q.x, s.town.ground_y(q) + 0.1, q.y)
	var quay: Array = []
	if not plan.quay.is_empty():
		for i in plan.quay.size() - 1:
			var a: Vector2 = plan.quay[i][0] - plan.quay[i][1] * plan.quay_w * 0.5
			var b: Vector2 = plan.quay[i + 1][0] - plan.quay[i + 1][1] * plan.quay_w * 0.5
			var n := maxi(1, int(a.distance_to(b) / 7.0))
			for k in n: quay.append(a.lerp(b, k / float(n)) if i > 0 or k > 0 else a.move_toward(b, 2.5))
			if i == plan.quay.size() - 2: quay.append(b.move_toward(a, 2.5))
		trips.append(["the quay", quay])
	var middle: Vector2 = quay[quay.size() / 2] if quay.size() else Vector2(ship.x, ship.z)
	for i in plan.jetties.size():
		var pts: Array = plan.jetties[i][0]
		var d: Vector2 = plan.jetties[i][1][-1]
		trips.append(["jetty %d" % i, [middle] + pts.slice(0, -1) + [(pts[-1] as Vector2) - d * 2.2, middle]])
	for q in lay.squares:
		if q.opt.get("role", "") == "castle":                  # in at its gate, up to the keep, and out
			trips.append([q.name, [middle, q.c, middle]])
			continue
		var c: Array = []
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(0, 0)]: c.append(q.c + q.ax * e.x * maxf(0.0, q.h.x - 1.5) + q.az * e.y * maxf(0.0, q.h.y - 1.5))
		trips.append([q.name, c])
	for q in lay.streets:
		if q.get("way_in", false) and plan.gates.any(func(g: Array) -> bool: return (g[0] as Vector2).distance_to(q.pts[0]) < 3.0): continue           # (up to a shut gate)
		var p: Array = [q.pts[0]]
		for i in range(1, q.pts.size()): if (p[-1] as Vector2).distance_to(q.pts[i]) > 6.0 or i == q.pts.size() - 1: p.append(q.pts[i])
		trips.append([q.name + (" (steps)" if q.steps else ""), p])
		trips.append(["quay - " + q.name, [middle, q.pts[-1]]])
	for g: Array in plan.gates: trips.append(["gate", [middle, (g[0] as Vector2) - (g[1] as Vector2) * 3.0]])
	# ---- on foot
	var P = load("res://tests/legs.gd")
	var t0 := Time.get_ticks_msec()
	var held: Array = []
	var tight: Array = []                                    # (between two things that stand too close to one another for his shoulders: seen, and gone round)
	var round_about: Array = []
	var no_way: Array = []
	var metres := 0.0
	var todo := trips.duplicate()
	var on: Array = []
	var frames := 0
	while (not todo.is_empty() or not on.is_empty()) and frames < 40000:
		while on.size() < AT_ONCE and not todo.is_empty():
			var t: Array = todo.pop_front()
			var c: CharacterBody3D = P.new()
			s.add_child(c)
			c.collision_layer = 0
			c.input_enabled = false
			var from: Vector3 = NavigationServer3D.map_get_closest_point(map, v3.call(t[1][0]))
			c.global_position = from + Vector3(0, 0.15, 0)
			on.append({"name": t[0], "to": t[1].slice(1), "p": c, "path": PackedVector3Array(), "i": 0, "at": from, "since": 0})
		await physics_frame
		frames += 1
		for e: Dictionary in on.duplicate():
			var c: CharacterBody3D = e.p
			var here := c.global_position
			if e.path.is_empty():
				if e.to.is_empty():
					c.queue_free()
					on.erase(e)
					continue
				var to: Vector3 = v3.call(e.to[0])
				var w: PackedVector3Array = s.town.routes.way(map, here, to, 0.3) if e.name.begins_with("quay -") or e.name == "gate" else way.call(map, here, to)
				var end := NavigationServer3D.map_get_closest_point(map, to)
				var L := 0.0
				for i in range(1, w.size()): L += w[i - 1].distance_to(w[i])
				if w.is_empty() or w[-1].distance_to(end) > ((2.0 if e.name == "gate" else 0.8) if s.town.free_at(e.to[0]) else 4.0) or Vector2(end.x - to.x, end.z - to.z).length() > (4.5 if s.town.free_at(e.to[0]) else 9.0):
					no_way.append("%s at %s (%s, %.1f m short, the net %.1f off)" % [e.name, _tu(e.to[0]), "free" if s.town.free_at(e.to[0]) else "something there", w[-1].distance_to(end) if w.size() else 999.0, Vector2(end.x - to.x, end.z - to.z).length()])
					e.to.pop_front()
					continue
				if not e.name.begins_with("quay -") and not e.name.begins_with("jetty") and e.name != "gate" and L > here.distance_to(to) * 1.8 + 7.0: round_about.append("%s to %s: %.0f m for %.0f" % [e.name, _tu(e.to[0]), L, here.distance_to(to)])
				metres += L
				e.path = w
				e.i = 1
				e.at = here
				e.since = 0
			while e.i < e.path.size() and Vector2(here.x - e.path[e.i].x, here.z - e.path[e.i].z).length() < (0.42 if e.since < 40 else 0.9): e.i += 1          # (one who circles round a mark isn't held up)
			if e.i >= e.path.size():
				e.path = PackedVector3Array()
				e.to.pop_front()
				c.auto_move = Vector2.ZERO
				continue
			var d := Vector2(e.path[e.i].x - here.x, e.path[e.i].z - here.z).normalized()
			c.auto_move = d
			e.since += 1
			if here.distance_to(e.at) > 0.4: e.at = here; e.since = 0
			if e.since > 75:
				var by := ""
				var thing := false
				if e.i < e.path.size(): by = "(to %.1f %.1f, %.1f higher) " % [e.path[e.i].x - here.x, e.path[e.i].z - here.z, e.path[e.i].y - here.y]
				for i in c.get_slide_collision_count(): by += "[%s %.2f up, normal %.1v] " % [(c.get_slide_collision(i).get_collider_shape() as CollisionShape3D).shape.get_class().left(8), c.get_slide_collision(i).get_position().y - here.y, c.get_slide_collision(i).get_normal()]
				var hit := KinematicCollision3D.new()
				if c.test_move(c.global_transform.translated(Vector3.UP * 0.05), Vector3(d.x, 0, d.y) * 0.6, hit):
					if (hit.get_collider_shape() as CollisionShape3D).shape is ConvexPolygonShape3D or (hit.get_collider_shape() as CollisionShape3D).shape is BoxShape3D: thing = true
					by += "[before him: %s %.2f up, normal %.1v] " % [(hit.get_collider() as Node).name, hit.get_position().y - here.y, hit.get_normal()]
				if c.get_floor_normal().y < 0.75: by += "a slope of %.0f degrees " % rad_to_deg(acos(c.get_floor_normal().y))
				for i in c.get_slide_collision_count():
					var k := c.get_slide_collision(i)
					if k.get_normal().y < 0.6 and (k.get_collider_shape() as CollisionShape3D).shape is ConvexPolygonShape3D or (k.get_collider_shape() as CollisionShape3D).shape is BoxShape3D: thing = true
					if k.get_normal().y < 0.6: by += "%s %.1f m up" % ["the edge of town" if (k.get_collider() as CollisionObject3D).collision_layer == 2 else str((k.get_collider() as Node).name), k.get_position().y - here.y]
				if not by.contains("before him") and not by.contains("a slope") and not by.contains(" up ") and not by.ends_with(" up") and not by.contains("the edge"):          # (nothing before him: he circles round a mark he has passed)
					e.i += 1
					e.since = 0
					if e.i < e.path.size(): continue
				elif Vector2(here.x - e.path[-1].x, here.z - e.path[-1].z).length() > 1.8: (tight if thing else held).append("%s at %s by %s" % [e.name, _tu(Vector2(here.x, here.z)), by])
				c.global_position = NavigationServer3D.map_get_closest_point(map, v3.call(e.to[0])) + Vector3(0, 0.15, 0)
				e.path = PackedVector3Array()
				e.to.pop_front()
				c.auto_move = Vector2.ZERO
	ok("every street, square, jetty and the quay can be walked from end to end", held.size() <= trips.size() / 50 and todo.is_empty(), "%.1f km in %d trips; held up %d times: %s" % [metres / 1000.0, trips.size(), held.size(), held.slice(0, 12)])
	ok("nor squeezed in between two things", tight.size() <= 3, "%d: %s" % [tight.size(), tight.slice(0, 8)])
	ok("and a way leads to each", no_way.is_empty(), "%d: %s" % [no_way.size(), no_way.slice(0, 12)])
	ok("nobody has to go far round what stands in a street", round_about.is_empty(), "%d: %s" % [round_about.size(), round_about.slice(0, 10)])
	print("      %.0f s, %d frames" % [(Time.get_ticks_msec() - t0) / 1000.0, frames])
	# ---- nothing unseen
	var sp: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	var body := CylinderShape3D.new()
	body.radius = 0.25
	body.height = 1.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 0xffffffff & ~256
	var unseen: Array = []
	var ledges: Array = []
	var spots: Array = []
	for t: Array in trips:
		if String(t[0]).begins_with("quay -") or t[0] == "gate" or lay.squares.any(func(x): return x.name == t[0] and x.opt.get("role", "") == "castle"): continue
		for i in range(1, t[1].size()):
			if String(t[0]).begins_with("jetty") and (i < 2 or i > t[1].size() - 2): continue          # (the way there is not a straight one)
			var a: Vector2 = t[1][i - 1]
			var b: Vector2 = t[1][i]
			var last := INF
			var was := a
			for k in int(a.distance_to(b) / 0.5) + 1:
				var x := a.move_toward(b, k * 0.5)
				var y: float = s.town.ground_y(x)
				if last != INF and y != -INF and absf(y - last) > 0.36 and s.town.free_at(x) and s.town.free_at(was) and not String(t[0]).begins_with("jetty"): ledges.append("%s at %s %.2f" % [t[0], _tu(x), y - last])
				last = y
				was = x
				q.transform = Transform3D(Basis(), Vector3(x.x, y + 1.05, x.y))
				for h: Dictionary in sp.intersect_shape(q, 4):
					var o: CollisionObject3D = h.collider
					if o is CharacterBody3D: continue
					var sh: Shape3D = (o.shape_owner_get_owner(o.shape_find_owner(h.shape)) as CollisionShape3D).shape
					if o.collision_layer == 2 or not (sh is HeightMapShape3D or sh is ConcavePolygonShape3D) and not _seen(Vector3(x.x, y + 1.05, x.y)): unseen.append("%s at %s: %s" % [t[0], _tu(x), _what(h, x)])
					break
	ok("nothing unseen stands in the way", unseen.is_empty(), "%d: %s" % [unseen.size(), unseen.slice(0, 10)])
	ok("no ledge lies across a street", ledges.size() <= 2, "%d: %s" % [ledges.size(), ledges.slice(0, 10)])
	# ---- the quay and the land behind it
	var gap: Array = []
	var n_ := 0
	for i in plan.quay.size() - 1:
		var a: Vector2 = plan.quay[i][0]
		var b: Vector2 = plan.quay[i + 1][0]
		for k in int(a.distance_to(b)) + 1:
			var f := k / maxf(1.0, a.distance_to(b))
			var o: Vector2 = (plan.quay[i][1] as Vector2).lerp(plan.quay[i + 1][1], f).normalized()
			var edge: Vector2 = a.lerp(b, f) - o * plan.quay_w
			var last: float = plan.DECK
			for u: float in [0.1, 0.5, 1.0, 1.5, 2.0]:
				var x: Vector2 = edge - o * u
				if plan.building_at(x) >= 0 or plan.within(x) < 1.0: break
				var y: float = s.town.ground_y(x)
				n_ += 1
				if absf(y - last) > (0.3 if u < 0.2 else 0.42) and s.town.free_at(x): gap.append("%s %.2f" % [_tu(x), y - last])
				last = y
	ok("the land comes up to the quay's deck", gap.is_empty(), "%d of %d: %s" % [gap.size(), n_, gap.slice(0, 10)])
	# ---- streets lead somewhere
	var loose: Array = []
	for e in lay.streets:
		if e.kind == "path" or e.get("way_in", false): continue
		var met := 0
		for p: Vector2 in [e.pts[0], e.pts[-1]]:
			var near := false
			for x in lay.streets:
				if x == e: continue
				for z: Vector2 in [x.pts[0], x.pts[-1]]:                 # (or another comes out on it)
					for i in e.pts.size() - 1: near = near or Geometry2D.get_closest_point_to_segment(z, e.pts[i], e.pts[i + 1]).distance_to(z) < e.w * 0.5 + 1.6
				for i in x.pts.size() - 1: near = near or Geometry2D.get_closest_point_to_segment(p, x.pts[i], x.pts[i + 1]).distance_to(p) < x.w * 0.5 + 1.6
			for x in lay.squares: near = near or (absf((p - x.c).dot(x.ax)) < x.h.x + 1.6 and absf((p - x.c).dot(x.az)) < x.h.y + 1.6)
			if not plan.quay.is_empty() and plan.quay_at(p)[0] < plan.quay_w + 3.0: near = true
			if near: met += 1
		if met == 0: loose.append(e.name)
	ok("every street joins another, a square or the quay", loose.is_empty(), str(loose))
	# ---- every room
	var missed: Array = []
	var rooms := 0
	for b in plan.buildings:
		for k in b.meta.levels.size():
			var tos: Array = (b.fit.spots + b.fit.work + ([b.fit.keeper] if not b.fit.keeper.is_empty() else [])).filter(func(v): return absf(v.pos.y - b.meta.levels[k]) < 0.1).map(func(v): return b.at * v.pos)
			for x: float in [0.0, -1.5, 1.5]: tos.append(b.at * Vector3(x, b.meta.levels[k], 0.3))
			if b.meta.type == "court": tos.append(b.at * Vector3(0, b.meta.levels[k], -(float(b.meta.inner[1]) + 2.0)))          # (the middle of that is its court: its rooms are at the back)
			rooms += 1
			if not tos.any(func(to: Vector3) -> bool:
				var p: PackedVector3Array = way.call(map, ship, to)
				return not p.is_empty() and p[-1].distance_to(to) <= 1.0): missed.append("%s L%d %s" % [b.key, k, _tu(b.c)])
	ok("every floor of every house can be reached from the ship", missed.size() <= 1 and ship != Vector3.ZERO, "%d of %d missed %s" % [missed.size(), rooms, missed.slice(0, 8)])
	print("TOWN WAYS TEST ", G.port_id, " ", "PASSED" if bad == 0 else "FAILED")
	quit(mini(bad, 100))


func _what(h: Dictionary, q: Vector2) -> String:
	var o: CollisionObject3D = h.collider
	var cs: Node = o.shape_owner_get_owner(o.shape_find_owner(h.shape))
	var g: Vector3 = (cs as Node3D).global_position
	return "%s %s %s at (%.1f %.1f %.1f) by %s" % [o.name, cs.name, cs.shape.get_class() + (str(cs.shape.size.snapped(Vector3.ONE * 0.1)) if cs.shape is BoxShape3D else ""), g.x, g.y, g.z, _near(q)]


func _near(q: Vector2) -> String:
	var best := 6.0
	var what := ""
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		var d := Vector2(m.global_position.x, m.global_position.z).distance_to(q)
		if d < best and not String(m.name).begins_with("@"): best = d; what = "%s %.1f m" % [m.name, d]
	return what


## Is there anything to be seen within half a metre of here?
func _seen(p: Vector3) -> bool:
	if plan.building_at(Vector2(p.x, p.z)) >= 0: return true
	for b in plan.buildings: if (b.c as Vector2).distance_to(Vector2(p.x, p.z)) < (b.he as Vector2).length() + 0.8: return true
	for m: MeshInstance3D in _meshes():
		if (m.global_transform * m.get_aabb()).grow(1.0).has_point(p): return true
	for a: Array in _many():
		if (a[1] as AABB).grow(0.45).has_point(p): return true
	return false


var _ms: Array = []
func _meshes() -> Array:
	if _ms.is_empty(): _ms = s.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh and m.is_visible_in_tree() and m.get_aabb().size.length() < 30.0)
	return _ms


var _mm: Array = []
func _many() -> Array:
	if _mm.is_empty():
		_mm = [[null, AABB()]]
		for m: MultiMeshInstance3D in s.find_children("*", "MultiMeshInstance3D", true, false):
			if m.multimesh == null or m.multimesh.mesh == null or m.multimesh.mesh.get_aabb().size.length() > 40.0: continue
			for i in m.multimesh.instance_count: _mm.append([m, m.global_transform * m.multimesh.get_instance_transform(i) * m.multimesh.mesh.get_aabb()])
	return _mm
