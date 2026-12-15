extends SceneTree
## Stage 1.53: every port of the Caribbean can be reached by sea from Lisbon, each town stands on land with its berth in
## open water, the island passages and the Indies run work, and the island peoples' fleets sail their own canoes.
##   godot --headless -s tests/caribbean_routes_test.gd
const NEW := ["santo_domingo", "puerto_plata", "yaguana", "boca_yuma", "guaynia", "maima", "baracoa", "jagua", "guanahani",
	"waitukubuli", "karukera", "hairouna"]
const NATIONS := ["Xaragua", "Higuey", "Boriken", "Cuba", "Jamaica", "Lucayans", "Kalinago"]


func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	while not M.ready_done: await process_frame
	var t0 := Time.get_ticks_msec()
	var fails: Array = []
	var bad: Array = []
	var missing: Array = []
	for id in NEW:
		var p: Dictionary = W.port_by_id(id)
		if p.is_empty():
			missing.append(id)
			continue
		# (Stage 1.51: the world wraps at 165 W and no route is planned across the seam -- Hawai'i and the Society
		# Islands are reached from Waipi'o, the rest from Lisbon)
		var hub := "waipio" if int(p.get("sea", 0)) == int(W.port_by_id("waipio").get("sea", 0)) else "lisbon"
		var path: PackedVector2Array = M.route_path(hub, id, false) if id != hub else PackedVector2Array([Vector2.ZERO, Vector2.ONE])
		if path.size() < 2:
			fails.append(id)
		var th: float = W.height_at(float(p.town[0]), float(p.town[1]))
		var dh: float = W.height_at(float(p.dock[0]), float(p.dock[1]))
		if th < 0.5 or dh > -2.0:
			bad.append("%s (town %.1f m, berth %.1f m)" % [id, th, dh])
	print("ROUTES from Lisbon to %d new ports: %d unreachable %s, missing %s  (%d ms)" % [NEW.size(), fails.size(), fails, missing, Time.get_ticks_msec() - t0])
	print("DOCKS bad: %s" % [bad])
	for pair in [["seville", "santo_domingo"], ["laspalmas", "santo_domingo"], ["santo_domingo", "puerto_plata"], ["santo_domingo", "boca_yuma"],
			["boca_yuma", "guaynia"], ["santo_domingo", "yaguana"], ["yaguana", "maima"], ["yaguana", "baracoa"], ["baracoa", "jagua"],
			["baracoa", "guanahani"], ["guaynia", "waitukubuli"], ["waitukubuli", "karukera"], ["waitukubuli", "hairouna"], ["puerto_plata", "seville"]]:
		var t1 := Time.get_ticks_msec()
		var pth: PackedVector2Array = M.route_path(pair[0], pair[1], false)
		var L := 0.0
		for i in range(1, pth.size()): L += pth[i - 1].distance_to(pth[i])
		print("ROUTE %-12s -> %-12s %9.0f m  (%.0f min at 8 kn)  %d ms%s" % [pair[0], pair[1], L, L / 16.0 / 60.0, Time.get_ticks_msec() - t1,
			"" if pth.size() >= 2 else "  ** NO ROUTE **"])
	var kinds := {}
	var mine := 0
	var wrong: Array = []
	for f in M.fleets:
		if not (f.nation in NATIONS): continue
		mine += 1
		var key: String = "%s/%s/%s" % [f.nation, f.role, f.kind]
		kinds[key] = kinds.get(key, 0) + 1
		for s in f.ships:
			var t: String = s.type if s is Dictionary else str(s)
			if not (t in ["rowboat", "canoa", "piragua"]):
				wrong.append("%s %s %s" % [f.nation, f.kind, t])
	print("FLEETS %d (%d of the new nations): %s" % [M.fleets.size(), mine, kinds])
	print("FOREIGN HULLS in the new nations' fleets: %s" % [wrong])
	quit()
