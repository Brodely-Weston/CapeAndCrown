extends SceneTree
## Stage 2.35: writes down every face of the buildings of a town, for tools/towns/check_flicker.py: /tmp/dump_<port>.bin and .json
##   godot --headless --path godot -s ../tools/towns/dump_faces.gd -- lagos
func _initialize() -> void: _r.call_deferred()
func _r() -> void:
	var G: Node = root.get_node("Game")
	var pid := OS.get_cmdline_user_args()[0]
	G.port_id = pid; G.arrival = "in_town"; G.minutes = 600.0; G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame; await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	var f := FileAccess.open("/tmp/dump_%s.bin" % pid, FileAccess.WRITE)
	var info := []
	var seen := {}
	for b in s.town.plan.buildings:
		var x: Transform3D = b.at
		info.append({"key": b.key, "type": b.type, "x": [x.basis.x.x, x.basis.x.y, x.basis.x.z, x.basis.y.x, x.basis.y.y, x.basis.y.z, x.basis.z.x, x.basis.z.y, x.basis.z.z, x.origin.x, x.origin.y, x.origin.z]})
		var parts := []
		for mi: MeshInstance3D in b.node.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.is_visible_in_tree() or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
			if mi.name in ["Mark", "Letters"]: continue
			var y: Transform3D = b.at.affine_inverse() * mi.global_transform
			for k in mi.mesh.get_surface_count():
				var a: Array = mi.mesh.surface_get_arrays(k)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
				var o := PackedVector3Array()
				for i in ix: o.append(y * v[i])
				var mat := mi.get_active_material(k)
				var nm: String = mi.mesh.surface_get_name(k) if mi.mesh is ArrayMesh else ""
				parts.append({"mesh": str(mi.mesh.resource_name) + "/" + mi.name + "/" + nm + "/" + str(k), "at": f.get_position(), "n": o.size()})
				f.store_buffer(o.to_byte_array())
		info[-1]["parts"] = parts
	f.close()
	FileAccess.open("/tmp/dump_%s.json" % pid, FileAccess.WRITE).store_string(JSON.stringify(info))
	print("DUMP ", info.size())
	quit()
