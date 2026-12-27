extends SceneTree
## Stage 2.39: corsairs' comings and goings, loot, smugglers, and the captains sent off by themselves, in the sea's traffic without a ship of the player's in it.
##   HOURS=2 godot --headless -s tests/lairs_test.gd
var bad := 0
func ok(c: bool, what: String) -> void:
	print(("ok   " if c else "FAIL ") + what)
	if not c: bad += 1
func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants"); var C = root.get_node("Combat"); var L = root.get_node("Lairs"); var Lo = root.get_node("Loot")
	var F = root.get_node("Fleet"); var G = root.get_node("Game"); var W = root.get_node("World"); var K = root.get_node("Captains"); var R = root.get_node("Renown")
	while not M.ready_done: await process_frame
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 5)
	G.new_game()
	for n: Node in [M, C, L, Lo, F, K, R]: n.set_process(false)
	ok(L.L.size() == 10, "10 lairs")
	var with := 0
	for f in M.fleets: if f.role == "pirate" and f.get("base", "") != "": with += 1
	ok(with >= 25, "%d corsair fleets belong to one" % with)
	# captains
	G.gold = 100000
	var lis: Dictionary = W.port_by_id("lisbon")
	var ms: Array = K.market(lis, 0)
	ok(ms.size() >= 2, "captains in Lisbon: %s" % ", ".join(ms.map(func(c): return "%s %d/%d/%d fee %d" % [c.name, c.nav, c.trade, c.gun, c.fee])))
	ok(K.hire_with_ship(ms[0]), "%s joins with a %s" % [ms[0].name, F.ships[-1].type if not F.ships.is_empty() else "?"])
	var seville: Dictionary = W.port_by_id("seville")
	var rod: Dictionary = K.market(seville, 0)[0]
	F._sync(true)
	ok(K.hire_with_ship(rod), "%s joins with a %s" % [rod.name, F.ships[-1].type])
	ok(not K.hire_with_ship(K.market(W.port_by_id("valencia"), 0)[0]), "no third ship: the limit is %d" % R.fleet_limit())
	F.ships[1].mix = load("res://scripts/crew_types.gd").make_mix(30, "patrol")
	F.ships[1].fittings = load("res://scripts/ship_fittings.gd").shape(F.ships[1].type, load("res://scripts/guns.gd").fit_out({"type": F.ships[1].type, "uid": 5}))
	F._sync(true)
	print("why not trade: '%s'  hunt: '%s'" % [K.why_not(F.ships[0], "trade"), K.why_not(F.ships[1], "hunt")])
	print("haunts ", K.haunts(lis).map(func(h): return "%s %d" % [h[0], h[2]]))
	var gold: int = G.gold
	ok(K.send(F.ships[0], "trade", 10, "lisbon", 1000), "sent trading")
	ok(K.send(F.ships[1], "hunt", 10, "lisbon", 0, K.haunts(lis)[0]), "sent hunting, for %d" % (gold - 1000 - G.gold))
	ok(F.escort().is_empty(), "nobody left in company")
	R.told.connect(func(t): print("   [%d s] R: %s" % [K.clock, t.replace("\n", " / ")])); K.told.connect(func(t): print("   [%d s] K: %s" % [K.clock, t]))
	var secs := 3600.0 * (float(OS.get_environment("HOURS")) if OS.has_environment("HOURS") else 1.0)
	var home := 0; var smug := {}; var sold := 0; var loots := 0; var loot_max := 0
	var was := {}
	var t0 := Time.get_ticks_msec()
	var t := 0.0
	var next := 600.0
	var snap = null
	while t < secs:
		M._step(0.5); C._process(0.5); L._process(0.5); Lo._process(0.5); K._process(0.5); R._process(0.5); F._sync_t = 1.0
		t += 0.5
		loot_max = maxi(loot_max, Lo.items.size())
		for f in M.fleets:
			if f.role == "pirate":
				if float(f.get("linger", 0.0)) > 0.0 and not was.get(f.id, false): home += 1; was[f.id] = true
				elif float(f.get("linger", 0.0)) <= 0.0: was[f.id] = false
			if f.has("smuggler"):
				if not smug.has(f.id): print("   [%d s] smuggler out of %s: %s flag, a %s, %s, for %s" % [t, f.smuggler, f.nation, f.ships[0].type, f.cargo, f.to])
				smug[f.id] = f
				if f.get("homeward", false) and not f.has("counted"): f.counted = true; sold += 1
		if t >= next:
			next += 600.0
			print("[%d s] pirates %d  trophies/loot afloat %d  home %d  %s | %s" % [t, M.fleets.filter(func(f): return f.role == "pirate").size(), Lo.items.size(), home, K.doing(F.ships[0]) if F.ships.size() > 0 else "-", K.doing(F.ships[1]) if F.ships.size() > 1 else "-"])
			if t < 700.0:                                   # through a save and back
				var d = JSON.parse_string(JSON.stringify({"f": F.save_state(), "c": K.save_state(), "l": L.save_state(), "s": root.get_node("Skills").save_state()}))
				L.load_state(d.l); K.load_state(d.c); F.load_state(d.f); root.get_node("Skills").load_state(d.s)
				K._t = 2.0; K._process(0.1)
				ok(F.ships.size() == 2 and not K.fleet_of(F.ships[0]).is_empty(), "both still away after a load: %s | %s" % [K.doing(F.ships[0]), K.doing(F.ships[1])])
	print("took %.1f s; log %s" % [(Time.get_ticks_msec() - t0) / 1000.0, M.pirate_log])
	ok(home > 0, "%d homecomings of corsairs" % home)
	print("smugglers %d, sold up %d, most loot afloat %d, stores %s" % [smug.size(), sold, loot_max, L.L.keys().map(func(k): return "%s %d" % [k, L.units(L.store[k])])])
	print("gold %d, skills %s fame %.1f" % [G.gold, root.get_node("Skills").xp, R.fame])
	print("ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit()
