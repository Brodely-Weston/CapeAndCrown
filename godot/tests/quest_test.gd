extends SceneTree
## Stage 1.86: quests. Every kind can be made in most of the world and makes sense; boards fill and empty; the keeper has three
## rumours and then none until the days are up; goods carried for others can't be sold, and are paid for where they belong; corsairs
## are counted; a place at sea is found by sailing there; what is late or lost is over; a scripted quest runs its steps and leads
## on to the next; and a save brings all of it back.
##   godot --headless -s tests/quest_test.gd
var bad := 0

func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var Q = root.get_node("Quests"); var G = root.get_node("Game"); var W = root.get_node("World"); var E = root.get_node("Economy"); var M = root.get_node("Merchants"); var F = root.get_node("Fleet")
	var L = root.get_node_or_null("Loading")
	G.new_game()
	G.arrival = "from_town"
	change_scene_to_file("res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 200000 and not (M.ready_done and current_scene and (L == null or not L.active)): await process_frame
	for i in 10: await process_frame
	var said: Array = []
	Q.told.connect(func(t: String): said.append(t))
	# ---- every kind, from every port
	var made := {}
	var odd: Array = []
	for type: String in Q.D.types:
		for source: String in ["board", "rumor"]:
			if float(Q.D.types[type][source]) == 0.0: continue
			var n := 0
			for p: Dictionary in W.ports:
				if type == "search" and int(hash(p.id)) % 6 != 0: continue
				var q: Dictionary = Q.make(type, p.id, source)
				if q.is_empty(): continue
				n += 1
				var words: String = q.title + q.text + q.done + str(q.steps.map(func(s): return s.text + s.get("told", "")))
				if "{" in words or "(s)" in words or q.pay < 40 or q.pay > 60000 or q.days < 5: odd.append([p.id, type, q.title, q.text, q.pay, q.days])
				for s: Dictionary in q.steps:
					if s.do == "reach" and W.height_at(s.x, s.z) > -2.0: odd.append([p.id, "on land"])
					if s.has("port") and not M.same_sea(p, W.port_by_id(s.port)): odd.append([p.id, "another sea"])
			made[type + "/" + source] = n
	ok(odd.is_empty(), "requests of every kind from %d ports %s %s" % [W.ports.size(), made, odd.slice(0, 4)])
	ok(made["delivery/board"] > 300 and made["passage/board"] > 300 and made["supply/rumor"] > 150 and made["news/rumor"] > 300 and made["hunt/rumor"] > 60 and made["search/rumor"] > 40, "in most of the world")
	for i in 5: print("      · ", ["delivery", "supply", "hunt", "search", "news"][i], ": ", Q.make(["delivery", "supply", "hunt", "search", "news"][i], "lisbon", ["board", "rumor", "rumor", "rumor", "rumor"][i]).text)
	# ---- boards
	Q.new_game()
	var sizes: Array = []
	var ids := {}
	for d in 60:
		G.day = d
		var b: Array = Q.board("lisbon")
		sizes.append(b.size())
		for q in b: ids[q.uid] = q.type
	ok(sizes.max() <= 5 and sizes.min() < sizes.max() and ids.size() > 8, "Lisbon's board over sixty days: %d papers, %d to %d at a time" % [ids.size(), sizes.min(), sizes.max()])
	G.day = 60
	var before: Array = Q.board("lisbon").duplicate()
	ok(str(Q.board("lisbon")) == str(before), "it is the same board a moment later")
	# ---- rumours: three, then none till the days are up
	var got: Array = []
	for i in 5: got.append(not Q.ask("lisbon").quest.is_empty())
	ok(got == [true, true, true, false, false] and Q.open_rumors("lisbon").size() == 3, "three rumours and no more %s" % [got])
	ok(not Q.ask("seville").quest.is_empty(), "another town's keeper has his own")
	G.day += int(Q.D.rumor.days) - 1
	ok(Q.ask("lisbon").quest.is_empty(), "nor the day before they are up")
	G.day += 1
	ok(not Q.ask("lisbon").quest.is_empty(), "then he has heard more")
	# ---- a consignment
	Q.new_game()
	G.cargo = {}
	var dq: Dictionary = {}
	while dq.is_empty(): dq = Q.make("delivery", "lisbon", "board")
	var good: String = Q.consigned(dq).keys()[0]
	var n: int = int(Q.consigned(dq)[good])
	ok(Q.accept(dq) == "" and int(E.carried(good)) == n, "%d %s put aboard" % [n, good])
	ok(E.sellable(good) == 0 and E.player_sell("lisbon", good, n) == 0, "not ours to sell")
	E.player_buy("lisbon", good, 2)
	ok(E.sellable(good) == int(E.carried(good)) - n, "but our own is")
	var dest: String = dq.steps[0].port
	ok(not Q.hand(dq, "lisbon") and Q.business(dest).size() == 1, "nothing to be done about it here")
	var purse: int = G.gold
	ok(Q.hand(dq, dest) and G.gold == purse + dq.pay and Q.active.is_empty() and Q.held(good) == 0.0, "handed over at %s, %d ducats: %s" % [dest, dq.pay, said[-1].replace("\n", " / ")])
	# lost with the ship
	dq = {}
	while dq.is_empty(): dq = Q.make("delivery", "lisbon", "board")
	Q.accept(dq)
	G.cargo = {}
	Q.cargo_lost()
	ok(Q.active.is_empty(), "lost with the hold")
	dq = {}
	while dq.is_empty(): dq = Q.make("delivery", "lisbon", "board")
	Q.accept(dq)
	Q.abandon(dq)
	ok(Q.active.is_empty() and E.carried(Q.consigned(dq).keys()[0]) < 0.01, "given up, the goods go ashore")
	# too big for the hold
	G.cargo = {"salt": float(E.hold_capacity())}
	ok(Q.why_not(dq) != "", "no room: " + Q.why_not(dq))
	G.cargo = {}
	# ---- goods wanted
	var sq: Dictionary = {}
	while sq.is_empty(): sq = Q.make("supply", "lisbon", "board")
	Q.accept(sq)
	var sg: String = sq.steps[0].goods.keys()[0]
	ok(Q.why_not_hand(sq, "lisbon") != "", "not yet: " + Q.why_not_hand(sq, "lisbon"))
	var stock_worth: int = E.quote_sell("lisbon", sg, int(sq.steps[0].goods[sg])) if E.trades("lisbon", sg) else 0
	G.cargo[sg] = float(sq.steps[0].goods[sg])
	ok(sq.pay > stock_worth, "worth more than the market gives (%d, %d)" % [sq.pay, stock_worth])
	ok(Q.hand(sq, "lisbon") and E.carried(sg) < 0.01, "brought and paid for")
	# ---- corsairs, by our guns and not by another's
	var hq: Dictionary = Q.make("hunt", "lisbon", "rumor")
	Q.accept(hq)
	var need: int = int(hq.steps[0].n)
	var fl: Dictionary = M.debug_pirates_at("fusta", Vector2(6900, -1500), 0.0, false)
	var other: Dictionary = fl.ships[0]
	M.damage_ship(other, 99999.0, "gunfire")
	ok(int(hq.at) == 0 and int(hq.steps[0].get("have", 0)) == 0, "a corsair somebody else sank does not count")
	for i in need:
		var f2: Dictionary = M.debug_pirates_at("fusta", Vector2(6900, -1500), 0.0, false)
		f2.ships[0].our_shot = Time.get_ticks_msec()
		M.damage_ship(f2.ships[0], 99999.0, "gunfire")
	ok(int(hq.at) == 1 and Q.hand(hq, "lisbon"), "%d of ours do" % need)
	# ---- a place at sea
	var rq: Dictionary = {}
	while rq.is_empty(): rq = Q.make("search", "lisbon", "rumor")
	Q.accept(rq)
	ok(Q.places().size() == 1 and Q.places()[0].radius > 0.0, "it is on the chart")
	var m = current_scene
	m.port_screen.close()
	m._on_set_sail()
	m.ship.position = Vector3(rq.steps[0].x + 100.0, 0, rq.steps[0].z)
	for i in 90: await process_frame
	ok(int(rq.at) == 1, "sailed to: " + str(said[-1]).replace("\n", " / "))
	# ---- late
	G.day += int(rq.days) + 1
	await create_timer(1.5).timeout          # (they are looked through twice a second, however many frames that is)
	ok(Q.active.is_empty() and "too late" in said[-1], "and then too late")
	# ---- a scripted quest and the one after it
	Q.D.story = {"t1": {"title": "First steps", "next": "t2", "pay": 50, "steps": [{"do": "enter", "match": {"place": "Tavern"}, "text": "Go into the tavern"}, {"do": "buy", "match": {"good": "water"}, "n": 3, "text": "Buy three of water"}, {"do": "set_sail", "match": {"sail": 1}, "text": "Raise sail"}]},
		"t2": {"title": "And then", "steps": [{"do": "dock", "text": "Come into any port"}]}}
	ok(Q.start_story("t1") and not Q.start_story("t1"), "a story quest is begun once")
	Q.note("enter", {"place": "Church"})
	var s0: int = int(Q.active[0].at)
	Q.note("enter", {"place": "Tavern"})
	Q.note("buy", {"good": "wheat", "n": 9}); Q.note("buy", {"good": "water", "n": 2})
	var s1: int = int(Q.active[0].at)
	Q.note("buy", {"good": "water", "n": 1})
	m.ship.sail = 0
	var ev := InputEventAction.new(); ev.action = "sail_up"; ev.pressed = true
	m._unhandled_input(ev)
	ok(s0 == 0 and s1 == 1 and Q.active.size() == 1 and Q.active[0].get("id") == "t2" and Q.finished.has("t1"), "its steps in their order, then the next one")
	Q.abandon(Q.active[0])
	ok(Q.active.size() == 1, "which can't be dropped")
	# ---- save
	Q.board("seville"); Q.ask("seville")
	dq = {}
	while dq.is_empty(): dq = Q.make("passage", "lisbon", "board")
	Q.accept(dq)
	var pack = JSON.parse_string(JSON.stringify(Q.save_state()))
	var was := JSON.stringify(JSON.parse_string(JSON.stringify(Q.save_state())))
	Q.new_game()
	Q.load_state(pack)
	ok(JSON.stringify(JSON.parse_string(JSON.stringify(Q.save_state()))) == was and Q.active.size() == 2, "a save brings it all back")
	ok(Q.hand(Q.active[1], Q.active[1].steps[0].port), "and it can be finished then")
	# ---- the port screen's page and the journal
	m._enter_port(W.port_by_id("seville"))
	m.port_screen._tabs.current_tab = 5
	for i in 3: await process_frame
	var find := func(node: Node, text: String) -> Button:
		for b: Button in node.find_children("*", "Button", true, false):
			if b.text.begins_with(text) and not b.disabled: return b
		return null
	var had: int = Q.active.size()
	(find.call(m.port_screen._quests, "Ask the") as Button).pressed.emit()
	await process_frame
	var take: Button = find.call(m.port_screen._quests, "Look into it")
	take.pressed.emit()
	await process_frame
	ok(Q.active.size() == had + 1, "asked and taken on in port")
	ev = InputEventAction.new(); ev.action = "journal"; ev.pressed = true
	m._unhandled_input(ev)
	await process_frame
	ok(m.journal.visible and m.journal._view.get_child_count() == Q.active.size() + 1, "J opens the journal")
	(find.call(m.journal._view, "Give up") as Button).pressed.emit()
	await process_frame
	ok(Q.active.size() == had + 1, "giving up is asked twice")
	(find.call(m.journal._view, "Give it up") as Button).pressed.emit()
	ok(Q.active.size() == had, "and then done")
	print("QUESTS: ALL OK" if bad == 0 else "QUESTS: %d FAILED" % bad)
	quit(0 if bad == 0 else 1)
