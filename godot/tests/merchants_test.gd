extends SceneTree
## Headless check of the merchant fleets: an hour of simulated traffic; reports voyages, collisions, ships sunk,
## detours, ships over land, hulls overlapping, and fleets that never got going.
##   godot --headless -s tests/merchants_test.gd
func _initialize() -> void:
	root.get_node("Merchants").abstract_far = OS.has_environment("TW_ABSTRACT")      # the full simulation everywhere, unless asked
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	var kinds := {}
	var sizes := {}
	for f in M.fleets:
		kinds[f.kind] = kinds.get(f.kind, 0) + 1
		sizes[(f.ships as Array).size()] = sizes.get((f.ships as Array).size(), 0) + 1
	print("fleets ", M.fleets.size(), " kinds ", kinds, " sizes ", sizes)
	var hits: Array = []
	M.collision.connect(func(a, b, closing, da, db, pl): hits.append([a, b, closing, da, db]))
	var where := {}
	M.impact.connect(func(at, _n, _c, _pl):
		var best := ""
		var bd := INF
		for pp in root.get_node("World").ports:
			var d: float = at.distance_to(Vector2(pp.dock[0], pp.dock[1]))
			if d < bd: bd = d; best = pp.id
		var key: String = best if bd < 600.0 else "open sea"
		where[key] = where.get(key, 0) + 1)
	var aground := 0
	var land_by := {}
	var overlaps := 0
	var routes := {}
	var t0 := Time.get_ticks_msec()
	for step in 7200:
		M._process(0.5)
		if step % 20 == 0:
			var all: Array = []
			for f in M.fleets:
				routes[f.from + ">" + f.to] = true
				for s in f.ships:
					if s.state == "sinking": continue
					if W.height_at(s.pos.x, s.pos.y) > -0.5:
						aground += 1
						var lk := "%s %s %s @%d,%d" % [f.get("role", "trade"), f.get("kind"), f.get("mode", f.state), int(s.pos.x / 100) * 100, int(s.pos.y / 100) * 100]
						land_by[lk] = land_by.get(lk, 0) + 1
					all.append(s)
			for a in all.size():
				for b in range(a + 1, all.size()):
					if (all[a].pos as Vector2).distance_to(all[b].pos) < (float(all[a].B) + float(all[b].B)) * 0.45:
						overlaps += 1
	var ms := Time.get_ticks_msec() - t0
	var detours := 0
	for f in M.fleets: detours += int(f.detours)
	print("after 3600 s: arrivals %d, routes %d, collisions %d, sunk %d, detours %d, samples over land %d, overlapping hulls %d (sim %.2f ms/step)" % [M.arrivals, routes.size(), M.collisions, M.sunk, detours, aground, overlaps, float(ms) / 7200.0])
	print("collisions by kind: ", M.collision_log)
	print("collisions where: ", where)
	print("over land by: ", land_by)
	var dets := {}
	for f in M.fleets: dets[f.get("role", "trade")] = dets.get(f.get("role", "trade"), 0) + int(f.detours)
	print("detours by role: ", dets)
	print("detours by cause: ", M.detour_log)
	var hard := 0
	var mx := 0.0
	for h in hits:
		if float(h[2]) > 4.0: hard += 1
		mx = maxf(mx, float(h[2]))
	print("collisions: %d, hard (closing > 2 kn) %d, hardest closing %.1f (%.1f kn)" % [hits.size(), hard, mx, mx * 0.5])
	for f in M.fleets:
		var L0: Dictionary = f.ships[0]
		var near := INF
		var near_tag := ""
		for g in M.fleets:
			for o in g.ships:
				if o == L0: continue
				var d: float = (o.pos as Vector2).distance_to(L0.pos)
				if d < near:
					near = d
					near_tag = "fleet %d %s" % [g.id, o.state]
		print("  from %-9s at (%.0f,%.0f) " % [f.from, L0.pos.x, L0.pos.y], "  %2d %-5s lead %s spd %.1f thr %.2f blocker %s nearest %.0f m (%s) seg %d/%d detours %d | %s" % [f.id, f.state, L0.state, L0.speed, L0.throttle, L0.blocker, near, near_tag, f.seg, (f.path as PackedVector2Array).size(), f.detours, M.describe(f).replace("\n", " | ")])
	quit()
