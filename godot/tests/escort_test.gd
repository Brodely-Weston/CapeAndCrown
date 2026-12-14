extends SceneTree
## Stage 1.40: which trading fleets sail with warships. Draws many new fleets and reports, by size of fleet, how
## many have an escort and what; checks the escorts sit at the head and tail of the line, carry no goods, and count
## as warships in a corsair's reckoning.
##   godot --headless -s tests/escort_test.gd
func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	while not M.ready_done: await process_frame
	var by := {"small coaster": [0, 0], "middling": [0, 0], "large": [0, 0]}
	var kinds := {}
	var bad: Array = []
	var shown := 0
	for i in 800:
		var f: Dictionary = M._new_fleet()
		if f.is_empty(): continue
		var tons := 0.0
		var nm := 0
		var esc: Array = []
		for k in (f.ships as Array).size():
			var s: Dictionary = f.ships[k]
			if s.get("escort", false):
				esc.append(s.type)
				if k != 0 and k != (f.ships as Array).size() - 1: bad.append("%s: escort in the middle of the line" % f.kind)
			else:
				tons += float(M.World.ships[s.type].tons) if false else float(root.get_node("World").ships[s.type].tons)
				nm += 1
		var g := "small coaster" if nm == 1 and tons < 60.0 else ("large" if tons >= 300.0 or nm >= 3 else "middling")
		by[g][0] += 1
		if not esc.is_empty():
			by[g][1] += 1
			for t in esc: kinds[t] = int(kinds.get(t, 0)) + 1
			M._load_cargo(f)
			var cap: float = M.fleet_capacity(f)
			var carried := 0.0
			for gd in f.cargo: carried += float(f.cargo[gd])
			if carried > cap + 0.5: bad.append("%s carries %.0f in %.0f of merchant holds" % [f.kind, carried, cap])
			if shown < 5:
				shown += 1
				print("  e.g. ", M.describe(f).replace("\n", " | "))
	for g in by:
		print("ESCORTED %-14s %3d of %3d fleets (%d%%)" % [g, by[g][1], by[g][0], int(round(100.0 * by[g][1] / maxi(1, by[g][0])))])
	print("ESCORT SHIPS ", kinds)
	# a corsair reckons an escorted fleet stronger than the same merchantmen alone
	var f2: Dictionary = M._new_fleet()
	var tries := 0
	while tries < 300 and (f2.is_empty() or not (f2.ships as Array).any(func(s): return s.get("escort", false))):
		f2 = M._new_fleet()
		tries += 1
	var all_u: Array = M._units_of_fleet(f2)
	var merch: Array = all_u.filter(func(u): return not u.ref.get("escort", false))
	print("POWER escorted %.0f vs merchantmen alone %.0f" % [M.power_of(all_u), M.power_of(merch)])
	print("PROBLEMS ", bad)
	quit()
