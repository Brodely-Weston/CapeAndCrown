extends SceneTree
## Headless check of the economy (Stage 1.21): merchant traffic trading through port stocks for a few simulated
## hours (Stage 1.27: ports deal only in general goods and their own specialties). Reports fleet sizes, trade totals, wallets, and how prices of a few goods moved.
##   godot --headless -s tests/economy_test.gd          (QUICK=1: one hour instead of three)
func _initialize() -> void:
	await process_frame
	var M = root.get_node("Merchants")
	var E = root.get_node("Economy")
	var GM = root.get_node("Game")
	var CT = load("res://scripts/crew_types.gd")
	# --- the player: provisions, rations, wages
	GM.crew_mix = CT.make_mix(20, "start")
	E.new_game()
	print("new game: gold %d, cargo %s, food lasts %.1f days, wages %d a day" % [GM.gold, GM.cargo, E.days_left("food"), E.daily_wages()])
	var lost := 0
	var mins := 0.0
	while E.carried("food") > 0.0 and mins < 20.0 * 1440.0:
		lost += E.consume(1.0, GM.crew_mix)
		mins += 1.0
	print("food ran out after %.2f days at sea (lost %d hands on the way)" % [mins / 1440.0, lost])
	var mix: Dictionary = GM.crew_mix
	for h in 24 * 60:
		var l2: int = E.consume(1.0, mix)
		if l2 > 0: mix = CT.trim(mix, l2)
	print("a day without food: crew %d -> %d" % [20, CT.count(mix)])
	GM.crew_mix = CT.make_mix(20, "start")
	GM.gold = 50
	E._on_new_day(1)
	print("payday with 50 ducats: gold %d, arrears %.0f" % [GM.gold, GM.arrears])
	var after: Dictionary = E.settle_arrears(GM.crew_mix)
	print("into port owing: crew %d -> %d (%s), arrears %.0f" % [CT.count(GM.crew_mix), CT.count(after), CT.describe(after), GM.arrears])
	GM.gold = 3000
	E.reset_stocks()
	print("buy 10 salt at lisbon: ", E.player_buy("lisbon", "salt", 10), " gold ", GM.gold, " hold ", E.hold_used(), "/", E.hold_capacity())
	print("sell 10 salt at porto: ", E.player_sell("porto", "salt", 10), " gold ", GM.gold)
	for t in ["barca", "bergantim", "fusta", "galley", "galleon", "nau"]:
		var st: Dictionary = root.get_node("World").ships[t]
		var m60: Dictionary = CT.make_mix(int(ceil(float(st.crew_max) * 0.6)), "start")
		var need := 0
		for g in ["food", "water"]:
			need += int(ceil(float(E.daily_rations(m60)[g]) * 10.0))
		print("  %-10s hold %3d: 10 days at 60%% crew = %d units, %d left for trade" % [t, int(st.cargo), need, int(st.cargo) - need])
	var sizes := {}
	var trade := 0
	var ships := 0
	for f in M.fleets:
		if f.get("role", "trade") != "trade": continue
		trade += 1
		var n: int = (f.ships as Array).size()
		ships += n
		sizes[n] = sizes.get(n, 0) + 1
	print("trading fleets %d, ships %d, by size %s" % [trade, ships, sizes])
	var watch := [["lisbon", "salt"], ["lisbon", "pepper"], ["porto", "salt"], ["seville", "pepper"], ["funchal", "sugar"], ["antwerp", "pepper"], ["cartagena", "alum"], ["london", "alum"], ["bergen", "stockfish"], ["palma", "wheat"], ["safi", "wheat"], ["lisbon", "food"], ["lisbon", "water"]]
	var before := {}
	for w in watch:
		before[w] = [E.stock(w[0], w[1]), E.buy_price(w[0], w[1]), E.sell_price(w[0], w[1])]
	var hours := 1 if OS.has_environment("QUICK") else 3
	var t0 := Time.get_ticks_msec()
	for step in hours * 7200:
		M._process(0.5)
		E._process(0.5)
	print("simulated %d h (%.1f game days) in %.1f s" % [hours, hours * 60.0 / 24.0, (Time.get_ticks_msec() - t0) / 1000.0])
	print("trade log: ", M.trade_log)
	var wallets: Array = []
	var profits: Array = []
	for f in M.fleets:
		if f.get("role", "trade") != "trade": continue
		wallets.append("%s:%d" % [f.kind, int(f.wallet)])
		profits.append(int(f.last_profit))
	profits.sort()
	print("wallets: ", wallets)
	print("last voyage profits (sorted): ", profits)
	for w in watch:
		var b: Array = before[w]
		print("%-8s %-7s stock %6.0f -> %6.0f   buy %4d -> %4d   sell %4d -> %4d" % [w[0], w[1], b[0], E.stock(w[0], w[1]), b[1], E.buy_price(w[0], w[1]), b[2], E.sell_price(w[0], w[1])])
	# the best trades a player could find right now
	var best: Array = []
	for a in root.get_node("World").ports:
		for b in root.get_node("World").ports:
			if a.id == b.id: continue
			for g in E.order:
				if E.stock(a.id, g) < 20.0: continue
				var m := float(E.sell_price(b.id, g)) / float(E.buy_price(a.id, g)) - 1.0
				best.append([m, "%s %s->%s %d->%d" % [g, a.id, b.id, E.buy_price(a.id, g), E.sell_price(b.id, g)]])
	best.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for i in 8:
		print("  margin %+.0f%%  %s" % [best[i][0] * 100.0, best[i][1]])
	var ms := 0
	for i in range(best.size()):
		if float(best[i][0]) > 0.3: ms += 1
	print("route-goods with margin over 30%%: %d of %d" % [ms, best.size()])
	quit()
