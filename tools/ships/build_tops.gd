extends SceneTree
## Stage 2.68: how high each hull stands, looked at from straight above: for the ropes that lie over her rails, castles and boats (scripts/rig_sim.gd).
##   godot --headless --path godot -s ../tools/ships/build_tops.gd         writes godot/data/hull_tops.bin
## The file: a line of JSON {ship: [offset, nx, nz, x0, z0]}, then a byte for every CELL metres of deck: 5 cm to a step above the water, 0 where there is nothing of her.
## Run it again whenever a ship's model changes.

const CELL := 0.25


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var W: Node = root.get_node("World")
	var index := {}
	var all_ := PackedByteArray()
	for id: String in W.ships:
		var model: Node3D = load(load("res://scripts/ship.gd").model_path(id)).instantiate()
		root.add_child(model)
		var body := StaticBody3D.new()
		root.add_child(body)
		var box := AABB()
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name)
			if not (nm.begins_with("Hull") or nm.begins_with("Props") or nm.begins_with("Tube") or nm.begins_with("Whole_") or nm.begins_with("GunPort_")): continue
			var sh := ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(mi.global_transform * mi.mesh.get_faces())
			var cs := CollisionShape3D.new()
			cs.shape = sh
			body.add_child(cs)
			var b := mi.global_transform * mi.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		for i in 2: await physics_frame
		var space := root.world_3d.direct_space_state
		var masts: Array = SailClear.lines(model).filter(func(l: Dictionary) -> bool: return l.group in ["mast", "sprit", "top"])
		var nx := int(box.size.x / CELL) + 2
		var nz := int(box.size.z / CELL) + 2
		var x0 := box.position.x
		var z0 := box.position.z
		index[id] = [all_.size(), nx, nz, snappedf(x0, 0.001), snappedf(z0, 0.001)]
		for j in nz:
			for i in nx:
				var x := x0 + i * CELL
				var z := z0 + j * CELL
				var from := 12.0
				for l: Dictionary in masts:                          # (not a mast or what is made fast about it: those are lines of their own)
					var q := Geometry2D.get_closest_point_to_segment(Vector2(x, z), Vector2(l.A.x, l.A.z), Vector2(l.B.x, l.B.z))
					if q.distance_to(Vector2(x, z)) < float(l.r) + 0.3: from = -1.0
				var y := 0.0
				if from > 0.0:
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, 0.0, z)))
					if not hit.is_empty(): y = hit.position.y
				all_.append(clampi(int(y / 0.05), 0, 255))
		body.free()
		model.free()
	var f := FileAccess.open("res://data/hull_tops.bin", FileAccess.WRITE)
	f.store_line(JSON.stringify(index))
	f.store_buffer(all_)
	print("TOPS ", index.size(), " ships, ", all_.size(), " bytes")
	quit()
