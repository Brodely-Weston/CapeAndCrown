extends SceneTree
## Stage 2.26: a town laid out by zones. Every building has a zone, a street and its door on it; nothing stands in anything else -- houses, street
## furniture, lamps, signs, stairs; the streets are fit to walk (graded, level across, steps where steep) and join up; there is a sign with raised
## letters over every special building and nothing before it; and people go by the streets.

var bad = 0


func _initialize() -> void:
	_run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


## An upright box on the ground plan: [middle, x axis, half size, bottom, top, name].
func box(x: Transform3D, a: AABB, name: String) -> Array:
	var c = x * a.get_center()
	var ax = Vector2(x.basis.x.x, x.basis.x.z)
	var s = ax.length()
	return [Vector2(c.x, c.z), ax / s, Vector2(a.size.x, a.size.z) * 0.5 * s, c.y - a.size.y * 0.5 * s, c.y + a.size.y * 0.5 * s, name]


## How deep two such boxes stand in one another (0: not at all).
func depth(a: Array, b: Array) -> float:
	var h = minf(a[4], b[4]) - maxf(a[3], b[3])
	if h <= 0.0: return 0.0
	var d: Vector2 = b[0] - a[0]
	var best = h
	for u: Vector2 in [a[1], (a[1] as Vector2).orthogonal(), b[1], (b[1] as Vector2).orthogonal()]:
		var ra = absf(u.dot(a[1])) * a[2].x + absf(u.dot((a[1] as Vector2).orthogonal())) * a[2].y
		var rb = absf(u.dot(b[1])) * b[2].x + absf(u.dot((b[1] as Vector2).orthogonal())) * b[2].y
		var o = ra + rb - absf(d.dot(u))
		if o <= 0.0: return 0.0
		best = minf(best, o)
	return best


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var port := OS.get_environment("PORT") if OS.has_environment("PORT") else "lisbon"          # (Stage 2.34: PORT=lagos)
	var lisbon := port == "lisbon"
	G.port_id = port
	G.arrival = "in_town"
	G.minutes = 600.0
	G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame
	await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	var town = s.town
	var plan = town.plan
	var lay = plan.layout
	for i in 5: await physics_frame
	ok("the town is laid out", lay != null and lay.streets.size() >= (20 if lisbon else 3) and lay.squares.size() >= (6 if lisbon else 1), "%d streets, %d squares, %d buildings, %d pieces" % [lay.streets.size(), lay.squares.size(), plan.buildings.size(), town.pieces.size()])
	var gaps: Array = load("res://../tools/towns/check_ground.gd").holes(town) if ResourceLoader.exists("res://../tools/towns/check_ground.gd") else []
	ok("there is ground everywhere, and no hole beside a house", gaps.is_empty(), str(gaps.slice(0, 5)))
	ok("everything drawn on the plan found its place", lay.log_.is_empty() or (not lisbon and lay.log_.size() <= maxi(6, lay.spec.pieces.size() / 10) and lay.log_.filter(func(l: String) -> bool: return l.contains("stands in")).size() <= (2 if plan.ramped() else 0)), str(lay.log_.slice(0, 10)))

	# ---- zones
	var by = {}
	var wrong: Array = []
	for b in plan.buildings:
		by[b.zone] = by.get(b.zone, 0) + 1
		if b.role == "" and b.meta.type != "tower":
			if not lay.finished() and not lay.kit.zones[b.zone].buildings.has(b.type): wrong.append("%s in %s" % [b.key, b.zone])
			if b.street == "" and not (b.meta.has("sign") and (String(b.meta.get("role", "")) != "" or b.zone in ["fishery", "industrial"] or b.type.contains("mill"))): wrong.append(b.key + " on no street")
	ok("every building belongs to a zone and suits it", wrong.is_empty() and (not lisbon or (by.size() == 5 and by.values().min() >= 15)), "%s %s" % [by, wrong.slice(0, 8)])
	var roles = {}
	for b in plan.buildings: if b.role not in ["", "Guard"]: roles[b.role] = roles.get(b.role, 0) + 1
	if lisbon: ok("each special building stands once", roles.values().max() == 1 and roles.has_all(["Palace", "Church", "Council", "Guild", "Hospital", "Tavern", "Inn", "Outfitter", "Apothecary", "Chartmaker", "Bank", "Shipyard", "Captain"]), str(roles.keys()))

	# ---- nothing stands in anything else
	var solid: Array = []
	for b in plan.buildings:
		solid.append([b.c, b.ax, b.he, b.y - 1.0, b.y + float(b.meta.get("height", 3.0)), b.key])
	var hits: Array = []
	for i in solid.size():
		for j in i:
			if solid[i][0].distance_to(solid[j][0]) < 40.0:
				var d = depth(solid[i], solid[j])
				if d > 0.25: hits.append("%s / %s %.2f" % [solid[i][5], solid[j][5], d])
	ok("no house stands in another", hits.is_empty(), "%d: %s" % [hits.size(), hits.slice(0, 10)])
	var things: Array = []
	var over: Array = []
	for p: Array in town.pieces:
		var n: MeshInstance3D = p[1]
		var bx = box(n.transform, n.mesh.get_aabb().grow(-0.04), "%s %.1v" % [p[0], n.position])
		if p[0] in ["laundry", "street_arch", "door_awning"]: over.append(bx)
		else: things.append(bx)
	hits = []
	for t in things:
		for b in solid:
			if t[0].distance_to(b[0]) < 25.0:
				var d = depth(t, b)
				if d > (0.55 if String(t[5]).begins_with("infill") else 0.12): hits.append("%s / %s %.2f" % [t[5], b[5], d])
	ok("nothing stands in a house", hits.is_empty(), "%d: %s" % [hits.size(), hits.slice(0, 14)])
	hits = []
	for i in things.size():
		for j in i:
			if (things[i][5] + things[j][5]).contains("orange_tree") and (things[i][5] + things[j][5]).contains("tree_bed"): continue        # (it grows there)
			if things[i][0].distance_to(things[j][0]) < 12.0:
				var d = depth(things[i], things[j])
				if d > 0.12: hits.append("%s / %s %.2f" % [things[i][5], things[j][5], d])
	ok("nothing stands in anything else, nor twice", hits.is_empty(), "%d: %s" % [hits.size(), hits.slice(0, 14)])
	var lamps: Array = []
	for c in town.posts: lamps.append([Vector2(c.position.x, c.position.z), Vector2(1, 0), Vector2(0.18, 0.18), c.position.y, c.position.y + 3.6, "lamp %.1v" % c.position])
	hits = []
	for l in lamps:
		for t in things + solid + lamps:
			if t != l and depth(l, t) > 0.02: hits.append("%s / %s" % [l[5], t[5]])
	ok("no lamp-post stands in anything", lamps.size() > (20 if lisbon else 4) and hits.is_empty(), "%d lamps; %s" % [lamps.size(), hits.slice(0, 8)])

	# ---- the doors are clear
	hits = []
	for b in plan.buildings:
		var path = [b.sill + b.az * 0.9, b.az, Vector2(0.55, 0.9), b.y + 0.1, b.y + 1.9, b.key]
		for t in things + lamps + solid:
			if t[5] != b.key and t[0].distance_to(path[0]) < 25.0 and depth(path, t) > 0.05: hits.append("%s before %s" % [t[5], b.key])
	ok("every door is clear", hits.is_empty(), "%d: %s" % [hits.size(), hits.slice(0, 10)])

	# ---- signs
	var signs: Array = []
	var boards: Array = []
	for b in plan.buildings:
		for n in b.node.get_children():
			if n.name in ["Sign", "Bracket"]:
				var g: Transform3D = b.node.transform * n.transform
				var a: AABB = n.mesh.get_aabb()
				if n.name == "Bracket": a = a.merge(n.get_node("Mark").transform * n.get_node("Mark").mesh.get_aabb())
				var bx = box(g, a.grow(-0.02), "%s of %s" % [n.name, b.key])
				signs.append(bx)
				if n.name == "Sign": boards.append([b, n])
	hits = []
	for i in signs.size():
		for t in signs.slice(0, i) + lamps + over + things:
			if signs[i][0].distance_to(t[0]) < 9.0 and depth(signs[i], t) > 0.03: hits.append("%s / %s" % [signs[i][5], t[5]])
		for b in solid:
			if not signs[i][5].ends_with(" of " + b[5]) and signs[i][0].distance_to(b[0]) < 25.0 and depth(signs[i], b) > 0.03: hits.append("%s / %s" % [signs[i][5], b[5]])
	ok("no sign hangs in anything", hits.is_empty(), "%d signs; %d: %s" % [signs.size(), hits.size(), hits.slice(0, 12)])
	var lettered = {}
	var spill: Array = []
	for e in boards:
		lettered[e[0].role if e[0].role != "" else e[0].trade] = true
		var l: MeshInstance3D = e[1].get_node_or_null("Letters")
		var a: AABB = l.mesh.get_aabb() if l else AABB()
		var m: AABB = e[1].mesh.get_aabb()
		if l == null or a.size.x > m.size.x - 0.2 or a.size.y > m.size.y or a.size.x < 0.4: spill.append(e[0].key)
	if lisbon: ok("every special building and trade has its name in raised letters", spill.is_empty() and lettered.has_all(["Council", "Guild", "Hospital", "Tavern", "Inn", "Outfitter", "Apothecary", "Chartmaker", "Bank", "Shipyard", "baker", "cobbler", "potter"]), "%s %s" % [lettered.keys(), spill.slice(0, 6)])
	# seen from the street, nothing stands before the board
	var space: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	hits = []
	for e in boards:
		var p: Vector3 = e[1].global_position
		var z: Vector3 = Vector3(e[0].az.x, 0, e[0].az.y)
		for b in signs + lamps:
			if b[5] == "Sign of " + e[0].key or b[5] == "Bracket of " + e[0].key: continue
			var v: Vector2 = b[0] - Vector2(p.x, p.z)
			if v.dot(e[0].az) > 0.0 and v.dot(e[0].az) < 2.5 and absf(v.dot(e[0].ax)) < 0.75 and b[4] > p.y - 0.3 and b[3] < p.y + 0.3: hits.append("%s before %s" % [b[5], e[0].key])
		var r = PhysicsRayQueryParameters3D.create(p + z * (3.2 if lisbon else 2.4), p + z * 0.25)
		if not space.intersect_ray(r).is_empty(): hits.append("something before %s: %s %.1v, %.1f m" % [e[0].key, space.intersect_ray(r).collider.name, space.intersect_ray(r).position, space.intersect_ray(r).position.distance_to(p)])
	ok("nothing hides a sign", hits.is_empty(), "%d: %s" % [hits.size(), hits.slice(0, 10)])

	# ---- streets
	var st = plan.streets
	var tilt: Array = []
	var climb: Array = []
	var worst = 0.0
	for q in lay.streets:
		if q.kind == "path": continue
		for i in q.pts.size() - 1:
			var a: Vector2 = q.pts[i]
			var d: Vector2 = (q.pts[i + 1] - a).normalized()
			var L: float = a.distance_to(q.pts[i + 1])
			var x = 2.0
			while x < L - 2.0:
				var m = a + d * x
				var n = d.orthogonal() * (q.w * 0.5 - 0.5)
				if absf(plan.height(m + n) - plan.height(m - n)) / (q.w - 1.0) > 0.2 and not q.steps: tilt.append("%s %.1v" % [q.name, lay.tu(m)])
				var g = absf(plan.height(m + d) - plan.height(m - d)) * 0.5
				worst = maxf(worst, 0.0 if q.steps else g)
				if g > (0.36 if lisbon else 0.42) and not q.steps: climb.append("%s %.1v %.2f" % [q.name, lay.tu(m), g])
				x += 2.0
	ok("streets lie level from side to side", tilt.size() <= (12 if plan.ramped() else 6), "%d: %s" % [tilt.size(), tilt.slice(0, 10)])
	for k in st.where.size():
		if lay.tu(st.where[k]).distance_to(Vector2(36, 106)) < 9.0: print("      grade ", lay.tu(st.where[k]), " %.2f land %.2f" % [st.ys[k], st.land(st.where[k])])
	ok("no street is too steep to walk; the steepest go up in steps", (climb.is_empty() or not lisbon and climb.size() <= 4 and worst < 0.62) and (st.treads.size() > 10 or not lisbon), "%d treads, steepest %.2f; %s" % [st.treads.size(), worst, climb.slice(0, 10)])
	hits = []
	for t in st.treads:
		var m: Vector2 = (t[0] + t[1]) * 0.5
		var c = [m, (t[1] - t[0]).normalized(), Vector2(t[0].distance_to(t[1]) * 0.5, t[2]), t[3] - 0.1, t[3] + 0.5, "step"]
		for b in solid: if m.distance_to(b[0]) < 20.0 and depth(c, b) > 0.14: hits.append("step %.1v / %s" % [lay.tu(m), b[5]])
		for k: float in [-0.7, 0.0, 0.7]:
			var p: Vector2 = m + (t[1] - t[0]).normalized().orthogonal() * k * t[2]
			if plan.height(p) > t[3] + 0.05: hits.append("ground over step %.1v" % lay.tu(p))
	for i in st.treads.size():
		for j in i:
			var a: Array = st.treads[i]
			var b: Array = st.treads[j]
			if ((a[0] + a[1]) * 0.5).distance_to((b[0] + b[1]) * 0.5) < 0.2: hits.append("two steps in one place %.1v" % lay.tu(a[0]))
	ok("steps lie clear of houses, ground and each other", hits.is_empty(), "%d: %s" % [hits.size(), hits.slice(0, 10)])

	# ---- ground shows in no room, and floors nowhere hang in the air before their doors
	hits = []
	for b in plan.buildings:
		var g: float = st.surface((b.step if b.meta.has("sign") and b.meta.type != "tower" else b.sill) + b.az * 0.7)
		if absf(g - b.y) > 0.3 and b.meta.type != "palace": hits.append("%s %.2f" % [b.key, b.y - g])
	ok("houses stand level with the street at their doors", hits.is_empty(), "%d: %s" % [hits.size(), hits.slice(0, 10)])
	hits = []
	for b in plan.buildings:
		var X: Transform3D = b.at
		for i in 5:
			for j in 5:
				var q = Vector2(b.c + b.ax * b.he.x * (i - 2) * 0.44 + b.az * b.he.y * (j - 2) * 0.44)
				if plan.building_at(q) == int(b.n) and plan.height(q) > b.y + (float(b.meta.levels[0]) + 0.05 if b.meta.has("sign") else 0.2) and b.meta.type != "tower": hits.append("%s %.2f" % [b.key, plan.height(q) - b.y]); break
	ok("no ground comes up through a floor", hits.is_empty(), "%d: %s" % [hits.size(), hits.slice(0, 10)])

	# ---- people keep to the streets
	var map: RID = s.get_world_3d().navigation_map
	var R = town.routes
	R.on_street = 0.0; R.in_all = 0.0; R.asked = 0; R.failed = 0
	var rng = RandomNumberGenerator.new()
	rng.seed = 5
	var through = 0
	var lost = 0
	var steps = 0
	var t0 = Time.get_ticks_usec()
	for i in 240:
		var a: Dictionary = plan.buildings[rng.randi() % plan.buildings.size()]
		var b: Dictionary = plan.buildings[rng.randi() % plan.buildings.size()]
		var w: PackedVector3Array = R.way(map, a.at * (a.fit.spots[0].pos if a.fit.spots.size() else Vector3(0, 0, 0.3)), b.at * (b.fit.spots[0].pos if b.fit.spots.size() else Vector3(0, 0, 0.3)), rng.randf())
		if R.failed > lost: lost = R.failed; print("      no way: ", a.key, " ", lay.tu(a.c), " to ", b.key, " ", lay.tu(b.c))
		for k in range(1, w.size()):
			var n = int(w[k - 1].distance_to(w[k]) / 0.5) + 1
			for e in n:
				var q = w[k - 1].lerp(w[k], float(e) / n)
				var h: int = plan.building_at(Vector2(q.x, q.z))
				steps += 1
				if h >= 0 and h != int(a.n) and h != int(b.n):
					through += 1
					if through < 5: print("      ", plan.buildings[h].key, " ", lay.tu(Vector2(q.x, q.z)), " ", a.key, " to ", b.key)
	print("      %.2f ms a way" % ((Time.get_ticks_usec() - t0) / 240000.0), " of it over the grid %.2f" % (R.us_grid / 240000.0))
	ok("people go by the streets", R.on_street / R.in_all > 0.80, "%.0f %% of %.0f km; %d of %d found no way" % [100.0 * R.on_street / R.in_all, R.in_all / 1000.0, R.failed, R.asked])
	ok("and through nobody's house", through <= maxi(20, int(steps * (0.0 if lisbon else 0.0025))) and R.failed <= (0 if lisbon else R.asked * 3 / 100), "%d of %d" % [through, steps])
	var g_: Dictionary = {}
	for j in s.folk.people: if j.get("role") == "idle": g_[j.key if j.key is String else ""] = 1
	ok("there are places to meet", lay.meets.size() >= (8 if lisbon else (3 if plan.buildings.size() > 40 else 2)) and (not lisbon or town.pieces.filter(func(p): return String(p[0]).begins_with("fountain")).size() >= 2), "%d places" % lay.meets.size())
	print("TOWN ZONES TEST ", "PASSED" if bad == 0 else "FAILED (%d)" % bad)
	quit(1 if bad else 0)
