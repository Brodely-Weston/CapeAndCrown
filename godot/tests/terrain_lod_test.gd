extends SceneTree
## Stage 1.55: the terrain's levels of detail. Builds the terrain round Lisbon in full and with its levels, and
## reports the triangles each way and how many chunks are at each level; then checks the levels settle (nothing
## rebuilt with the view standing still) and that sailing 3 km rebuilds only chunks that changed.
##   godot --headless -s tests/terrain_lod_test.gd
func _initialize() -> void:
	await process_frame
	var W = root.get_node("World")
	var lis = W.port_by_id("lisbon")
	var p := Vector3(lis.dock[0], 0, lis.dock[1])
	var T = load("res://scripts/terrain.gd").new()
	root.add_child(T)
	T.view_radius = 2300.0
	T.tree_range = 1500.0
	T.NO_LOD = true
	T.update_around(p, true)
	var full: int = T.tris
	T.NO_LOD = false
	T.rebuild(p)
	var levels := {}
	for k in T._lod: levels[int(T._lod[k]) / 2] = levels.get(int(T._lod[k]) / 2, 0) + 1
	print("TERRAIN in full %d triangles; with levels %d (%.0f%%); chunks by level %s" % [full, T.tris, 100.0 * T.tris / maxf(1, full), levels])
	var before: Dictionary = T._lod.duplicate()
	for i in 30: T.update_around(p)
	print("SETTLED: %s" % ("yes" if T._lod == before else "no -- chunks still changing"))
	var rebuilt := 0
	for step in 60:
		var q := p + Vector3(step * 50.0, 0, 0)
		var was: Dictionary = T._lod.duplicate()
		T.update_around(q)
		for k in T._lod:
			if was.has(k) and was[k] != T._lod[k]: rebuilt += 1
	print("SAILING 3 km: %d level changes, %d chunks now, %d triangles" % [rebuilt, T._chunks.size(), T.tris])
	quit()
