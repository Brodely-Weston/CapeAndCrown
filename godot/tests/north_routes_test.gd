extends SceneTree
## Stage 1.47: every new port of the Baltic, the Russian north, Norway's north and Iceland, the Black Sea's north shore
## and the Croatian and Dalmatian Adriatic can be reached by sea from Lisbon, each town stands on land with its berth in
## open water, a few classic passages, and the new nations' fleets afloat in their own hulls.
##   godot --headless -s tests/north_routes_test.gd
const NEW := ["kholmogory", "ivangorod", "solovki", "varzuga", "pustozersk", "danzig", "puck", "palanga", "konigsberg", "memel",
	"riga", "reval", "pernau", "windau", "stettin", "stralsund", "kolberg", "lubeck", "gozleve", "ozu", "azak", "senj",
	"sebenico", "spalato", "cattaro", "trondheim", "vardo", "hafnarfjordur",
	"stockholm", "kalmar", "soderkoping", "lodose", "gavle", "abo", "viborg", "borga", "rauma", "copenhagen", "malmo", "visby",
	"oslo", "tonsberg", "borg", "skien", "marstrand", "vagan"]
const NATIONS := ["Muscovy", "Poland", "Lithuania", "Teutonic Order", "Livonia", "Pomerania", "Crimea", "Hungary", "Sweden", "Norway"]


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
	for pair in [["hamburg", "lubeck"], ["amsterdam", "danzig"], ["lubeck", "danzig"], ["danzig", "konigsberg"], ["konigsberg", "memel"],
			["memel", "riga"], ["riga", "reval"], ["reval", "ivangorod"], ["stettin", "stralsund"], ["kolberg", "puck"], ["palanga", "windau"],
			["windau", "pernau"], ["bergen", "trondheim"], ["trondheim", "vardo"], ["vardo", "kholmogory"], ["kholmogory", "solovki"],
			["solovki", "varzuga"], ["varzuga", "pustozersk"], ["lisbon", "kholmogory"], ["london", "hafnarfjordur"], ["torshavn", "hafnarfjordur"],
			["constantinople", "azak"], ["kaffa", "gozleve"], ["gozleve", "ozu"], ["venice", "senj"], ["zara", "sebenico"], ["sebenico", "spalato"],
			["ragusa", "cattaro"], ["lubeck", "stockholm"], ["stockholm", "abo"], ["abo", "reval"], ["reval", "viborg"], ["borga", "viborg"],
			["stockholm", "gavle"], ["abo", "rauma"], ["kalmar", "visby"], ["copenhagen", "malmo"], ["soderkoping", "stockholm"], ["bergen", "lodose"],
			["amsterdam", "copenhagen"], ["copenhagen", "oslo"], ["oslo", "tonsberg"], ["tonsberg", "skien"], ["oslo", "borg"],
			["marstrand", "lodose"], ["bergen", "marstrand"], ["trondheim", "vagan"], ["vagan", "bergen"], ["vagan", "vardo"]]:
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
			if t in ["barca", "nau", "caravelaRedonda", "lightCaravel", "barinel", "bergantim"]:
				wrong.append("%s %s %s" % [f.nation, f.kind, t])
	print("FLEETS %d (%d of the new nations): %s" % [M.fleets.size(), mine, kinds])
	print("FOREIGN HULLS in the new nations' fleets: %s" % [wrong])
	quit()
