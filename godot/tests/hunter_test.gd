extends SceneTree
## Stage 2.39: two captains sent after corsairs for 40 days: what they meet with and what they bring home.
##   godot --headless -s tests/hunter_test.gd
func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants"); var C = root.get_node("Combat"); var L = root.get_node("Lairs"); var Lo = root.get_node("Loot")
	var F = root.get_node("Fleet"); var G = root.get_node("Game"); var W = root.get_node("World"); var K = root.get_node("Captains"); var R = root.get_node("Renown")
	while not M.ready_done: await process_frame
	seed(9); G.new_game(); G.gold = 100000; G.port_id = "seville"
	for n: Node in [M, C, L, Lo, F, K, R]: n.set_process(false)
	var rod: Dictionary = K.market(W.port_by_id("seville"), 0)[0]
	for i in 2:
		var s: Dictionary = M._new_ship("caravelaRedonda"); s.mix = load("res://scripts/crew_types.gd").make_mix(40, "patrol")
		F.add_ship(s, {}); s.captain = rod.duplicate(); s.captain.id = "t%d" % i
	F._sync(true)
	var hs: Array = K.haunts(W.port_by_id("seville"))
	print("haunts ", hs.map(func(h): return "%s %d" % [h[0], h[2]]))
	for i in 2: print("sent off %s: %s" % [hs[i][0], K.send(F.ships[i], "hunt", 40, "seville", 0, hs[i])])
	for n in [K, R]: n.told.connect(func(t): print("   [%d s] %s" % [K.clock, t.replace("\n", " / ")]))
	var both: Array = F.ships.duplicate(); var mode := ["", ""]; var t := 0.0
	while t < 9500.0 and F.ships.any(func(s): return s.has("away")):
		M._step(0.5); C._process(0.5); L._process(0.5); Lo._process(0.5); K._process(0.5); R._process(0.5); F._sync_t = 1.0
		t += 0.5
		for i in 2:
			if not both[i].has("away"): continue
			var f: Dictionary = K.fleet_of(both[i])
			if f.is_empty(): continue
			var m: String = f.mode + (" loot" if f.get("errand", "") == "loot" else "")
			if m != mode[i]: mode[i] = m; print("   [%d s] %d: %s %s hull %d%% plunder %s" % [t, i, m, M._target_name(f.target) if f.target != null else "", 100.0 * both[i].hp / both[i].max_hp, f.booty])
	print("after %d s: fame %.0f" % [t, R.fame])
	quit()
