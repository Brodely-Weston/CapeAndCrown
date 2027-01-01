extends SceneTree
## Stage 2.37: what tools/towns/build_streets.py made, as a resource the game loads: godot/data/town_ground/<port>.res, with a coarser version of each tile for the distance.
##   godot --headless --path godot -s ../tools/towns/pack_streets.gd -- lisbon
func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://data/town_ground")
	for port in OS.get_cmdline_user_args():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("/tmp/ground_%s.json" % port))
		var raw := FileAccess.get_file_as_bytes("/tmp/ground_%s.bin" % port)
		var f: TownFloor = load("res://scripts/town_floor.gd").new()
		f.signature = int(d.sign)
		f.nx = d.nx
		f.nz = d.nz
		f.ox = d.ox
		f.oz = d.oz
		f.h = raw.slice(d.h, d.h + f.nx * f.nz * 4).to_float32_array()
		f.on = raw.slice(d.on, d.on + (f.nx - 1) / 2 * ((f.nz - 1) / 2))
		var tris := [0, 0]
		for t: Dictionary in d.tiles:
			var n := int(t.n)
			var part := func(k: int, w: int) -> PackedFloat32Array: return raw.slice(t.at[k], int(t.at[k]) + n * w * 4).to_float32_array()
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			var v: PackedFloat32Array = part.call(0, 3)
			var nn: PackedFloat32Array = part.call(1, 3)
			var u: PackedFloat32Array = part.call(2, 2)
			var u2: PackedFloat32Array = part.call(3, 2)
			var c: PackedFloat32Array = part.call(4, 4)
			var V := PackedVector3Array()
			var N := PackedVector3Array()
			var U := PackedVector2Array()
			var W := PackedVector2Array()
			var C := PackedColorArray()
			for i in n:
				V.append(Vector3(v[i * 3], v[i * 3 + 1], v[i * 3 + 2]))
				N.append(Vector3(nn[i * 3], nn[i * 3 + 1], nn[i * 3 + 2]))
				U.append(Vector2(u[i * 2], u[i * 2 + 1]))
				W.append(Vector2(u2[i * 2], u2[i * 2 + 1]))
				C.append(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3]))
			arr[Mesh.ARRAY_VERTEX] = V
			arr[Mesh.ARRAY_NORMAL] = N
			arr[Mesh.ARRAY_TEX_UV] = U
			arr[Mesh.ARRAY_TEX_UV2] = W
			arr[Mesh.ARRAY_COLOR] = C
			arr[Mesh.ARRAY_INDEX] = raw.slice(t.ix, int(t.ix) + int(t.m) * 4).to_int32_array()
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			if int(t.kind) == 0: im.generate_lods(20.0, 60.0, [])
			var m := im.get_mesh()
			m.resource_name = "%d_%d" % [t.x, t.z]
			(f.tiles if int(t.kind) == 0 else f.edging).append(m)
			tris[int(t.kind)] += int(t.m) / 3
		f.greened = true
		print("PACKED ", port, " ", tris, " ", error_string(ResourceSaver.save(f, "res://data/town_ground/%s.res" % port, ResourceSaver.FLAG_COMPRESS)))
	quit()
