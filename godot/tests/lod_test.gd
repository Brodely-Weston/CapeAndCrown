extends SceneTree
## Stage 1.54: fleets far from the player are held abstract (a position along the route) and brought back into
## the full simulation as the player nears. Checks that abstract fleets keep sailing and arriving, never stand
## over land, and that a fleet woken up beside the "player" sails on cleanly (no hull on land, none overlapping,
## the flagship under way).
##   godot --headless -s tests/lod_test.gd
func _initialize() -> void:
	await process_frame
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	while not M.ready_done:
		await process_frame
	var land := 0
	var samples := 0
	var land_at := {}
	for step in (int(OS.get_environment("TW_DIAG")) if OS.has_environment("TW_DIAG") else 1800):                    # 15 minutes at half-second steps, the view at Lisbon
		M._process(0.5)
		if step % 20 == 0:
			for f in M.fleets:
				if not f.get("abstract", false): continue
				for si in (f.ships as Array).size():
					var s: Dictionary = f.ships[si]
					if s.state == "sinking": continue
					samples += 1
					if W.height_at(s.pos.x, s.pos.y) > -0.5:
						land += 1
						var k := "%s ship %d seg %d/%d legend %d clear %s a %s b %s h %.1f" % [f.kind, si, f.seg, (f.path as PackedVector2Array).size(), int(f.get("abs_leg_end", -1)), M._clear_line(f.path[f.seg - 1], f.path[f.seg]) if f.seg > 0 and f.seg < (f.path as PackedVector2Array).size() else "?", f.path[f.seg - 1] if f.seg > 0 else "", f.path[f.seg] if f.seg < (f.path as PackedVector2Array).size() else "", W.height_at(s.pos.x, s.pos.y)] if OS.has_environment("TW_DIAG") else "%s %s %s" % [f.kind, f.state, s.state]
						land_at[k] = land_at.get(k, 0) + 1
	var held := 0
	for f in M.fleets:
		if f.get("abstract", false): held += 1
	print("ABSTRACT %d of %d fleets held; log %s; arrivals %d; abstract ship samples %d, over land %d %s" % [held, M.fleets.size(), M.abstract_log, M.arrivals, samples, land, land_at])
	# wake fleets one at a time where they are (the view jumps onto them), then sail on for a minute
	var tried := 0
	var bad: Array = []
	var stalled: Array = []
	for f in M.fleets.duplicate():
		if tried >= (0 if OS.has_environment("TW_DIAG") else 24): break
		if not f.get("abstract", false) or f.state != "sail" or f.role != "trade" or (f.ships as Array).size() < 2: continue
		tried += 1
		var lead: Vector2 = M.lead_pos(f)
		M.cine_focus = lead
		var moved := 0.0
		var onland := 0
		var overlap := 0
		var p0 := lead
		for step in 240:                 # two minutes at half-second steps
			M._process(0.5)
			if f.get("abstract", false): break
			if step >= 20 and step % 10 == 0:
				var ss: Array = f.ships
				for a in ss.size():
					var sa: Dictionary = ss[a]
					if sa.state == "sinking": continue
					if W.height_at(sa.pos.x, sa.pos.y) > -0.5: onland += 1
					for b in range(a + 1, ss.size()):
						var sb: Dictionary = ss[b]
						if (sa.pos as Vector2).distance_to(sb.pos) < (float(sa.B) + float(sb.B)) * 0.45: overlap += 1
		moved = p0.distance_to(M.lead_pos(f))
		if (onland > 0 or overlap > 0) and OS.has_environment("TW_DIAG"):
			for si in (f.ships as Array).size():
				var s: Dictionary = f.ships[si]
				print("  ship %d %s h %.1f speed %.1f blocker %s pos %s lead %s" % [si, s.state, W.height_at(s.pos.x, s.pos.y), float(s.speed), s.get("blocker", ""), s.pos, M.lead_pos(f)])
		if onland > 0 or overlap > 0:
			bad.append("%d %s land %d overlap %d" % [f.id, f.kind, onland, overlap])
		if moved < 60.0 and f.state == "sail":
			stalled.append("%d %s moved %.0f m" % [f.id, f.kind, moved])
	M.cine_focus = Vector2.INF
	print("WOKEN %d fleets: %d bad %s; %d stalled %s" % [tried, bad.size(), bad, stalled.size(), stalled])
	quit()
