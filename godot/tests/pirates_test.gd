extends SceneTree
## Headless check of the pirates and the gunnery.
##  1. A staged duel: a lone corsair barca set near a lone merchant barca (it should hunt and attack it), and a
##     second one near a carrack fleet (it should leave it alone).
##  2. Two hours of the whole sea: pirate fleets prowling among the merchant traffic. Reports pirate kinds and
##     sizes, hunts, fights, wins, targets passed over as too strong, balls fired and hits, ships sunk by cause.
##   godot --headless -s tests/pirates_test.gd
func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	var C = root.get_node("Combat")
	var kinds := {}
	var sizes := {}
	var pirates := 0
	for f in M.fleets:
		if f.role != "pirate": continue
		pirates += 1
		kinds[f.kind] = kinds.get(f.kind, 0) + 1
		var types := []
		for s in f.ships: types.append(s.type)
		sizes[",".join(types)] = sizes.get(",".join(types), 0) + 1
	print("pirate fleets %d: %s" % [pirates, sizes])
	# offshore routes: longer, and further from land
	for pair in [["lisbon", "seville"], ["lisbon", "porto"], ["lagos", "malaga"], ["seville", "valencia"], ["lisbon", "funchal"]]:
		var a: PackedVector2Array = M.route_path(pair[0], pair[1], false)
		var b: PackedVector2Array = M.route_path(pair[0], pair[1], true)
		print("route %s>%s: coastal %.0f m (mean %.0f m off land), offshore %.0f m (mean %.0f m off land)" % [pair[0], pair[1], _len(a), _off(M, a), _len(b), _off(M, b)])
	# kinds drawn from the table, many times, to show the mix
	var mix := {}
	for k in 400:
		var pf: Dictionary = M._new_pirate_fleet()
		mix[pf.kind] = mix.get(pf.kind, 0) + 1
	print("pirate kind mix (400 draws): ", mix)

	# ---- 1. staged encounters
	var saved: Array = M.fleets.duplicate()
	M.fleets.clear()
	var lone: Dictionary = M.debug_fleet_from("lisbon", "biscay", 1)
	_retype(M, lone, ["barca"])
	lone.ships[0].erase("crew")
	for k in 120: M._process(0.5)       # get her out to sea
	var lp: Vector2 = M.lead_pos(lone)
	var pf1: Dictionary = M._new_pirate_fleet()
	_retype(M, pf1, ["barca"])
	var lh: float = M.lead_heading(lone)
	var start: Vector2 = M._sea_point_near(lp + Vector2(-sin(lh), -cos(lh)) * 250.0 + Vector2(cos(lh), -sin(lh)) * 300.0, 80.0)
	M._place_line(pf1, start, 0.0)
	M._patrol(pf1)
	pf1.rest = 0.0
	M.fleets.append(pf1)
	var carracks: Dictionary = M.debug_fleet_from("lisbon", "carracks", 4)
	for k in 160: M._process(0.5)
	var pf2: Dictionary = M._new_pirate_fleet()
	_retype(M, pf2, ["barca"])
	var cp: Vector2 = M.lead_pos(carracks)
	M._place_line(pf2, M._sea_point_near(cp + Vector2(400, 0), 80.0), 0.0)
	M._patrol(pf2)
	M.fleets.append(pf2)
	print("odds: corsair barca vs lone barca %.2f, vs carrack fleet %.2f" % [M.pirate_odds(pf1, M._units_of_fleet(lone)), M.pirate_odds(pf2, M._units_of_fleet(carracks))])
	var modes := {}
	var t := 0.0
	var log_every := 20.0
	var next_log := 0.0
	while t < 600.0:
		M._process(0.5)
		C._process(0.5)
		t += 0.5
		for f in [pf1, pf2]:
			var key := "pf%d %s" % [1 if f == pf1 else 2, f.mode]
			if not modes.has(key): modes[key] = t
		if t >= next_log:
			next_log += log_every
			var d := (M.lead_pos(pf1) as Vector2).distance_to(M.lead_pos(lone))
			print("  t=%3.0f pf1 %s target %s dist %.0f | merchant hp %.0f %s | pirate hp %.0f | pf2 %s target %s" % [t, pf1.mode, str(pf1.target), d,
				lone.ships[0].hp, lone.ships[0].state, pf1.ships[0].hp, pf2.mode, str(pf2.target)])
		if lone.ships[0].state == "sinking" and pf1.mode == "prowl" and t > 60.0:
			break
	print("modes first seen (s): ", modes)
	print("staged: shots ", C.log_counts, "  pirate log ", M.pirate_log)

	# ---- 1b. a corsair squadron off Lisbon: the patrol engages, signals, the port sends help (a limited number)
	M.fleets.clear()
	M.backup_log.clear()
	M._backup.clear()
	var W0 = root.get_node("World")
	var lis: Dictionary = W0.port_by_id("lisbon")
	var patrol: Dictionary = M._new_patrol("lisbon", "barcas")
	M.fleets.append(patrol)
	var home: Vector2 = M.roads(lis)
	var sq: Dictionary = M.debug_pirates_at("squadron", M._sea_point_near(home + Vector2(-800, 300), 100.0), 0.0, false)
	var waves := []
	var clock := {"t": 0.0}
	M.backup_called.connect(func(a, b): waves.append([snapped(clock.t, 1.0), b.kind]))
	t = 0.0
	next_log = 0.0
	while t < 720.0:
		M._process(0.5)
		C._process(0.5)
		t += 0.5
		clock.t = t
		if t >= next_log:
			next_log += 30.0
			var line := "  t=%3.0f" % t
			for f in M.fleets:
				var hp := []
				for sh in f.ships: hp.append("%s %.0f%s" % [sh.type, sh.hp, "" if sh.state != "sinking" else " sinking"])
				var lp2: Vector2 = M.lead_pos(f)
				line += " | %s %s %s %s @(%.0f,%.0f) h%.1f v%.1f thr%.2f blk %s ground %.1f" % [f.role, f.kind, f.mode, hp, lp2.x, lp2.y, f.ships[0].heading, f.ships[0].speed, f.ships[0].throttle, f.ships[0].blocker, W0.height_at(lp2.x, lp2.y)]
			print(line)
	for f in M.fleets:
		if f.kind == "heavy_capital":
			var g: Dictionary = f.ships[0]
			print("GALLEY state ", g.state, " path ", f.path, " seg ", f.seg, " mode ", f.mode, " stall ", g.get("stall"), " nudge ", g.get("nudge"), " clear ", g.get("clear_ahead"), " nav ", g.get("nav"))
	print("backup waves (t, kind): ", waves, "  log ", M.backup_log)
	print("offshore check: squadron lair %.0f m from the nearest port (tier band %s)" % [M.coast_dist(sq.lair), str(M.TIER_OFFSHORE[2])])

	if OS.get_environment("QUICK") != "":
		quit()
		return
	# ---- 2. the whole sea, half an hour
	M.fleets = saved
	M.pirate_log.clear()
	C.log_counts.clear()
	var sunk0: int = M.sunk
	var t0 := Time.get_ticks_msec()
	var over_land := 0
	var land_by := {}
	var W = root.get_node("World")
	for step in 3600:
		M._process(0.5)
		C._process(0.5)
		if step % 240 == 0 and OS.get_environment("NEAR") != "":
			var line := "  near@%d:" % (step / 2)
			for pf in M.fleets:
				if pf.role != "pirate": continue
				var plp: Vector2 = M.lead_pos(pf)
				var bd := INF
				var bcd := 0.0
				var bodds := 0.0
				for o in M.fleets:
					if o.role != "trade" or o.state != "sail": continue
					var d: float = (M.lead_pos(o) as Vector2).distance_to(plp)
					if d < bd:
						bd = d
						bcd = M.coast_dist(M.lead_pos(o))
						bodds = M.pirate_odds(pf, M._units_of_fleet(o))
				line += " [%s %s t%d coast %.0f | prey %.0f m, its coast %.0f, odds %.2f, rest %.0f]" % [pf.kind, pf.mode, M._tier_of(pf), M.coast_dist(plp), bd, bcd, bodds, pf.rest]
			print(line)
		if step % 40 == 0:
			for f in M.fleets:
				for s in f.ships:
					if s.state != "sinking" and W.height_at(s.pos.x, s.pos.y) > -0.5:
						over_land += 1
						var lk := "%s %s %s%s" % [f.role, s.type, f.get("mode", f.state), " (abstract)" if f.get("abstract", false) else ""]
						if OS.has_environment("TW_DIAG"): lk += " %d seg %d/%d @%d,%d from %s" % [f.id, f.seg, (f.path as PackedVector2Array).size(), int(s.pos.x), int(s.pos.y), f.from]
						land_by[lk] = land_by.get(lk, 0) + 1
	var ms := Time.get_ticks_msec() - t0
	var now := {}
	for f in M.fleets:
		if f.role == "pirate": now[f.mode] = now.get(f.mode, 0) + 1
	print("after 1800 s: arrivals %d, ships sunk %d, samples over land %d, pirate modes now %s (sim %.2f ms/step)" % [M.arrivals, M.sunk - sunk0, over_land, now, float(ms) / 3600.0])
	print("over land by: ", land_by)
	print("gunnery: ", C.log_counts, "  astar calls %d, %.0f ms" % [M.astar_calls, M.astar_ms])
	print("pirates: ", M.pirate_log)
	var merchant_losses := 0
	for k in M.pirate_log:
		if String(k).begins_with("trade "): merchant_losses += int(M.pirate_log[k])
	print("merchant ships lost: %d; pirate hunts of merchants: %d" % [merchant_losses, int(M.pirate_log.get("pirate hunts", 0))])
	print("backup: ", M.backup_log)
	var roles := {}
	for f in M.fleets: roles[f.role] = roles.get(f.role, 0) + 1
	print("fleets by role now: ", roles)
	# where did pirates fight? distance from the coast of every pirate fleet in a fight, by tier
	quit()


