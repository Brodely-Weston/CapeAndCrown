extends SceneTree
## Stage 1.32: every port of the Mediterranean east can be reached by sea — a route from Lisbon to each (through
## Gibraltar, Messina, the Dardanelles and the Bosporus as needed) — and the length of a few classic passages.
##   godot --headless -s tests/med_routes_test.gd
func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	var t0 := Time.get_ticks_msec()
	var fails: Array = []
	var n := 0
	for p in W.ports:
		if W.longitude(float(p.dock[0])) < 5.0 or W.latitude(float(p.dock[1])) > 46.5:
			continue
		n += 1
		var path: PackedVector2Array = M.route_path("lisbon", p.id, false)
		if path.size() < 2:
			fails.append(p.id)
	print("ROUTES from Lisbon to %d eastern ports: %d unreachable %s  (%d ms)" % [n, fails.size(), fails, Time.get_ticks_msec() - t0])
	for pair in [["venice", "alexandria"], ["venice", "constantinople"], ["genoa", "chios"], ["constantinople", "kaffa"], ["constantinople", "trebizond"],
			["messina", "naples"], ["ragusa", "ancona"], ["marseille", "tunis"], ["lisbon", "venice"], ["antwerp", "venice"]]:
		var pth: PackedVector2Array = M.route_path(pair[0], pair[1], false)
		var L := 0.0
		for i in range(1, pth.size()): L += pth[i - 1].distance_to(pth[i])
		print("ROUTE %-15s -> %-15s %6.0f m  (%.0f min at 8 kn)" % [pair[0], pair[1], L, L / 16.0 / 60.0])
	var kinds := {}
	for f in M.fleets:
		var key: String = "%s/%s" % [f.role, f.kind]
		kinds[key] = kinds.get(key, 0) + 1
	print("FLEETS %d: %s" % [M.fleets.size(), kinds])
	quit()
