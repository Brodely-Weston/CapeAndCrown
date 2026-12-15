extends SceneTree
## Stage 1.45: fleets keep together. Every ship in a fleet may make her flagship's pace, the flagship eases off for a
## straggler, and a ship that has lost her station (not in action) finds a fresh path back, or is put back on station
## out of the player's sight. Runs 20 minutes of traffic and reports how far the consorts sail from their stations;
## then strands a few on purpose (one far off, one a little off) and checks they come back.
##   godot --headless -s tests/regroup_test.gd
func _initialize() -> void:
	root.get_node("Merchants").abstract_far = false               # (Stage 1.54: station-keeping is the full simulation's, wherever the fleet is)
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	var samples := 0
	var near := 0
	var far := 0
	var worst := 0.0
	var slow_kept := 0                   # consorts slower than their flagship that still kept station
	for step in 2400:
		M._process(0.5)
		if step % 20 != 0 or step < 400: continue
		for f in M.fleets:
			if f.state != "sail" or (f.ships as Array).size() < 2 or float(f.get("engaged", 0.0)) > 0.0: continue
			if float(f.scatter) > 0.0: continue
			for k in range(1, (f.ships as Array).size()):
				var s: Dictionary = f.ships[k]
				if s.state != "sail": continue
				var d := float(s.get("station_d", 0.0))
				samples += 1
				if d < 300.0: near += 1
				if d > 800.0: far += 1
				worst = maxf(worst, d)
				if d < 300.0 and float(W.ships[s.type].speed) < float(W.ships[f.ships[0].type].speed) * 0.9: slow_kept += 1
	print("STATION %d consort samples: %.1f%% within 300 m, %d beyond 800 m, worst %.0f m; slower hulls on station %d; rejoins %d" % [samples, 100.0 * near / maxf(1, samples), far, worst, slow_kept, M.rejoins])
	# strand two consorts: one 2 km off (out of everyone's sight: put back at once), one 600 m off (sails back)
	var problems: Array = []
	var picked: Array = []
	for f in M.fleets:
		if picked.size() >= 2: break
		if f.state != "sail" or f.role != "trade" or (f.ships as Array).size() < 2 or float(f.get("engaged", 0.0)) > 0.0: continue
		var s: Dictionary = f.ships[1]
		var off := 2000.0 if picked.is_empty() else 600.0
		var lead: Vector2 = f.ships[0].pos
		for a in 16:
			var p: Vector2 = lead + Vector2.from_angle(a * TAU / 16.0) * off
			if W.height_at(p.x, p.y) < -6.0:
				s.pos = p
				s.nav = PackedVector2Array()
				picked.append([f, s, off])
				break
	for step in 600:
		M._process(0.5)
	for pk in picked:
		var s: Dictionary = pk[1]
		var d := float(s.get("station_d", -1.0))
		print("STRANDED %.0f m off: now %.0f m from station" % [pk[2], d])
		if d > 300.0 or d < 0.0:
			problems.append("%.0f m stranding not recovered (%.0f m)" % [pk[2], d])
	if picked.size() < 2:
		problems.append("could not strand two consorts")
	print("PROBLEMS ", problems)
	quit()
