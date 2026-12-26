extends SceneTree
## Stage 1.68: the far south of South America and the Southern Ocean. The map runs to 70 S; every new port can be
## reached by sea -- those on the Atlantic side from Lisbon, those on the Pacific side from Arica (the planner keeps the
## two oceans apart round Cape Horn, as no one sailed it before Magellan: "sea" in ports.json) -- each town stands on
## land with its berth in open water, the canoe routes work, and the new peoples' fleets sail their own canoes. The
## Drake Passage and the Strait of Magellan are open water to a ship nonetheless, the Southern Ocean's pack ice is
## ground, and Antarctica lies under it.
##   godot --headless -s tests/far_south_routes_test.gd
const NEW := ["uruguay", "parana_guazu", "querandi", "chupat", "aonikenk", "karukinka", "ushuaia", "wulaia", "kawesqar",
	"guaitecas", "chiloe", "ainil", "penco", "arauco", "aliamapu", "copiapo"]
const ATLANTIC := ["uruguay", "parana_guazu", "querandi", "chupat", "aonikenk", "karukinka", "ushuaia", "wulaia"]
const NATIONS := ["Charrua", "Guarani", "Querandi", "Tehuelche", "Selknam", "Yaghan", "Kawesqar", "Chono", "Huilliche",
	"Mapuche", "Chango"]
const OPEN := [["the Drake Passage", -65.0, -59.5], ["the Strait of Magellan (Paso Ancho)", -70.6, -53.5],
	["the Beagle channel", -67.8, -54.91], ["off Cape Horn", -67.3, -56.3], ["off the Falklands", -57.0, -51.0],
	["off South Georgia", -36.0, -53.5]]
const SHUT := [["the Weddell Sea", -40.0, -66.0], ["the Ross Sea", 180.0, -68.0], ["off Antarctica (Enderby)", 50.0, -66.5],
	["the Bellingshausen Sea", -85.0, -68.0]]


func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	while not M.ready_done: await process_frame
	var problems: Array = []
	var bottom: float = W.latitude(W.z0 + W.th * W.cell)
	print("FARSOUTH map bottom %.1f" % bottom)
	if bottom > -69.5: problems.append("the map stops at %.1f" % bottom)
	var t0 := Time.get_ticks_msec()
	var fails: Array = []
	var bad: Array = []
	var missing: Array = []
	for id in NEW:
		var p: Dictionary = W.port_by_id(id)
		if p.is_empty():
			missing.append(id)
			continue
		var hub := "lisbon" if id in ATLANTIC else "arica"
		if int(p.get("sea", -1)) != int(W.port_by_id(hub).get("sea", -2)):
			problems.append("%s is not on %s's sea" % [id, hub])
		var path: PackedVector2Array = M.route_path(hub, id, false)
		if path.size() < 2:
			fails.append(id)
		var th: float = W.height_at(float(p.town[0]), float(p.town[1]))
		var dh: float = W.height_at(float(p.dock[0]), float(p.dock[1]))
		# (Stage 2.29: a quay's ground may lie a little inland of the town's mark on the map)
		var back: Vector2 = (Vector2(p.town[0], p.town[1]) - Vector2(p.dock[0], p.dock[1])).normalized() * 14.0
		th = maxf(th, W.height_at(float(p.town[0]) + back.x, float(p.town[1]) + back.y))
		if th < 0.5 or dh > -2.0:
			bad.append("%s (town %.1f m, berth %.1f m)" % [id, th, dh])
	print("ROUTES to %d new ports: %d unreachable %s, missing %s  (%d ms)" % [NEW.size(), fails.size(), fails, missing, Time.get_ticks_msec() - t0])
	print("DOCKS bad: %s" % [bad])
	if not fails.is_empty() or not missing.is_empty() or not bad.is_empty(): problems.append("routes/docks")
	if int(W.port_by_id("ushuaia").get("sea", 0)) == int(W.port_by_id("kawesqar").get("sea", 0)):
		problems.append("the oceans meet in the planner round Cape Horn")
	for pair in [["uruguay", "parana_guazu"], ["parana_guazu", "querandi"], ["ushuaia", "wulaia"], ["ushuaia", "karukinka"],
			["guaitecas", "chiloe"], ["chiloe", "ainil"], ["ainil", "penco"], ["penco", "arauco"], ["arica", "copiapo"],
			["coquimbo", "aliamapu"], ["meiembipe", "uruguay"], ["querandi", "chupat"], ["chupat", "aonikenk"]]:
		var pth: PackedVector2Array = M.route_path(pair[0], pair[1], false)
		var L := 0.0
		for i in range(1, pth.size()): L += pth[i - 1].distance_to(pth[i])
		print("ROUTE %-12s -> %-12s %9.0f m%s" % [pair[0], pair[1], L, "" if pth.size() >= 2 else "  ** NO ROUTE **"])
		if pth.size() < 2: problems.append("no route %s -> %s" % pair)
	for s in OPEN:
		var p := Vector2((float(s[1]) + 20.0) * W.DEG, -(float(s[2]) - 36.0) * W.DEG)
		var c: Vector2i = M._cell_of(p)
		var open: bool = M._grid[c.y * M._gw + c.x] != 0
		print("FARSOUTH open %-36s h %.1f, route cell %s" % [s[0], W.height_at(p.x, p.y), "open" if open else "CLOSED"])
		if not open: problems.append("%s is shut" % s[0])
	for s in SHUT:
		var p := Vector2((float(s[1]) + 20.0) * W.DEG, -(float(s[2]) - 36.0) * W.DEG)
		var c: Vector2i = M._cell_of(p)
		var open: bool = M._grid[c.y * M._gw + c.x] != 0
		print("FARSOUTH ice  %-36s h %.1f, route cell %s, ice %s" % [s[0], W.height_at(p.x, p.y), "OPEN" if open else "closed", W.on_ice(p.x, p.y)])
		if open or W.height_at(p.x, p.y) < -0.5: problems.append("%s is open water" % s[0])
	var kinds := {}
	var wrong: Array = []
	for f in M.fleets:
		if not (f.nation in NATIONS): continue
		var key: String = "%s/%s/%s" % [f.nation, f.role, f.kind]
		kinds[key] = kinds.get(key, 0) + 1
		for s in f.ships:
			var t: String = s.type if s is Dictionary else str(s)
			if not (t in ["rowboat", "igara", "barkcanoe", "dalca", "wampo", "balsa"]):
				wrong.append("%s %s %s" % [f.nation, f.kind, t])
	print("FLEETS of the new nations: %s" % [kinds])
	print("FOREIGN HULLS in the new nations' fleets: %s" % [wrong])
	if not wrong.is_empty(): problems.append("foreign hulls")
	print("FARSOUTH PROBLEMS %s" % [problems])
	quit()
