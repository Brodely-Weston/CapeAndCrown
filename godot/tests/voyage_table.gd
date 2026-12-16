extends SceneTree
## Stage 1.59: route lengths of some well-known passages, and the game days each takes at a few sea-clock rates.
##   godot --headless -s tests/voyage_table.gd
const PAIRS := [
	["lisbon", "seville", "3-5 days"], ["lisbon", "funchal", "5-7 days"], ["lisbon", "london", "8-14 days"],
	["hamburg", "bergen", "5-8 days"], ["venice", "alexandria", "20-30 days"], ["genoa", "tunis", "4-7 days"],
	["lisbon", "ribeira_grande", "12-16 days"], ["lisbon", "elmina", "25-35 days"],
	["laspalmas", "santo_domingo", "28-35 days"], ["bristol", "bonavista", "30-35 days"],
	["lisbon", "porto_seguro", "40-45 days"], ["malindi", "calicut", "23 days"],
	["aden", "calicut", "20-30 days"], ["calicut", "malacca", "25-35 days"], ["malacca", "guangzhou", "25-35 days"]]

func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	while not M.ready_done: await process_frame
	for pr in PAIRS:
		var pth: PackedVector2Array = M.route_path(pr[0], pr[1], false)
		var L := 0.0
		for i in range(1, pth.size()): L += pth[i - 1].distance_to(pth[i])
		print("VOY %s|%s|%.0f|%s" % [pr[0], pr[1], L, pr[2]])
	quit()
