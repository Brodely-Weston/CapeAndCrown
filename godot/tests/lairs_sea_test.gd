extends SceneTree
## Stage 2.39 with the sea scene: loot hauled in, trophies, witnesses, ports that shut, being hunted, a smuggler's errand, the fleet's limit, skills, the panels, the animals.
var bad := 0
var said: Array = []
func ok(c: bool, what: String) -> void:
	print(("ok   " if c else "FAIL ") + what)
	if not c: bad += 1
func _initialize() -> void: go.call_deferred()
func wait(t: float) -> void:
	var e := 0.0
	while e < t:
		await process_frame
		e += root.get_process_delta_time()
func go() -> void:
	var M = root.get_node("Merchants"); var L = root.get_node("Lairs"); var Lo = root.get_node("Loot"); var F = root.get_node("Fleet"); var G = root.get_node("Game"); var W = root.get_node("World")
	var K = root.get_node("Captains"); var R = root.get_node("Renown"); var S = root.get_node("Skills"); var Q = root.get_node("Quests"); var E = root.get_node("Economy")
	G.new_game(); G.ship_type = "caravelaRedonda"; G.crew_mix = load("res://scripts/crew_types.gd").make_mix(40, "patrol"); G.port_id = "lisbon"; G.arrival = "from_town"; G.gold = 50000
	change_scene_to_file("res://scenes/main.tscn")
	while not M.ready_done or current_scene == null or current_scene.get("port_screen") == null: await process_frame
	await wait(1.0)
	var s = current_scene
	for n in [R, K, Lo, L, S, Q]: n.told.connect(func(t): said.append(t))
	# panels
	s.captains_panel.open(); await process_frame; s.captains_panel.close()
	s.record.open(); await process_frame; s.record.close()
	s.port_screen.refresh_buttons()
	ok(s.port_screen._trophy_btn.visible, "trophies at the capital: '%s'" % s.port_screen._trophy_btn.text)
	var c: Dictionary = K.market(W.port_by_id("lisbon"), 0)[0]
	ok(K.hire_with_ship(c), "hired %s" % c.name)
	s.captains_panel.open(); s.captains_panel._open = int(F.ships[0].uid); s.captains_panel.refresh(); await process_frame
	s.captains_panel._plan[int(F.ships[0].uid)].task = "hunt"; s.captains_panel.refresh(); await process_frame; s.captains_panel.close()
	s.fleet_panel.open(); await process_frame; s.fleet_panel.close()
	# skills
	S.gain("adventure", 300.0); S.gain("combat", 300.0); S.gain("trade", 300.0)
	var v0: float = s.ship.stats.speed
	ok(S.points("adventure") >= 2 and S.learn("fair_wind") and S.learn("quick_helm"), "levels %d, points spent; left %d" % [S.level("adventure"), S.points("adventure")])
	var cap: int = E.hold_capacity(); S.learn("stowage"); S.learn("stowage"); ok(E.hold_capacity() > cap, "hold %d -> %d" % [cap, E.hold_capacity()])
	s.record.open(); await process_frame; s.record.close()
	s._on_set_sail(); s.port_screen.visible = false
	await wait(1.0)
	# a corsair sunk by us, near by
	var at := Vector2(s.ship.position.x, s.ship.position.z)
	var pf: Dictionary = M._make_pirate_fleet("", false)
	pf.booty = {"silk": 5.0}
	M._place_line(pf, M._sea_point_near(at, 60.0), 0.0); M.fleets.append(pf)
	for sh in pf.ships: sh.our_shot = Time.get_ticks_msec(); M.damage_ship(sh, 1e6, "gunfire")
	ok(Lo.items.size() >= 1, "left floating: %s" % [Lo.items.map(func(i): return Lo.text(i.goods))])
	ok(R.fame >= 1.0, "fame %.1f, standing with Portugal %.1f" % [R.fame, R.standing("Portugal")])
	if not Lo.items.is_empty(): s.ship.position.x = Lo.items[0].pos.x; s.ship.position.z = Lo.items[0].pos.y; s.ship.speed = 0.0
	await wait(1.5)
	ok(Q.aboard("trophy") >= 1.0, "aboard: %s" % [G.cargo])
	# an attack that nobody sees; then one that is seen, and told
	for f in M.fleets: if f != F.escort() and (M.lead_pos(f) as Vector2).distance_to(at) < 3000.0 and f.role != "pirate": f.remove = true
	await wait(0.6)
	var v: Dictionary = M.debug_fleet_from("lisbon", "coastal", 1); M.fleets.append(v) if not M.fleets.has(v) else null
	for x in M.fleets: if x != v and x != F.escort() and x.state == "sail" and x.role != "pirate" and (M.lead_pos(x) as Vector2).distance_to(M.lead_pos(v)) < 1200.0: x.remove = true
	await wait(0.6)
	var honest := func(): return M.fleets.filter(func(x): return x.has("word")).size()
	R.attacked(v, v.ships[0], "fired")
	print("     told of it: %d fleets" % honest.call())
	var before: float = R.standing(v.nation)
	var w: Dictionary = M.debug_fleet_from("lisbon", "coastal", 1); if not M.fleets.has(w): M.fleets.append(w)
	M._place_line(w, M._sea_point_near(M.lead_pos(v) + Vector2(200, 0), 100.0), 0.0); w.state = "sail"
	R.attacked(v, v.ships[0], "lost")
	ok(w.has("word") and w.has("haven"), "a witness makes for %s (hurry %s)" % [w.get("haven", "?"), w.get("hurry", 0)])
	M._place_line(w, M.roads(W.port_by_id(w.haven)), 0.0); w.seg = w.path.size(); 
	for i in 100:
		await process_frame
		if not w.has("word"): break
	if w.has("word"): M._enter_port(w)
	ok(R.standing(v.nation) < before and R.infamy > 0.0, "known: standing %.0f, infamy %.0f" % [R.standing(v.nation), R.infamy])
	# shut ports, and hunted
	R.add_standing("Portugal", -60.0)
	ok(R.refuses("Portugal"), "Portugal refuses him")
	s._enter_port(W.port_by_id("lisbon"))
	ok(not s.ship.docked, "Lisbon is shut")
	R.add_infamy(60.0); ok(R.hunted("Portugal"), "and hunts him")
	var p: Dictionary = M._new_patrol("lisbon", "heavy_capital"); M.fleets.append(p)
	at = Vector2(s.ship.position.x, s.ship.position.z)
	M._place_line(p, M._sea_point_near(at + Vector2(-300, 200), 100.0), 0.0); p.ignore = {}; p.mode = "patrol"
	await wait(3.0)
	print("     patrol: odds %.2f, %d m off, %s, foes %s" % [M.pirate_odds(p, M._player_units()), M.lead_pos(p).distance_to(Vector2(s.ship.position.x, s.ship.position.z)), p.ships.map(func(x): return x.state), p.foes])
	ok(p.target is String and p.target == "player", "a patrol is after him (%s)" % p.mode)
	R._hunt_cd = 0.0; R._t = 2.0; await wait(1.5)
	ok(M.fleets.any(func(f): return f.get("sent", false)), "a war fleet sent out")
	M.fleets = M.fleets.filter(func(f): return f.role != "patrol")
	R.new_game()
	# the smuggler's errand
	var q := {}
	for i in 30:
		q = Q.make("smuggler", "safi", "board")
		if not q.is_empty(): break
	ok(not q.is_empty(), "errand: %s — %s | %s" % [q.get("title", ""), q.get("text", ""), q.get("steps", [{}])[0].get("text", "")])
	if not q.is_empty():
		Q.accept(q); await wait(1.2)
		var f: Dictionary = Q._smuggler(q)
		ok(not f.is_empty(), "she is at sea: %s, %d m from the middle of the circle of %d" % [f.ships[0].type, M.lead_pos(f).distance_to(f.beat.c), f.beat.r])
		ok(Q.places().any(func(e): return e.radius > 1000.0), "the circle is on the chart")
		ok(L.suspicion(f, 200.0) != "" and L.suspicion(f, 900.0) == "", "close by: %s" % L.suspicion(f, 200.0))
		var rep: float = R.infamy
		for sh in f.ships: sh.our_shot = Time.get_ticks_msec(); M.damage_ship(sh, 1e6, "gunfire")
		ok(Q.step(q).do == "hand" and R.infamy == rep, "sunk; now: %s; floating %s" % [Q.step(q).text, Lo.items.map(func(i): return Lo.text(i.goods))])
		for g in Q.step(q).goods: G.cargo[g] = 30.0
		ok(Q.hand(q, "safi"), "handed over")
	# the fleet's limit
	F.add_ship(M._new_ship("barca"), {})
	ok(F.ships.size() == 2 and K.hire_with_ship(K.market(W.port_by_id("seville"), 0)[0]) == false, "two ships, and no third")
	R.add_fame(300.0); ok(R.fleet_limit() == 3, "at 300 fame, three")
	# a save
	var d = root.get_node("Fleet").save_state(); ok(d[0].has("captain"), "captains are saved")
	# lairs seen
	var lair: Dictionary = L.L.barbary
	s.ship.position.x = lair.roads.x; s.ship.position.z = lair.roads.y
	await wait(3.0)
	ok(L.known.has("barbary"), "found: %s" % [said.filter(func(t): return t.begins_with("A pirates' lair"))])
	ok(s.lair_view._built.has("barbary"), "and stands there: %d pieces" % (s.lair_view._built.barbary.get_child_count() if s.lair_view._built.has("barbary") else 0))
	# the animals
	s.ship.position.x = 13000.0; s.ship.position.z = 0.0
	await wait(1.0)
	var W2 = s.wildlife
	for id in W2.D.sea:
		W2.groups.clear(); W2.make(id, Vector2(13080.0, 30.0)); s.ship.speed = 9.0
		await wait(0.25)
	for id in W2.D.birds:
		W2.groups.clear(); W2.make(id, Vector2(13080.0, 30.0), "birds"); await wait(0.2)
	W2.groups.clear()
	for id in ["dolphins", "humpbacks", "sardines", "flying_fish"]: W2.make(id, Vector2(13060.0, 30.0))
	for id in ["gulls", "albatrosses"]: W2.make(id, Vector2(13060.0, 30.0), "birds")
	await wait(4.0)
	print("     %d animals: %.0f us a frame" % [W2.animals(), W2.spent_us])
	for t in said: print("     said: ", t.replace("\n", " / "))
	print("ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit()
