extends SceneTree
## Stage 2.81: what a ship can bear. Every gun has a weight, a year and a picture; ships of 1502 take none that came later; none too heavy, nor too much in all; those who sail the sea keep to it too;
## the later guns are to be had at Lisbon, for nothing, and the later ships take them.
var bad := 0
func _initialize() -> void: _run.call_deferred()
func ok(yes: bool, what: String) -> void:
	print("ok    " if yes else "FAIL  ", what)
	if not yes: bad += 1


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game"); var W: Node = root.get_node("World")
	for a in ["Merchants", "Economy", "Weather"]: root.get_node(a).process_mode = Node.PROCESS_MODE_DISABLED
	var GU: GDScript = load("res://scripts/guns.gd"); var SF: GDScript = load("res://scripts/ship_fittings.gd"); var SG: GDScript = load("res://scripts/ship_guns.gd")
	var all: Dictionary = GU.data().guns
	var odd: Array = []
	for k: String in all:
		var g: Dictionary = all[k]
		if float(g.get("kg", 0)) < 15.0 or int(g.get("year", 0)) < 1300 or int(g.year) > 1805: odd.append(k)
		if GU.picture(k) == null or GU.picture("%s:ruined" % k) == null or SG._gun(k).is_empty(): odd.append([k, "no picture or model"])
		if bool(SG._gun(k).get("swivel", false)) != bool(g.get("swivel", false)): odd.append([k, "swivel?"])
		for m: String in GU.metals_of(k): if GU.gun(GU.key(k, m, "rusty")).is_empty() and GU.gun(k).metal != m: odd.append([k, m])
	ok(odd.is_empty() and all.size() >= 80, "%d guns, each with a weight, a year, pictures and a model %s" % [all.size(), odd.slice(0, 8)])
	# ---- the rules
	var cant := 0
	odd = []
	for t: String in W.ships:
		if not (W.ships[t] is Dictionary) or GU.room(t) == 0: continue
		if GU.burden(t) <= 0.0 or GU.stoutest(t) <= 0.0: odd.append(t)
		var any := 0
		for k: String in all:
			var no: String = GU.unfit(t, k)
			if (int(all[k].year) > GU.until(t) or float(all[k].kg) > GU.stoutest(t)) != (no != ""): odd.append([t, k, no])
			if no == "": any += 1
			else: cant += 1
			if not W.ships[t].has("later") and no == "" and int(all[k].year) > 1502: odd.append([t, k, "later"])
		if any < 8: odd.append([t, "only", any])
	ok(odd.is_empty(), "every ship has her limits, and something to mount: %d pairs of ship and gun ruled out %s" % [cant, odd.slice(0, 8)])
	# ---- what sails is armed within them
	odd = []
	var most := 0.0; var who := ""
	for t: String in W.ships:
		if not (W.ships[t] is Dictionary) or GU.room(t) == 0: continue
		for u in 60:
			var f: Dictionary = GU.fit_out({"type": t, "uid": u})
			var w: float = GU.weight(f)
			if w > GU.burden(t) + 0.005: odd.append([t, u, snappedf(w, 0.1), GU.burden(t), f.cannon])
			if GU.count(f) > GU.room(t) or GU.count(f) < GU.room(t) * 0.9: odd.append([t, u, "guns", GU.count(f), GU.room(t), f.cannon])
			for s: Dictionary in GU.sets(f): if GU.unfit(t, s.kind) != "": odd.append([t, s.kind, GU.unfit(t, s.kind)])
			if w / GU.burden(t) > most: most = w / GU.burden(t); who = t
		if t in ["barca", "nau", "galley", "galleon", "greatShip", "galleass", "santisimaTrinidad"]:
			var f: Dictionary = GU.fit_out({"type": t, "uid": 7})
			print("      %-18s %6.1f of %6.1f t  %s" % [t, GU.weight(f), GU.burden(t), f.cannon.filter(func(c): return c != "")])
	ok(odd.is_empty(), "other ships are well armed and within what they bear (the fullest: %s, %d%%) %s" % [who, int(most * 100), odd.slice(0, 5)])
	# ---- fitting them
	G.new_game()
	G.ship_type = "nau"; G.fittings = SF.shape("nau", {})
	for id in ["gun:camelo:8", "gun:demiculverin:4", "gun:long12:4", "gun:courser:2", "gun:falconet:2", "gun:culverin:2"]: SF.store(id)
	ok("later day" in SF.cant_mount(-1, 0, "gun:long12:4") and not SF.fit(-1, "cannon", 0, "gun:long12:4"), "a nau of 1502 takes no 12-pounder: %s" % SF.cant_mount(-1, 0, "gun:long12:4"))
	ok("Too heavy for her" in SF.cant_mount(-1, 0, "gun:courser:2") and not SF.fit(-1, "cannon", 0, "gun:courser:2"), "nor a galley's great cannon: %s" % SF.cant_mount(-1, 0, "gun:courser:2"))
	ok(SF.fit(-1, "cannon", 0, "gun:camelo:8") and absf(GU.weight(SF.of(-1)) - 8.8) < 0.01, "eight camelos go aboard: %.1f t" % GU.weight(SF.of(-1)))
	ok("too heavy" in SF.cant_mount(-1, 1, "gun:demiculverin:2") and SF.fit(-1, "cannon", 1, "gun:falconet:2"), "two demi-culverins more are too much: %s; two falconets are not" % SF.cant_mount(-1, 1, "gun:demiculverin:2"))
	ok(SF.cant_mount(-1, 0, "gun:demiculverin:4") == "", "in the place of the camelos four of them would do")
	G.ship_type = "santisimaTrinidad"; G.fittings = SF.shape("santisimaTrinidad", {})
	ok(SF.fit(-1, "cannon", 0, "gun:long12:4") and SF.cant_mount(-1, 1, "gun:carronade68:4") == "" and GU.unfit("galleass", "carronade68") != "" and GU.unfit("galleass", "long12") == "", "the Santísima Trinidad takes them, and carronades; the galleass takes a 12-pounder, but no carronade: %s" % GU.unfit("galleass", "carronade68"))
	# ---- where they are to be had
	var li: Dictionary = W.port_by_id("lisbon")
	var late: Array = GU.later_at(li)
	ok(late.size() == all.keys().filter(func(k): return GU.later(k)).size() and GU.later_at(W.port_by_id("seville")).is_empty() and W.ports.all(func(p): return GU.sold_at(p).all(func(k): return not GU.later(k))), "%d later guns, at Lisbon only" % late.size())
	ok(late.all(func(k): return GU.price("gun:%s:2" % k) == 0 and GU.worth("gun:%s:2" % k) == 0) and GU.price("gun:saker:2") == 720, "and for nothing")
	var C = load("res://scripts/gun_counter.gd").new()
	C.port = li; root.add_child(C); C.refresh()
	G.gold = 0
	var was: int = int(G.components.get("gun:long24:8", 0))
	ok(C.buy_guns("long24", 8) and (SF.of(-1).cannon.has("gun:long24:8") or int(G.components.get("gun:long24:8", 0)) > was), "taken at the counter with an empty purse")
	C._late = true; C.refresh(); await process_frame
	ok(C.get_child_count() > late.size(), "and all of them are shown when asked for (%d rows)" % C.get_child_count())
	G.ship_type = "barca"; G.fittings = SF.shape("barca", {}); G.gold = 100000
	C.refresh()
	ok(C.buy_guns("culverin", 2) and "Too heavy" in C.word, "in a barca, culverins go to the stores: %s" % C.word)
	print("GUN WEIGHT: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(0 if bad == 0 else 1)
