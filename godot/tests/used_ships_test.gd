extends SceneTree
## Stage 2.76: second-hand ships: what the yards have, that she costs less than a new one, and that buying her (in place of his own, or for the fleet) leaves everything in order.
##   godot --headless --path godot -s tests/used_ships_test.gd
var bad := 0
func ok(c: bool, t: String) -> void:
	print(("ok    " if c else "FAIL  ") + t)
	if not c: bad += 1
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game"); var W: Node = root.get_node("World"); var F: Node = root.get_node("Fleet")
	var U = load("res://scripts/used_ships.gd"); var SF = load("res://scripts/ship_fittings.gd"); var T = load("res://scripts/ship_trade.gd")
	G.new_game()
	var n := 0; var yards := 0; var dear := 0; var armed := 0; var share := 0.0
	for p: Dictionary in W.ports:
		var l: Array = U.lots(p)
		if not (p.get("ships", []) as Array).is_empty(): yards += 1
		for s: Dictionary in l:
			n += 1
			share += float(U.price(s)) / U.value(s)
			if U.price(s) >= U.value(s): dear += 1
			if (s.fittings.cannon as Array).any(func(c): return c != ""): armed += 1
			if n <= 3: print(s.type, " ", U.price(s), " of ", U.value(s), "\n", U.words(s))
	print("%d ships in %d yards, %.2f of the price of a new one, %d with guns" % [n, yards, share / n, armed])
	ok(n > yards * 0.7 and n < yards * 3, "a small number of them"); ok(dear == 0, "none dearer than new"); ok(armed > n * 0.1, "some have guns")
	var port: Dictionary = W.port_by_id("lisbon"); G.port_id = "lisbon"; U.at = port
	G.gold = 0
	var lots: Array = U.lots(port)
	ok(not lots.is_empty(), "Lisbon has some: %d" % lots.size())
	ok(T.take("used:0").is_empty(), "not without money")
	G.gold = 100000
	var cost: int = U.price(lots[0]) - U.allowed(lots[0])
	var hands: int = CrewCount(G)
	var said: Array = T.take("used:0")
	ok(not said.is_empty() and G.ship_type == lots[0].type and G.gold == 100000 - cost, "bought in part exchange: %s" % [said])
	var whole: float = G.ship_hp / SF.hull(G.ship_type, {}, SF.of(-1))
	ok(absf(whole - float(lots[0].hull)) < 0.02, "her hull is as it was: %.2f" % whole)
	ok(U.lots(port)[0].is_empty() and CrewCount(G) <= hands, "and she is gone from the yard")
	var ship: Node3D = load("res://scenes/ship.tscn").instantiate(); root.add_child(ship)
	await process_frame
	ok(ship.type_id == G.ship_type and absf(ship.hp / ship.max_hp - whole) < 0.03, "at sea she is the same: %d of %d" % [ship.hp, ship.max_hp])
	if lots.size() > 1:
		var no: String = U.join(port, 1)
		ok(no == "" and F.ships.size() == 1 and absf(F.ships[0].hp / F.ships[0].max_hp - float(lots[1].hull)) < 0.02 or no != "", "another for the fleet: %s" % no)
	var C = load("res://scripts/ship_counter.gd").new(); root.add_child(C); C.build(port); C.refresh()
	for b in C._ship_buttons: C.look_at_ship(b.get_meta("id"))
	ok(C._ship_buttons.size() > 3, "the counter shows them")
	G.day += 14
	ok(not U.lots(port).any(func(l): return l.is_empty()), "others come after a fortnight")
	print("USED %s" % ("ALL OK" if bad == 0 else "%d FAILED" % bad)); quit(bad)
func CrewCount(G) -> int: return load("res://scripts/crew_types.gd").count(G.crew_mix)
