extends SceneTree
## Stage 1.54: towns are laid out harbour-only at the start and built in full as the camera nears. Checks that
## every port has its docking ring from the start, that building a town in full leaves the ring where the harbour
## pass put it, that a town is freed once the camera is far away and comes back the same, and the load time.
##   godot --headless -s tests/town_stream_test.gd
func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var sc = load("res://scenes/main.tscn").instantiate()
	root.add_child(sc)
	await process_frame
	print("LOAD main scene %d ms" % (Time.get_ticks_msec() - t0))
	var T = sc.get_node("Towns")
	var W = root.get_node("World")
	var no_ring: Array = []
	var rings := {}
	for p in W.ports:
		if not p.has("ring"): no_ring.append(p.id)
		else: rings[p.id] = Vector2(p.ring[0], p.ring[1])
	var obst: int = W.obstacles.size()
	var moved: Array = []
	var worst := ""
	var worst_ms := 0.0
	var total_ms := 0.0
	for p in W.ports:
		T.ensure_town(p.id)
		var r := Vector2(p.ring[0], p.ring[1])
		if rings.has(p.id) and r.distance_to(rings[p.id]) > 1.0:
			moved.append("%s %.1f m" % [p.id, r.distance_to(rings[p.id])])
		var ms: float = T.build_ms.get(p.id, 0.0)
		total_ms += ms
		if ms > worst_ms:
			worst_ms = ms
			worst = p.id
	print("RINGS missing %d %s; moved by a full build %d %s" % [no_ring.size(), no_ring, moved.size(), moved.slice(0, 10)])
	print("OBSTACLES %d after the harbour pass, %d with every town built" % [obst, W.obstacles.size()])
	print("BUILT %d towns: %.0f ms in all, slowest %s %.0f ms" % [T.built_count(), total_ms, worst, worst_ms])
	var tf := 0
	var tp := 0
	for k in T.lod_tris:
		tf += int(T.lod_tris[k][0])
		tp += int(T.lod_tris[k][1])
	print("FAR TOWNS: buildings %d triangles in full, %d as blocks (%.1f%%)" % [tf, tp, 100.0 * tp / maxf(1, tf)])
	# the camera far from everything: all are freed; then back at one: it is built again, the same
	var cam: Camera3D = sc.get_viewport().get_camera_3d()
	var lis = W.port_by_id("lisbon")
	var before: int = T.get_node("Town_lisbon").find_children("*", "", true, false).size()
	T.set_process(false)                 # (the camera rig would bring the view back to the ship)
	T._stream(Vector2(lis.town[0] + 30000.0, lis.town[1] + 30000.0))
	print("FAR away: %d towns built" % T.built_count())
	await process_frame
	T._stream(Vector2(lis.town[0], lis.town[1]))
	var after: int = T.get_node("Town_lisbon").find_children("*", "", true, false).size() if T.has_node("Town_lisbon") else -1
	print("LISBON rebuilt: %d nodes (was %d), rings drawn %d, towns built %d" % [after, before, T.rings.size(), T.built_count()])
	quit()
