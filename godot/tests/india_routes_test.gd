extends SceneTree
## Stage 1.36 (and 1.37, the Strait of Malacca): every port of the Indian Ocean (Hormuz and Arabia east of Socotra, Sind, India, Ceylon, the Maldives,
## Bengal) can be reached by sea from Lisbon round the Cape, each town stands on land with its berth in open water, a
## few classic passages, and the fleets afloat in local hulls.
##   godot --headless -s tests/india_routes_test.gd
func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	while not M.ready_done: await process_frame
	var t0 := Time.get_ticks_msec()
	var fails: Array = []
	var bad: Array = []
	var n := 0
	for p in W.ports:
		var plon: float = W.longitude(float(p.dock[0]))
		var plat: float = W.latitude(float(p.dock[1]))
		if plon < 53.0 and not (plon > 47.0 and plat > 24.5):      # (Stage 1.41: and the head of the Gulf)
			continue
		n += 1
		var path: PackedVector2Array = M.route_path("lisbon", p.id, false)
		if path.size() < 2:
			fails.append(p.id)
		var th: float = W.height_at(float(p.town[0]), float(p.town[1]))
		var dh: float = W.height_at(float(p.dock[0]), float(p.dock[1]))
		# (Stage 2.29: a quay's ground may lie a little inland of the town's mark on the map)
		var back: Vector2 = (Vector2(p.town[0], p.town[1]) - Vector2(p.dock[0], p.dock[1])).normalized() * 14.0
		th = maxf(th, W.height_at(float(p.town[0]) + back.x, float(p.town[1]) + back.y))
		if th < 0.5 or dh > -2.0:
			bad.append("%s (town %.1f m, berth %.1f m)" % [p.id, th, dh])
	print("ROUTES from Lisbon to %d Indian Ocean ports: %d unreachable %s  (%d ms)" % [n, fails.size(), fails, Time.get_ticks_msec() - t0])
	print("DOCKS bad: %s" % [bad])
	for pair in [["lisbon", "calicut"], ["aden", "calicut"], ["hormuz", "cambay"], ["muscat", "hormuz"], ["hormuz", "shihr"],
			["diu", "goa"], ["goa", "cochin"], ["cochin", "colombo"], ["colombo", "pulicat"], ["male", "cochin"],
			["pulicat", "chittagong"], ["malindi", "calicut"],
			["cambay", "malacca"], ["pulicat", "malacca"], ["kedah", "singapura"], ["lisbon", "malacca"],
			["basra", "hormuz"], ["bahrain", "cambay"], ["masulipatnam", "pegu"], ["arakan", "chittagong"], ["pegu", "malacca"], ["malacca", "ayutthaya"], ["patani", "pahang"], ["malacca", "preynokor"], ["panduranga", "thanglong"], ["kampot", "vandon"], ["ligor", "thuanhoa"], ["malacca", "gresik"], ["gresik", "banda"], ["kalapa", "palembang"], ["tuban", "ternate"], ["brunei", "manila"], ["sulu", "cebu"], ["butuan", "tidore"], ["hitu", "banda"], ["gelgel", "demak"], ["malacca", "guangzhou"], ["guangzhou", "naha"], ["naha", "fuzhou"], ["ningbo", "hakata"], ["busan", "fuchu"], ["kyoto", "sakai"], ["sakai", "akamagaseki"], ["hanseong", "busan"], ["nanjing", "shanghai"], ["tianjin", "dengzhou"], ["odawara", "hyogo"], ["kagoshima", "naha"], ["hirado", "jeju"], ["obama", "busan"], ["qiongzhou", "yuegang"],
			["martaban", "tenasserim"], ["pasai", "malacca"], ["barus", "pedir"], ["lamuri", "calicut"]]:
		var t1 := Time.get_ticks_msec()
		var pth: PackedVector2Array = M.route_path(pair[0], pair[1], false)
		var L := 0.0
		for i in range(1, pth.size()): L += pth[i - 1].distance_to(pth[i])
		print("ROUTE %-10s -> %-10s %8.0f m  (%.0f min at 8 kn)  %d ms" % [pair[0], pair[1], L, L / 16.0 / 60.0, Time.get_ticks_msec() - t1])
	var kinds := {}
	var ind := 0
	var wrong: Array = []
	for f in M.fleets:
		var key: String = "%s/%s" % [f.role, f.kind]
		kinds[key] = kinds.get(key, 0) + 1
		var fp: Dictionary = W.port_by_id(f.from)
		if fp.is_empty() or W.longitude(float(fp.dock[0])) < 53.0: continue
		ind += 1
		for s in f.ships:
			var t: String = s.type if s is Dictionary else str(s)
			if f.nation != "Portugal" and t in ["barca", "nau", "caravelaRedonda", "lightCaravel", "barinel", "bergantim", "fusta"]:
				wrong.append("%s %s %s" % [f.nation, f.kind, t])
	print("FLEETS %d (%d from Indian Ocean ports): %s" % [M.fleets.size(), ind, kinds])
	print("FOREIGN HULLS in local fleets: %s" % [wrong])
	quit()
