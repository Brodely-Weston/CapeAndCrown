extends SceneTree
## Stage 1.38: how far the merchants choose to sail. Draws many new voyages (as fleets are fitted out) and reports the
## straight-line distance from the port of departure to the voyage's destination, by kind of trade; how many voyages
## are put into legs and where long voyages call on the way.
##   godot --headless -s tests/trade_reach_test.gd
func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	while not M.ready_done: await process_frame
	var dists := {}          # group -> [km...]
	var legs := 0
	var n := 0
	var examples: Array = []
	var group_of := func(kind: String) -> String:
		if M.KINDS[kind].get("long_haul", false) or kind == "india_run" or kind == "venetian" or kind == "genoese" or kind == "guinea":
			return "long-haul convoys"
		if int(M.KINDS[kind].size[1]) <= 1:
			return "single coasters"
		return "other traders"
	for i in 700:
		var f: Dictionary = M._new_fleet()
		if f.is_empty(): continue
		n += 1
		var dest: String = f.get("final", "")
		if dest == "": dest = f.to
		var a: Dictionary = W.port_by_id(f.from)
		var b: Dictionary = W.port_by_id(dest)
		var km := Vector2(a.dock[0], a.dock[1]).distance_to(Vector2(b.dock[0], b.dock[1])) / 1000.0
		var g: String = group_of.call(f.kind)
		if not dists.has(g): dists[g] = []
		dists[g].append(km)
		if f.get("final", "") != "":
			legs += 1
			if examples.size() < 6:
				examples.append("%s (%d ships): %s -> %s -> %s" % [f.kind, (f.ships as Array).size(), f.from, f.to, " -> ".join(f.stops + [f.final])])
	print("VOYAGES %d drawn, %d put into legs" % [n, legs])
	for g in dists:
		var arr: Array = dists[g]
		arr.sort()
		var over := 0
		for d in arr:
			if d > 20.0: over += 1
		print("  %-18s %3d voyages  median %5.1f km  90%% under %5.1f km  longest %5.1f km  over 20 km: %d%%" % [g, arr.size(),
			arr[arr.size() / 2], arr[int(arr.size() * 0.9)], arr[arr.size() - 1], int(round(100.0 * over / arr.size()))])
	for e in examples: print("  LEGS " + e)
	quit()
