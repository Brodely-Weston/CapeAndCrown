extends SceneTree
## Stage 1.60: ships on land. A merchant fleet put on land is floated off into safe water with its cargo and
## provisions; a pirate fleet on land out of the player's sight is scrapped and another spawned elsewhere; one the
## player can see is floated off instead. Fresh spawns (pirates, merchants in port, departures) never start aground,
## and the ships of a fleet just out of the roads are never stationed inland behind it.
##   godot --headless -s tests/land_watch_test.gd
func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	while not M.ready_done: await process_frame
	var problems: Array = []
	var start_ground := 0
	for f in M.fleets:
		start_ground += (M._aground(f) as Array).size()
	print("AT START ships aground: %d (fleets %d)" % [start_ground, M.fleets.size()])
	if start_ground > 0: problems.append("aground at start %d" % start_ground)
	var saved: Array = M.fleets.duplicate()
	M.fleets.clear()
	var inland := Vector2(W.port_by_id("lisbon").town[0], W.port_by_id("lisbon").town[1]) + Vector2(150, -400)
	print("inland test point h%.1f" % W.height_at(inland.x, inland.y))
	# 1. a merchant fleet on land
	var mf: Dictionary = M.debug_fleet_from("lisbon", "caravels", 2)
	for k in 40: M._process(0.5)
	var cargo_before: Dictionary = (mf.get("cargo", {}) as Dictionary).duplicate()
	for i in (mf.ships as Array).size():
		mf.ships[i].pos = inland + Vector2(0, 30 * i)
	M._land_watch(mf, false)
	var still: Array = M._aground(mf)
	var lp: Vector2 = M.lead_pos(mf)
	print("MERCHANT floated: aground after %s, lead %s h%.1f (%.0f m from where she was), cargo kept %s, in fleets %s" % [still, lp, W.height_at(lp.x, lp.y), lp.distance_to(inland), str(mf.get("cargo", {}) == cargo_before), str(mf in M.fleets)])
	if not still.is_empty() or not (mf in M.fleets) or mf.get("cargo", {}) != cargo_before or mf.get("remove", false): problems.append("merchant not floated cleanly")
	for k in 60: M._process(0.5)
	if not (M._aground(mf) as Array).is_empty(): problems.append("merchant back aground")
	# 2. a pirate fleet on land, out of sight
	var pf: Dictionary = M._new_pirate_fleet()
	M.fleets.append(pf)
	for s in pf.ships: s.pos = inland
	var queued: int = M._respawn.size()
	M._land_watch(pf, false)
	M._process(0.5)
	print("PIRATES out of sight: removed %s, respawn queued %s" % [str(not (pf in M.fleets)), str(M._respawn.size() > queued)])
	if pf in M.fleets or M._respawn.size() <= queued: problems.append("unseen pirates not scrapped")
	# 3. a pirate fleet on land the player can see
	var eye := Node3D.new()
	root.add_child(eye)
	eye.position = Vector3(inland.x + 300.0, 0.0, inland.y)
	M.player = eye
	var pf2: Dictionary = M._new_pirate_fleet()
	M.fleets.append(pf2)
	for s in pf2.ships: s.pos = inland
	M._land_watch(pf2, false)
	print("PIRATES in sight: kept %s, aground after %s" % [str(pf2 in M.fleets and not pf2.get("remove", false)), M._aground(pf2)])
	if not (pf2 in M.fleets) or pf2.get("remove", false) or not (M._aground(pf2) as Array).is_empty(): problems.append("seen pirates not floated")
	M.player = null
	eye.queue_free()
	M.fleets.clear()
	# 4. spawns: pirates, merchants in port, departures (abstract, the line astern out of the roads)
	var pa := 0
	for k in 300:
		var p3: Dictionary = M._new_pirate_fleet()
		if not p3.is_empty(): pa += (M._aground(p3) as Array).size()
	print("SPAWN 300 pirate fleets: ships aground %d, redrawn %d" % [pa, int(M.land_log.get("pirates_redrawn", 0))])
	if pa > 0: problems.append("pirate spawns aground %d" % pa)
	var ma := 0
	var slot_bad := 0
	var n := 0
	for k in 160:
		var nf: Dictionary = M._new_fleet()
		if nf.is_empty(): continue
		M.fleets.append(nf)
		nf.to = nf.from
		nf.final = ""
		nf.stops = []
		M._enter_port(nf, true)
		M._land_watch(nf, true)
		ma += (M._aground(nf) as Array).size()
		nf.wait = 0.0
		M._depart(nf)
		nf.abstract = true
		for j in 6:
			M._abstract_step(nf, 1.0)
			slot_bad += (M._aground(nf) as Array).size()
		n += 1
		M.fleets.erase(nf)
	print("SPAWN %d merchant fleets in port: ships aground %d; out of the roads (abstract, 6 s): ship-samples aground %d" % [n, ma, slot_bad])
	if ma > 0: problems.append("merchant spawns aground %d" % ma)
	if slot_bad > 0: problems.append("abstract stations aground %d" % slot_bad)
	M.fleets = saved
	print("LAND LOG %s" % [M.land_log])
	print("LAND WATCH PROBLEMS %s" % [problems])
	quit()
