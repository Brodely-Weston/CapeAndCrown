extends SceneTree
## Stage 2.37: the streets as they are built (scripts/town_floor.gd), and how the houses stand along them. In the port PORT (lisbon).
##   godot --headless --path godot -s tests/town_streets_test.gd
var bad := 0

func _initialize() -> void: _run.call_deferred()

func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])

func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	G.port_id = OS.get_environment("PORT") if OS.has_environment("PORT") else "lisbon"
	G.arrival = "in_town"; G.minutes = 600.0; G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame; await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	await physics_frame
	var T = s.town
	var plan = T.plan
	var f = plan.floor_
	ok("its ground was built for this plan of it (else run tools/towns/build_streets.py)", f != null)
	if f == null: quit(1); return
	var sp: PhysicsDirectSpaceState3D = T.get_world_3d().direct_space_state
	# ---- whole, and where the plan says it is
	var holes := 0
	var off := 0
	var worst := 0.0
	var at := Vector2.ZERO
	var where: Array = []
	var high: Array = []
	var n := 0
	for j in range(4, plan.nz * 2 - 8):
		for i in range(4, plan.nx * 2 - 8):
			var q := Vector2(plan.ox + i * 0.5 + 0.13, plan.oz + j * 0.5 + 0.21)
			if not f.has(q) or not plan.inside_outline(q) or not plan.walkable(q): continue
			if plan.building_at(q) >= 0 or plan.buildings.any(func(b): return (b.c as Vector2).distance_squared_to(q) < 260.0 and absf((q - b.c).dot(b.ax)) < b.he.x + 0.1 and absf((q - b.c).dot(b.az)) < b.he.y + 0.1): continue
			n += 1
			var y: float = plan.height(q)
			var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 0.4, q.y), Vector3(q.x, y - 0.5, q.y), 1))
			if hit.is_empty():
				if T.free_at(q): holes += 1; at = q; where.append([snappedf(q.x, 0.1), snappedf(q.y, 0.1), snappedf(y, 0.1)])
			elif absf(hit.position.y - y) > 0.08 and absf(hit.position.y - y) < 0.2 and T.ground_y(q) - y < 0.05: off += 1; high.append([snappedf(q.x, 0.1), snappedf(q.y, 0.1), snappedf(hit.position.y - y, 0.01)])
			if not hit.is_empty(): worst = maxf(worst, absf(hit.position.y - y))
	ok("there is ground everywhere", holes <= 1, "%d of %d places without %s" % [holes, n, where.slice(0, 10)])
	ok("and it is as high as the plan has it", off < n * 0.006, "%d of %d more than 8 cm off, such as %s" % [off, n, high.filter(func(e): return high.find(e) % 60 == 0).slice(0, 8)])
	# ---- no pavement in a house, none twice
	var within := 0
	var tris := 0
	var seen := {}
	var twice := 0
	for m: ArrayMesh in f.tiles:
		var a := m.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var w: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		tris += ix.size() / 3
		for k in range(0, ix.size(), 3):
			var c := (v[ix[k]] + v[ix[k + 1]] + v[ix[k + 2]]) / 3.0
			if (v[ix[k + 1]] - v[ix[k]]).cross(v[ix[k + 2]] - v[ix[k]]).length() < 0.02: continue
			var key := Vector2i(roundi(c.x * 200.0), roundi(c.z * 200.0))
			if seen.has(key): twice += 1
			seen[key] = true
			if w[ix[k]].x > 2.5: continue
			var b: int = plan.building_at(Vector2(c.x, c.z))
			if b >= 0:
				var h: Dictionary = plan.buildings[b]
				var l := Vector2((Vector2(c.x, c.z) - h.c).dot(h.ax), (Vector2(c.x, c.z) - h.c).dot(h.az)).abs()
				if (h.parts as Array).is_empty() and l.x < h.he.x - 0.45 and l.y < h.he.y - 0.45: within += 1
	ok("no paving runs under a house", within == 0, "%d of %d pieces" % [within, tris])
	ok("and none lies over another", twice < 6, "%d" % twice)
	# ---- the houses
	var B: Array = plan.buildings
	var over := 0
	var slits := 0
	var rows := 0
	for i in B.size():
		for j in i:
			var a: Dictionary = B[i]
			var b: Dictionary = B[j]
			if (a.c as Vector2).distance_to(b.c) > 40.0 or a.meta.type in ["tower", "palace"] or b.meta.type in ["tower", "palace"]: continue
			var P: Array = [a, b].map(func(e: Dictionary) -> PackedVector2Array:
				var x: Vector2 = e.ax * (e.he.x - 0.07)
				var z: Vector2 = e.az * (e.he.y - 0.07)
				return PackedVector2Array([e.c - x - z, e.c + x - z, e.c + x + z, e.c - x + z]))
			for q: PackedVector2Array in Geometry2D.intersect_polygons(P[0], P[1]):
				var area := 0.0
				for k in q.size(): area += q[k].cross(q[(k + 1) % q.size()])
				if absf(area) > 0.02: over += 1
			if absf(angle_difference(a.az.angle(), b.az.angle())) < 0.03 and absf((a.c + a.az * a.he.y - b.c - b.az * b.he.y).dot(a.az)) < 0.6:
				var gap: float = absf((b.c - a.c).dot(a.ax)) - a.he.x - b.he.x + 0.1
				if gap < 0.06: rows += 1
				elif gap < 0.8:
					var mid: Vector2 = (a.c + b.c) * 0.5 + a.az * minf(a.he.y, b.he.y)
					if not T.pieces.any(func(p): return String(p[0]).begins_with("infill") and Vector2(p[1].position.x, p[1].position.z).distance_to(mid) < 3.0): slits += 1
	ok("no house stands in another", over == 0, "%d pairs" % over)
	ok("the houses of a row stand wall to wall", slits <= 1, "%d do, %d with a slit between them" % [rows, slits])
	var steep: Array = []
	for b: Dictionary in B:
		if b.meta.type in ["tower", "palace"]: continue
		var d: float = b.y - plan.streets.surface(b.sill + b.az * 0.75)
		if d > 0.42 or d < -0.14: steep.append([b.key, snappedf(d, 0.01)])
	ok("one steps in at every door", steep.size() <= 2, str(steep).left(300))
	print("TOWN STREETS TEST ", "PASSED" if bad == 0 else "FAILED (%d)" % bad)
	quit(bad)
