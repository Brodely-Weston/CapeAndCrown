extends SceneTree
## Stage 1.69: a merchant fleet in port whose second ship is given a berth she cannot take -- right where her flagship
## already lies at anchor, as happened in Brindisi's roads -- must not go on pushing at it: she drops anchor out of
## formation within BERTH_GIVE_UP (or after BERTH_BUMPS knocks), clear of the flagship, near the pier head, and the
## fleet's ships touch a handful of times at most. Also: berths handed out to a second fleet arriving are clear of the
## first fleet's ships, even after a fleet in the middle of the row has left.
##   godot --headless -s tests/berth_test.gd
func _initialize() -> void:
	root.get_node("Merchants").abstract_far = false          # (the full simulation: a fleet far off would lie snapped to its berths)
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	while not M.ready_done: await process_frame
	var problems: Array = []
	var p: Dictionary = W.port_by_id("brindisi")
	if p.is_empty(): p = W.port_by_id("lisbon")
	var dock := Vector2(p.dock[0], p.dock[1])
	# a trade fleet of two or more, moved to the port and put in it at once
	var f: Dictionary = {}
	for g in M.fleets:
		if g.get("role", "trade") == "trade" and (g.ships as Array).size() >= 2:
			f = g
			break
	if f.is_empty():
		print("BERTH no fleet of two")
		quit()
		return
	for g in M.fleets:
		if g != f and g.state == "port" and String(g.to) == String(p.id):
			M._depart(g)                                  # (a clear roads for the test)
	f.to = p.id
	M._enter_port(f, true)
	var a: Dictionary = f.ships[0]
	var b: Dictionary = f.ships[1]
	# the second ship sent back out 150 m and given the flagship's own berth
	b.state = "sail"
	b.pos = (a.pos as Vector2) + (dock - Vector2(p.town[0], p.town[1])).normalized() * 150.0
	b.anchor = a.pos
	b.berth_t = 0.0
	b.bumps = 0
	f.wait = 9999.0
	var c0: int = M.collisions
	var t := 0.0
	while t < 180.0 and b.state != "anchor":
		M._process(0.25)
		t += 0.25
	var gap: float = (a.pos as Vector2).distance_to(b.pos)
	print("BERTH %s: second ship %s after %.0f s, %.0f m from her flagship, %.0f m from the pier head, %d touches" % [p.id,
		b.state, t, gap, (b.pos as Vector2).distance_to(dock), M.collisions - c0])
	if b.state != "anchor": problems.append("still not anchored after %.0f s" % t)
	if gap < (float(a.B) + float(b.B)) * 0.5 + 2.0: problems.append("anchored on top of her flagship")
	if (b.pos as Vector2).distance_to(dock) > 1000.0: problems.append("drifted off")
	if M.collisions - c0 > 6: problems.append("%d touches" % (M.collisions - c0))
	# berths by where ships lie: a second fleet coming in gets none within 25 m of the first's
	var taken: Array = M.berths_taken(String(p.id))
	var spots: Array = M.anchorage(p, 6, 0, taken)
	var close := 0
	for s in spots:
		for q in taken:
			if (s as Vector2).distance_to(q) < 25.0: close += 1
	print("BERTH a second fleet's six berths: %d within 25 m of a ship already there" % close)
	if close > 0: problems.append("berths given on top of ships at anchor")
	print("BERTH PROBLEMS %s" % [problems])
	quit()
