extends SceneTree
## Stage 2.86: money of other countries, its rates and its changing; markets in the money of the place; barter; savings and loans.
##     godot --headless --path godot -s tests/money_test.gd
var bad := 0
var G: Node
var M: Node
var E: Node
var I: Node
var R: Node
var W: Node


func ok(c: bool, t: String) -> void:
	print(("  ok   " if c else "  BAD  ") + t)
	if not c: bad += 1


func near(a: float, b: float, e: float) -> bool: return absf(a - b) <= e


func days(n: int) -> void:
	for i in n:
		G.day += 1
		M._day(G.day)


func _initialize() -> void: _run()


func _run() -> void:
	await process_frame
	G = root.get_node("Game"); M = root.get_node("Money"); E = root.get_node("Economy"); I = root.get_node("Inventory"); R = root.get_node("Renown"); W = root.get_node("World")
	G.new_game()
	M._rng.seed = 1502
	M.start_rates()
	# ---- what there is
	var C: Dictionary = M.D.currencies
	ok(C.size() >= 50, "%d moneys" % C.size())
	var missing := []
	for id in C:
		if not ResourceLoader.exists(M.model(id)) or I.icon("coin:" + id) == null or String(C[id].text).length() < 40: missing.append(id)
	ok(missing.is_empty(), "a model, a picture and a word for each %s" % [missing])
	var coinless: Array = W.ports.filter(func(p): return M.barters(p.id))
	ok(W.ports.all(func(p): return M.barters(p.id) or C.has(M.of(p.id))), "every port has its money or barters (%d of %d barter)" % [coinless.size(), W.ports.size()])
	ok(M.of("lisbon") == "cruzado" and M.of("venice") == "ducat" and M.of("palermo") == "tari" and M.of("barcelona") == "croat" and M.of("sofala") == "gold_dust" and M.of("vardo") == "" and M.of("bergen") == "skilling" and M.barters("waipio"), "the money of the place")
	# ---- rates
	var lo := 1.0
	var hi := 1.0
	var day := 0.0
	var was: float = M.rate("angel")
	for i in 400:
		days(1)
		for id in M.drift:
			lo = minf(lo, 1.0 + M.lean(id)); hi = maxf(hi, 1.0 + M.lean(id))
		day = maxf(day, absf(M.rate("angel") / was - 1.0)); was = M.rate("angel")
	ok(lo > 0.7 and hi < 1.4 and lo < 0.93 and hi > 1.07, "rates wander between %.2f and %.2f of the ordinary in 400 days" % [lo, hi])
	ok(day < 0.25 and M.rate("ducat") == 1.0, "no wild leaps (most in a day %.3f)" % day)
	# ---- changing money
	G.gold = 20000
	var before: int = G.gold
	var n: int = M.worth_of("lisbon", "cruzado", 1000)
	ok(M.quote("lisbon", "cruzado", n, true) <= 1000 and M.quote("lisbon", "cruzado", n + 1, true) > 1000, "a thousand ducats buy %d cruzados" % n)
	ok(M.change("lisbon", "cruzado", n, true) == "" and I.count("coin:cruzado") == n and G.gold >= before - 1000, "changed")
	ok(M.change("lisbon", "cruzado", n, false) == "" and I.count("coin:cruzado") == 0, "and back")
	var lost: int = before - G.gold
	ok(lost > 20 and lost < 60, "there and back costs %d in a thousand" % lost)
	# no money to be made by changing to and fro at one counter, in big lots or little
	G.gold = 100000
	before = G.gold
	for k in 30:
		M.spent.clear()
		for id in M.offered("lisbon"):
			M.change("lisbon", id, M.worth_of("lisbon", id, [50, 700, 9000][k % 3]), true)
		for id in M.offered("lisbon"):
			while I.count("coin:" + id) > 0:
				if M.change("lisbon", id, mini(I.count("coin:" + id), maxi(1, int([900, 100, 4000][k % 3] / M.rate(id)))), false) != "": break
				M.spent.clear()
	var held := 0.0
	for id in C: if id != "ducat": held += I.count("coin:" + id) * M.rate(id)
	ok(G.gold + held < before, "nothing to be made at one counter (%d of %d left)" % [G.gold + held, before])
	for id in C: I.remove("coin:" + id, I.count("coin:" + id))
	M.push.clear(); M.spent.clear()
	G.gold = 100000
	ok(M.change("lisbon", "cruzado", 60000, true) != "" , "he hasn't so much in the house")
	var p1: float = M.quote("lagos", "cruzado", 100, true)
	M.change("lagos", "cruzado", 3000, true)
	ok(M.quote("lagos", "cruzado", 100, true) > p1, "his price goes up as one buys (%d, %d)" % [p1, M.quote("lagos", "cruzado", 100, true)])
	ok(M.cut("lisbon", "angel") > M.cut("lisbon", "cruzado") and M.cut("lisbon", "tael") > M.cut("lisbon", "angel"), "strange money costs more: %.3f %.3f %.3f" % [M.cut("lisbon", "cruzado"), M.cut("lisbon", "angel"), M.cut("lisbon", "tael")])
	ok("cruzado" == M.offered("lisbon")[0] and M.offered("lisbon").size() > 3 and M.offered("waipio").is_empty(), "on his counter in Lisbon: %s" % [M.offered("lisbon")])
	# ---- at a market
	for id in C: I.remove("coin:" + id, I.count("coin:" + id))
	for pl in [["lisbon", "salt"], ["calicut", "pepper"], ["london", "wool"], ["nanjing", "silk"]]:
		E.reset_stocks()
		G.cargo = {}
		var own: String = M.of(pl[0])
		G.gold = 10000
		M.in_ducats = true
		var q: int = E.quote_buy(pl[0], pl[1], 5)
		M.buy_goods(pl[0], pl[1], 5)
		ok(near(10000 - G.gold, q * (1.0 + M.over(pl[0])), 1.01) and E.carried(pl[1]) == 5.0, "%s, in ducats: %d for what is worth %d" % [pl[0], 10000 - G.gold, q])
		var g0: int = G.gold
		q = E.quote_sell(pl[0], pl[1], 5)
		M.sell_goods(pl[0], pl[1], 5)
		ok(near(G.gold - g0, q * (1.0 - M.over(pl[0])), 1.01), "... sold again for %d of %d" % [G.gold - g0, q])
		M.in_ducats = false
		ok(M.buy_goods(pl[0], pl[1], 5) == 0, "... nothing to be had for %s one hasn't got" % own)
		I.add("coin:" + own, int(4000 / M.rate(own)))
		var c0: int = I.count("coin:" + own)
		g0 = G.gold
		q = E.quote_buy(pl[0], pl[1], 5)
		ok(M.buy_goods(pl[0], pl[1], 5) == 5 and near((c0 - I.count("coin:" + own)) * M.rate(own) - (G.gold - g0), q, 1.01), "... %s %s and %d ducats change, for %d" % [c0 - I.count("coin:" + own), own, G.gold - g0, q])
		c0 = I.count("coin:" + own)
		g0 = G.gold
		q = E.quote_sell(pl[0], pl[1], 5)
		M.sell_goods(pl[0], pl[1], 5)
		ok(near((I.count("coin:" + own) - c0) * M.rate(own) + G.gold - g0, q, 1.01) and I.count("coin:" + own) > c0, "... sold for %d %s and %d ducats, of %d" % [I.count("coin:" + own) - c0, own, G.gold - g0, q])
	# ---- barter
	M.in_ducats = true
	G.ship_type = "nau"
	for pid in ["waipio", "cuzamil", "bezeguiche", "tumbes", "skidegate", "hafnarfjordur", "ternate"]:
		if not M.barters(pid): continue
		E.reset_stocks()
		var p: Dictionary = W.port_by_id(pid)
		var want: Array = p.demand.keys().filter(func(g): return E.trades(pid, g) and not g in p.sells)
		if want.is_empty() or p.sells.is_empty(): continue
		var g: String = want[0]
		var s: String = p.sells[0]
		G.cargo = {g: 30.0, s: 2.0}
		var gold: int = G.gold
		ok(M.need(pid, g) > 1.0 and M.need(pid, s) == 0.0 and M.need_word(pid, s) == "they have their own", "%s needs %s (%.2f: %s), and has its own %s; asks for %s" % [p.name, g, M.need(pid, g), M.need_word(pid, g), s, M.asking(pid)])
		ok(M.barter(pid, {}, {s: 3}) == "They want more for it.", "... nothing for nothing")
		var give: Dictionary = M.make_up(pid, {s: 3})
		ok(not give.is_empty() and M.why_not_barter(pid, give, {s: 3}) == "", "... they would take %s for 3 %s" % [give, s])
		var st: float = E.stock(pid, g)
		ok(M.barter(pid, give, {s: 3}) == "" and E.carried(s) == 5.0 and G.gold == gold and E.stock(pid, g) > st, "... and do; no money has passed; they owe %d" % M.owed_here(pid))
		M.barter(pid, {}, {"water": 5})
		ok(E.carried("water") == 5.0 and M.take_value(pid, "water", 5) == 0, "... water for the fetching")
		var a: float = M.need(pid, g)
		ok(M.need(pid, g, 1000.0) == 0.0 and M.need(pid, g, 60.0) < a, "... and want less of it as they get more")
	# nothing to trade with, and starving
	M.tally.clear()
	G.cargo = {}
	G.crew_mix = {"experienced": 30}
	ok(M.may_ask_help("waipio") and M.ask_help("waipio") > 0 and E.carried("food") > 0.0 and not M.may_ask_help("waipio"), "they won't see him starve, once")
	# ---- savings
	R.fame = 0.0
	R.rep = {}
	G.gold = 100000
	ok(M.bank_at("lisbon") == "Portugal" and M.bank_at("waipio") == "" and M.bank_at("nazare") == "", "banks in the towns, none in a village")
	ok(M.deposit("Portugal", 0, 10000) == "" and M.deposit("Portugal", 1, 20000) == "" and M.deposit("Portugal", 3, 20000) == "" and G.gold == 50000, "money left with them")
	ok(M.deposit("Portugal", 0, 20000) != "", "no more than %d for a stranger" % M.keeps("Portugal"))
	days(30)
	ok(near(M.savings.Portugal.call, 10050, 1), "a month's interest: %.1f" % M.savings.Portugal.call)
	days(60)
	ok(M.savings.Portugal.bound.size() == 1 and near(M.savings.Portugal.call, 10000 * pow(1.0 + 0.005 / 30, 90) + 20600, 5), "ninety days: %.1f" % M.savings.Portugal.call)
	M.break_bond("Portugal", 0)
	ok(G.gold == 70000, "a bond broken: what was put in, no more")
	M.withdraw("Portugal", 999999)
	ok(not M.savings.has("Portugal") and G.gold > 100000, "all had back: %d" % G.gold)
	# ---- loans
	ok(M.why_no_loan("Portugal") != "" and M.borrow("Portugal", 1000, 0) != "", "no loan for an unknown man: %s" % M.why_no_loan("Portugal"))
	var last := 0
	var rate := 1.0
	for c in M.B.credit:
		R.fame = float(c.fame); R.rep["Portugal"] = float(c.standing)
		ok(M.may_borrow("Portugal") > last and M.loan_rate("Portugal", 0) < rate, "fame %d, standing %d: up to %d at %.1f%%" % [c.fame, c.standing, M.may_borrow("Portugal"), M.loan_rate("Portugal", 0) * 100])
		last = M.may_borrow("Portugal"); rate = M.loan_rate("Portugal", 0)
	ok(M.loan_rate("Portugal", 0) > M.saving_rate("Portugal", 3), "nothing to be made by borrowing and saving: %.3f, %.3f" % [M.loan_rate("Portugal", 0), M.saving_rate("Portugal", 3)])
	R.rep["Portugal"] = 0.0
	ok(M.may_borrow("Portugal") == 0, "fame alone is not enough")
	R.fame = 160.0; R.rep["Portugal"] = 20.0; R.rep["Castile"] = 20.0
	G.gold = 0
	ok(M.borrow("Portugal", 30000, 0) == "" and G.gold == 30000 and M.may_borrow("Castile") == 10000, "borrowed 30,000; Castile knows, and would lend 10,000")
	days(30)
	ok(near(M.loans.Portugal.owed, 30000 * pow(1.0 + 0.035 / 30, 30), 2), "a month on he owes %.0f" % M.loans.Portugal.owed)
	G.gold = 50000
	var st0: float = R.standing("Portugal")
	M.repay("Portugal", 10000)
	ok(M.loans.has("Portugal") and G.gold == 40000, "paid in part")
	M.repay("Portugal", 99999)
	ok(not M.loans.has("Portugal") and R.standing("Portugal") > st0, "paid in full, in time: they think better of him (%.1f, %.1f)" % [st0, R.standing("Portugal")])
	# late
	R.rep["Portugal"] = 20.0
	M.borrow("Portugal", 30000, 0)
	M.deposit("Portugal", 0, 5000)
	days(61)
	ok(M.late("Portugal") == 1 and R.standing("Portugal") < 13.0, "late: standing %.1f" % R.standing("Portugal"))
	days(15)
	ok(not M.savings.has("Portugal"), "his savings are taken for it")
	days(16)
	G.gold = 1000
	M.docked("lisbon")
	ok(G.gold == 0 and M.loans.has("Portugal"), "and his purse, in port: still owes %.0f" % M.loans.Portugal.owed)
	G.gold = 99999
	M.docked("seville")
	ok(G.gold == 99999, "not in another king's port")
	M.repay("Portugal", 99999)
	R.fame = 2000.0; R.rep["Portugal"] = 90.0; R.infamy = 0.0
	ok(not M.loans.has("Portugal") and M.why_no_loan("Portugal") != "", M.why_no_loan("Portugal"))
	days(181)
	ok(M.why_no_loan("Portugal") == "", "forgiven in the end")
	R.infamy = 40.0
	ok(M.why_no_loan("Portugal") != "", "nobody lends to a pirate")
	R.infamy = 0.0
	# ---- put by, and taken up again
	M.borrow("Portugal", 5000, 1); M.deposit("Portugal", 2, 700); I.remove("coin:angel", I.count("coin:angel")); I.add("coin:angel", 12); M.tally["waipio"] = 33
	var saved: Dictionary = JSON.parse_string(JSON.stringify({"m": M.save_state(), "i": I.save_state()}))
	var r0: float = M.rate("angel")
	M.new_game(); I.new_game()
	ok(M.loans.is_empty() and M.savings.is_empty() and I.count("coin:angel") == 0, "a new game owes nothing")
	M.load_state(saved.m); I.load_state(saved.i)
	days(1)
	ok(M.loans.Portugal.owed > 5000.0 and M.savings.Portugal.bound.size() == 1 and I.count("coin:angel") == 12 and M.owed_here("waipio") == 33 and near(M.rate("angel"), r0, r0 * 0.25), "saved and loaded")
	I.tidy()
	print("money_test: %s" % ("all OK" if bad == 0 else "%d BAD" % bad))
	quit(bad)