func _len(p: PackedVector2Array) -> float:
	var d := 0.0
	for k in range(1, p.size()): d += p[k - 1].distance_to(p[k])
	return d


## mean distance from the nearest land, sampled every 100 m along a route (from the routing grid)
func _off(M, p: PackedVector2Array) -> float:
	var tot := 0.0
	var n := 0
	for k in range(1, p.size()):
		var seg := p[k - 1].distance_to(p[k])
		var steps := maxi(1, int(seg / 100.0))
		for j in steps:
			var q := p[k - 1].lerp(p[k], float(j) / steps)
			var c: Vector2i = M._cell_of(q)
			tot += minf(float(M._coast[c.y * M._gw + c.x]), M.OFFING_CELLS) * M.CELL
			n += 1
	return tot / maxf(1.0, n)


func _retype(M, f: Dictionary, types: Array) -> void:
	var ships: Array = []
	for t in types:
		var s: Dictionary = M._new_ship(t)
		s.crew = float(root.get_node("World").ships[t].crew_max)
		if ships.size() < (f.ships as Array).size():
			var o: Dictionary = f.ships[ships.size()]
			for k in ["pos", "heading", "state", "speed", "anchor", "anchor_heading", "launch"]:
				if o.has(k): s[k] = o[k]
		ships.append(s)
	f.ships = ships
