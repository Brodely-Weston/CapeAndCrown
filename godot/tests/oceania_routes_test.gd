extends SceneTree
## Stage 1.50: every port of Oceania can be reached by sea from Lisbon, each town stands on land with its berth in open
## water, the island passages work (across the 180th meridian too), and the Pacific peoples' fleets sail their own canoes.
##   godot --headless -s tests/oceania_routes_test.gd
const NEW := ["lapaha", "vavau", "verata", "lakeba", "leulumoega", "safotulafai", "opoa", "papara", "waipio", "kailua", "lahaina",
	"waikiki", "tamaki", "turanganui", "arahura", "nan_madol", "leluh", "hagatna", "hanuabada", "orokolo"]
const NATIONS := ["Tonga", "Fiji", "Samoa", "Society Islands", "Hawaii", "Maui", "Oahu", "Maori", "Pohnpei", "Kosrae", "Chamorro", "Motu"]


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
		var path: PackedVector2Array = M.route_path("lisbon", id, false)
		if path.size() < 2:
			fails.append(id)
		var th: float = W.height_at(float(p.town[0]), float(p.town[1]))
		var dh: float = W.height_at(float(p.dock[0]), float(p.dock[1]))
		if th < 0.5 or dh > -2.0:
			bad.append("%s (town %.1f m, berth %.1f m)" % [id, th, dh])
	print("ROUTES from Lisbon to %d new ports: %d unreachable %s, missing %s  (%d ms)" % [NEW.size(), fails.size(), fails, missing, Time.get_ticks_msec() - t0])
	print("DOCKS bad: %s" % [bad])
	for pair in [["malacca", "hanuabada"], ["hanuabada", "orokolo"], ["ternate", "hagatna"], ["hagatna", "nan_madol"], ["nan_madol", "leluh"],
			["verata", "lakeba"], ["lakeba", "lapaha"], ["lapaha", "vavau"], ["vavau", "leulumoega"], ["leulumoega", "safotulafai"],
			["lapaha", "opoa"], ["opoa", "papara"], ["papara", "waipio"], ["waipio", "kailua"], ["kailua", "lahaina"], ["lahaina", "waikiki"],
			["lapaha", "tamaki"], ["tamaki", "turanganui"], ["tamaki", "arahura"], ["naha", "waikiki"]]:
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
			if not (t in ["rowboat", "tongiaki", "kaulua", "proa", "lakatoi", "wakataua"]):
				wrong.append("%s %s %s" % [f.nation, f.kind, t])
	print("FLEETS %d (%d of the new nations): %s" % [M.fleets.size(), mine, kinds])
	print("FOREIGN HULLS in the new nations' fleets: %s" % [wrong])
	quit()
