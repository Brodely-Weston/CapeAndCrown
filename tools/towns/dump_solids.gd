extends SceneTree
## Stage 2.36: the faces and the rough boxes of everything one can walk into in a town (the kit's pieces, small decor, furniture, a culture's things),
## for tools/towns/build_solids.py:  godot --headless --path godot -s ../tools/towns/dump_solids.gd -- iberia     -> /tmp/solids.bin, /tmp/solids.json
func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	G.port_id = "lagos"
	G.arrival = "in_town"
	G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame
	await process_frame
	var s: Node = current_scene
	while not s.get("ready_to_play"): await process_frame
	var W = s.town
	var Plan: GDScript = load("res://scripts/town_plan.gd")
	var Dec: GDScript = load("res://scripts/decor.gd")
	var Th: GDScript = load("res://scripts/town_things.gd")
	var f := FileAccess.open("/tmp/solids.bin", FileAccess.WRITE)
	var info := {}
	var put := func(name: String, mesh: Mesh, boxes: Array) -> void:
		if mesh == null or boxes.is_empty(): return
		var v := mesh.get_faces()
		info[name] = {"at": f.get_position(), "n": v.size(), "boxes": boxes}
		f.store_buffer(v.to_byte_array())
	var kit: Dictionary = W.plan.layout.kit.parts.pieces
	for n: String in kit: put.call("kit_iberia:" + n, W.kit_mesh(n), (kit[n].boxes as Array).map(func(b: Array) -> Array: return [b[0], -float(b[3]), b[2], -float(b[1]), b[4]]))
	for n: String in Dec.SIZE:
		var z: Vector2 = Dec.SIZE[n]
		put.call("decor:" + n, Dec.mesh(n), [[-z.x, -z.y, z.x, z.y, 1.2]])
	var fu: Dictionary = Plan.meta().furniture
	for n: String in fu:
		if not fu[n].solid: continue
		var b: AABB = W._box_of(fu[n], 0.3)
		put.call("room:" + n, W._furn.get(n), [[b.position.x, b.position.z, b.end.x, b.end.z, b.size.y]])
	for c: String in OS.get_cmdline_user_args():
		var t = Th.of(c)
		for n: String in t.info_:
			if not t.info_[n].solid: continue
			var b: AABB = W._box_of(t.info_[n], 0.3)
			put.call(n, Th.mesh(n), [[b.position.x, b.position.z, b.end.x, b.end.z, b.size.y]])
	f.close()
	FileAccess.open("/tmp/solids.json", FileAccess.WRITE).store_string(JSON.stringify(info))
	print("SOLIDS ", info.size())
	quit()
