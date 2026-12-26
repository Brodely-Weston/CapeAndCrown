extends SceneTree
## Stage 1.34: every port of Africa and the Red Sea can be reached by sea from Lisbon (round the Cape for the east
## coast), each town stands on land with its berth in open water, a few classic passages, and the fleets afloat.
##   godot --headless -s tests/africa_routes_test.gd
func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	while not M.ready_done: await process_frame
	var t0 := Time.get_ticks_msec()
	var fails: Array = []
	var bad: Array = []
	var n := 0
	for p in W.ports:
		if M._african(p) == "" or M._african(p) == "pacific":      # (Stage 1.51: the Americas and the eastern Pacific are not Africa)
			continue
		n += 1
		var path: PackedVector2Array = M.route_path("lisbon", p.id, false)
		if path.size() < 2:
			fails.append(p.id)
		var th: float = W.height_at(float(p.town[0]), float(p.town[1]))
		var dh: float = W.height_at(float(p.dock[0]), float(p.dock[1]))
		# (Stage 2.29: a quay's ground may lie a little inland of the town's mark on the map)
		var back: Vector2 = (Vector2(p.town[0], p.town[1]) - Vector2(p.dock[0], p.dock[1])).normalized() * 14.0
		th = maxf(th, W.height_at(float(p.town[0]) + back.x, float(p.town[1]) + back.y))
		if th < 0.5 or dh > -2.0:
			bad.append("%s (town %.1f m, berth %.1f m)" % [p.id, th, dh])
	print("ROUTES from Lisbon to %d African ports: %d unreachable %s  (%d ms)" % [n, fails.size(), fails, Time.get_ticks_msec() - t0])
	print("DOCKS bad: %s" % [bad])
	for pair in [["lisbon", "elmina"], ["lisbon", "sao_tome"], ["elmina", "sao_tome"], ["sao_tome", "mpinda"], ["lisbon", "sofala"],
			["kilwa", "mombasa"], ["mombasa", "malindi"], ["malindi", "mogadishu"], ["aden", "jeddah"], ["jeddah", "suez"], ["zeila", "aden"]]:
		var pth: PackedVector2Array = M.route_path(pair[0], pair[1], false)
		var L := 0.0
		for i in range(1, pth.size()): L += pth[i - 1].distance_to(pth[i])
		print("ROUTE %-12s -> %-12s %7.0f m  (%.0f min at 8 kn)" % [pair[0], pair[1], L, L / 16.0 / 60.0])
	var kinds := {}
	var afr := 0
	for f in M.fleets:
		var key: String = "%s/%s" % [f.role, f.kind]
		kinds[key] = kinds.get(key, 0) + 1
		var fp: Dictionary = W.port_by_id(f.from)
		if not fp.is_empty() and M._african(fp) != "": afr += 1
	print("FLEETS %d (%d from African ports): %s" % [M.fleets.size(), afr, kinds])
	quit()
