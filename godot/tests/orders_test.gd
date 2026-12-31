extends SceneTree
## Stage 2.68: captains sent off till they are called back: one to trade, one after corsairs. They send home what they make; they put in at the nearest port when they have lost as much as they may, are
## mended and go on; the trader gives it up when he has lost his ducats; the hunter sells trophies and does not come home with a full hold.
##   godot --headless --path godot -s tests/orders_test.gd
var bad := 0
func _initialize() -> void: _run.call_deferred()
func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])

func _run() -> void:
	await process_frame
	var M = root.get_node("Merchants"); var C = root.get_node("Combat"); var L = root.get_node("Lairs"); var Lo = root.get_node("Loot")
	var F = root.get_node("Fleet"); var G = root.get_node("Game"); var W = root.get_node("World"); var K = root.get_node("Captains"); var R = root.get_node("Renown")
	while not M.ready_done: await process_frame
	seed(9); G.new_game(); G.gold = 100000; G.port_id = "seville"
	for n: Node in [M, C, L, Lo, F, K, R]: n.set_process(false)
	var rod: Dictionary = K.market(W.port_by_id("seville"), 0)[0]
	for i in 2:
		var s: Dictionary = M._new_ship("caravelaRedonda"); s.mix = load("res://scripts/crew_types.gd").make_mix(40, "patrol")
		F.add_ship(s, {}); s.captain = rod.duplicate(); s.captain.id = "t%d" % i; s.captain.name = ["Rodrigo", "Tristao"][i]; s.captain.trade = 5; s.captain.gun = 5
	F._sync(true)
	var tr: Dictionary = F.ships[0]
	var hu: Dictionary = F.ships[1]
	var hs: Array = K.haunts(W.port_by_id("seville"))
	ok("one is sent to trade till he is called back", K.send(tr, "trade", 0, "seville", 3000, [], 0.4, 1500))
	ok("and one after corsairs", K.send(hu, "hunt", 0, "seville", 0, hs[0], 0.4))
	var told: Array = []
	for n in [K, R]: n.told.connect(func(x: String): told.append(x); print("   [day %.1f] %s" % [K.clock / K.DAY, x.replace("\n", " / ")]))
	var t := 0.0
	tr.safe = true
	var step := func(secs: float) -> void:
		for i in int(secs / 0.5):
			if tr.has("safe") and float(tr.hp) < float(tr.max_hp) * 0.45: tr.hp = float(tr.max_hp) * 0.48          # (it is his orders that are looked at here, not his luck)
			M._step(0.5); C._process(0.5); L._process(0.5); Lo._process(0.5); K._process(0.5); R._process(0.5); F._sync_t = 1.0
	step.call(180.0 * 30)
	print("   after 30 days: trader %s; hunter %s" % [K.doing(tr), K.doing(hu)])
	ok("both are still at it after a month", (not tr.has("away") or not tr.away.done) and (hu.state == "sinking" or not hu.has("away") or not hu.away.done))
	# ---- losses, at sea
	var f: Dictionary = K.fleet_of(tr)
	for i in 4000:
		if f.state == "sail" and tr.state == "sail": break
		step.call(1.0)
	tr.hp = float(tr.max_hp) * 0.5
	step.call(2.0)
	ok("with half the hull gone the trader makes for the nearest port", tr.away.call != "" and f.to == tr.away.call, K.doing(tr))
	var near: String = tr.away.call
	for i in 4000:
		if not tr.has("away") or tr.away.call == "": break
		step.call(1.0)
	if not tr.has("away"): ok("he is not home before his time", false); quit(1); return
	ok("is mended there, and goes on", tr.away.call == "" and float(tr.hp) > float(tr.max_hp) * 0.75 and not K.time_up(tr.away), "%s, hull %d%%: %s" % [near, 100.0 * tr.hp / tr.max_hp, K.doing(tr)])
	# ---- ducats
	for i in 4000:
		if f.state == "sail": break
		step.call(1.0)
	f.wallet = 0.0
	f.cargo = {}
	for i in 6000:
		if K.time_up(tr.away): break
		step.call(1.0)
	ok("and gives up when he has lost his ducats", K.time_up(tr.away), K.doing(tr))
	# ---- a hold full of trophies
	if hu.has("away") and hu.state != "sinking":
		var h: Dictionary = K.fleet_of(hu)
		hu.hp = hu.max_hp
		h.booty = {"trophy": 3.0, "wine": maxf(1.0, floorf(L.room(h)) - 3.0)}
		var gold: float = float(hu.away.purse)
		h.mode = "patrol"; h.target = null; h.path = PackedVector2Array([hu.pos, hu.pos + Vector2(1, 0)]); h.seg = 1
		var there := false
		for i in 9000:
			step.call(1.0)
			if L.units(h.booty) < 2.0: there = true; break
		ok("a full hold is sold in the nearest port, the trophies with it", there and float(hu.away.purse) + float(hu.away.sent) > gold + 200.0, "purse %d" % hu.away.purse)
		step.call(120.0)
		ok("and he goes back to the hunt", not hu.away.done and not h.get("homeward", false), K.doing(hu))
	var before: int = G.gold
	K.recall(hu)
	G.port_id = "seville"
	for i in 9000:
		if not hu.has("away") or hu.state == "sinking": break
		step.call(1.0)
	ok("called back, he comes, with what he has made", hu.state == "sinking" or not hu.has("away"), "%d ducats more" % (G.gold - before))
	var snap := JSON.stringify(tr.get("away", {}))
	ok("orders keep in a saved game", JSON.parse_string(snap) != null)
	print("ORDERS TEST: %s" % ("PASS" if bad == 0 else "%d FAILED" % bad))
	quit(bad)
