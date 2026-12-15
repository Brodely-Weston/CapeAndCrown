extends SceneTree
## Stage 1.50: every port of Oceania can be reached by sea from Lisbon, each town stands on land with its berth in open
## water, the island passages work (across the 180th meridian too), and the Pacific peoples' fleets sail their own canoes.
##   godot --headless -s tests/oceania_routes_test.gd
const NEW := ["lapaha", "vavau", "verata", "lakeba", "leulumoega", "safotulafai", "opoa", "papara", "waipio", "kailua", "lahaina",
	"waikiki", "tamaki", "turanganui", "arahura", "nan_madol", "leluh", "hagatna", "hanuabada", "orokolo",
	# Stage 1.51: Melanesia and Ezo
	"kiriwina", "muyuw", "dobu", "amphlett", "roviana", "langalanga", "mele", "hienghene", "mare",
	"kaminokuni", "yoichi", "ishikari", "soya", "akkeshi", "shiranushi",
	# Stage 1.52: the eastern Pacific
	"avarua", "anaa", "taiohae", "atuona", "rikitea", "anakena", "skidegate", "ozette", "syuxtun", "limuw", "tehuantepec",
	"xoconochco", "nata", "terarequi", "jocay", "salango", "puna", "tumbes", "chanchan", "pachacamac", "chincha", "arica", "coquimbo"]
const NATIONS := ["Tonga", "Fiji", "Samoa", "Society Islands", "Hawaii", "Maui", "Oahu", "Maori", "Pohnpei", "Kosrae", "Chamorro", "Motu",
	"Kiriwina", "Dobu", "New Georgia", "Malaita", "Efate", "Kanak", "Ainu", "Kakizaki",
	"Rarotonga", "Marquesas", "Tuamotu", "Mangareva", "Rapa Nui", "Haida", "Makah", "Chumash", "Zapotec", "Aztec", "Cueva", "Manteno", "Inca"]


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
	for pair in [["malacca", "hanuabada"], ["hanuabada", "orokolo"], ["ternate", "hagatna"], ["hagatna", "nan_madol"], ["nan_madol", "leluh"],
			["verata", "lakeba"], ["lakeba", "lapaha"], ["lapaha", "vavau"], ["vavau", "leulumoega"], ["leulumoega", "safotulafai"],
			["opoa", "papara"], ["papara", "waipio"], ["waipio", "kailua"], ["kailua", "lahaina"], ["lahaina", "waikiki"],
			["lapaha", "tamaki"], ["tamaki", "turanganui"], ["tamaki", "arahura"],
			["hanuabada", "dobu"], ["dobu", "amphlett"], ["amphlett", "kiriwina"], ["kiriwina", "muyuw"], ["roviana", "langalanga"],
			["mele", "hienghene"], ["hienghene", "mare"], ["hakata", "kaminokuni"], ["kaminokuni", "yoichi"], ["yoichi", "ishikari"],
			["ishikari", "soya"], ["soya", "shiranushi"], ["soya", "akkeshi"], ["obama", "kaminokuni"],
			["opoa", "avarua"], ["opoa", "anaa"], ["anaa", "taiohae"], ["taiohae", "atuona"], ["anaa", "rikitea"], ["rikitea", "anakena"],
			["skidegate", "ozette"], ["syuxtun", "limuw"], ["tehuantepec", "xoconochco"], ["xoconochco", "nata"], ["nata", "terarequi"],
			["terarequi", "jocay"], ["jocay", "salango"], ["salango", "puna"], ["puna", "tumbes"], ["tumbes", "chanchan"],
			["chanchan", "pachacamac"], ["pachacamac", "chincha"], ["chincha", "arica"], ["arica", "coquimbo"]]:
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
			if not (t in ["rowboat", "tongiaki", "kaulua", "proa", "lakatoi", "wakataua", "masawa", "tomoko", "itaomachip", "kenminsen", "sekibune", "kobaya", "balsa", "tomol", "tluu", "acalli"]):
				wrong.append("%s %s %s" % [f.nation, f.kind, t])
	print("FLEETS %d (%d of the new nations): %s" % [M.fleets.size(), mine, kinds])
	print("FOREIGN HULLS in the new nations' fleets: %s" % [wrong])
	quit()
