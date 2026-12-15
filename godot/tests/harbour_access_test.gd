extends SceneTree
## Stage 1.55: every port's roads must open on the sea. The routing grid snaps a port's roads to the nearest open
## cell, which can lie across land (a harbour basin carved inland with no channel out: Skien, Söderköping); this
## checks the roads cell is open itself or in clear sight of the open cell it snaps to, and that a ship can sail it.
##   godot --headless -s tests/harbour_access_test.gd
func _initialize() -> void:
	root.get_node("Merchants").set("abstract_far", false)
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	var bad: Array = []
	for p in W.ports:
		var r: Vector2 = M.roads(p)
		var c0: Vector2i = M._cell_of(r)
		var c: Vector2i = M._nearest_open(c0)
		var cp: Vector2 = M._cell_pos(c.x, c.y)
		if c0 == c: continue
		if not M._clear_line(r, cp):
			bad.append("%s (%s) %.0f m to open water" % [p.id, p.nation, r.distance_to(cp)])
	print("HARBOURS cut off from the sea: %d %s" % [bad.size(), bad])
	quit()
