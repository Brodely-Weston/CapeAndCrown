extends SceneTree
## Stage 2.64: the towns of Islam (PORT=jeddah,kaffa...): who keeps what, who prays where, how they sit, what they are called and what they say.
var bad := 0
func ok(yes: bool, what: String, more: Variant = "") -> void:
	if not yes: bad += 1
	print("%s  %s  --  %s" % ["ok  " if yes else "FAIL", what, str(more).left(260)])


func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	var G := root.get_node("Game")
	var ports := (OS.get_environment("PORT") if OS.has_environment("PORT") else "jeddah,kaffa,bona").split(",")
	for pid in ports:
		G.arrival = "in_town"; G.port_id = pid; G.minutes = 737.0; G.time_scale = 0.0
		change_scene_to_file("res://scenes/town.tscn")
		await process_frame
		await process_frame
		var s: Node = current_scene
		while not s.ready_to_play: await process_frame
		for i in 60: await physics_frame
		var folk: Node = s.folk
		var P: Array = folk.people
		print("---- ", pid, "  ", P.size(), " people")
		ok(folk.muslim(), "its people pray toward Mecca")
		var B: Array = s.town.plan.buildings
		var of := func(role: String) -> Array: return B.filter(func(b: Dictionary) -> bool: return b.role == role)
		ok((of.call("Church") as Array).size() >= 1 and (of.call("Church") as Array).all(func(b: Dictionary) -> bool: return b.meta.type == "mosque"), "a Friday mosque", (of.call("Church") as Array).map(func(b: Dictionary) -> String: return "%s %s" % [b.key, s.about(b.key, b.role).name]))
		var imam: Array = P.filter(func(p: Dictionary) -> bool: return p.role == "keeper" and p.key == "Church")
		ok(not imam.is_empty() and imam.all(func(p: Dictionary) -> bool: return p.title == "Imam" and p.sex == "M"), "kept by an imam", imam.map(func(p: Dictionary) -> String: return p.name))
		var seats := {"prayer": 0, "floor": 0, "": 0, "others": 0}
		for b: Dictionary in B:
			for v: Dictionary in b.fit.seats:
				if b.meta.type == "church": seats.others += 1
				else: seats[v.get("how", "")] += 1
		ok(seats.prayer > 10 and seats.floor > 10 and seats[""] == 0, "they sit on carpets, and nowhere on benches indoors", seats)
		var praying: Array = P.filter(func(p: Dictionary) -> bool: return p.act == "church" and String(p.seat).begins_with("Church_Patron"))
		ok(praying.size() >= 3, "at noon some are at prayer", praying.size())
		ok(praying.all(func(p: Dictionary) -> bool: return folk.places[p.seat].get("others", false) != ((p.look as Dictionary).region in folk.FAITHFUL)), "each in a house of his own faith")
		if seats.others > 0: print("      in the church: ", praying.filter(func(p: Dictionary) -> bool: return folk.places[p.seat].get("others", false)).size())
		var shops: Array = P.filter(func(p: Dictionary) -> bool: return p.role == "keeper" and p.sex == "W")
		ok(shops.is_empty(), "no European landladies", shops.map(func(p: Dictionary) -> String: return p.title))
		var L := {}
		for p: Dictionary in P: L[(p.look as Dictionary).region] = int(L.get((p.look as Dictionary).region, 0)) + 1
		var own: String = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_layouts.json"))[pid].folk.region
		ok(float(L.get(own, 0)) / P.size() > 0.5, "dressed as people are here", L)
		var ours: Array = folk.FIRST + folk.FIRST_F
		var called: Array = P.filter(func(p: Dictionary) -> bool: return String(p.name).get_slice(" ", 0) in ours and (p.look as Dictionary).region != "iberia" and p.role != "crew" and (p.look as Dictionary).region != "guinea")
		ok(called.is_empty(), "nobody is called João", called.slice(0, 4).map(func(p: Dictionary) -> String: return p.name))
		# what they say, whatever they are about
		var said := {}
		for p: Dictionary in P:
			if p.role == "crew": continue
			var was: String = p.act
			for act: String in ["home", "shop", "gather", "church", "tavern", "work", "play"]:
				if act == "play" and p.role != "child": continue
				if act == "work" and p.role in ["shopper", "child"] or p.role == "keeper" and act == "work": continue
				if p.role == "child" and not act in ["play", "home"]: continue
				p.act = act
				for h: float in [500.0, 1200.0]: said[folk.line(p, h)] = [p.title, act]
			p.act = was
		var wrong: Array = said.keys().filter(func(t: String) -> bool: return ["Bom dia", "Boa noite", "Mass ", "candle", "Lisbon", "Alentejo", "Casa da", "Ribatejo", "Algarve", "Christmas", "%w", "the Sé"].any(func(w: String) -> bool: return t.contains(w)) or t == "" or t == "Good day, Captain.")
		ok(wrong.is_empty(), "nothing said that belongs to Lisbon", wrong.slice(0, 4).map(func(t: String) -> String: return "%s %s" % [said[t], t.left(70)]))
		print("      e.g. ", (said.keys() as Array).slice(3, 7))
		var keep: Array = ["Tavern", "Market", "Inn", "Guild", "Bank", "Apothecary", "Council", "Outfitter", "Shipyard", "Hospital"].filter(func(k: String) -> bool: return folk.keeper_places.has(k))
		var names: Array = keep.map(func(k: String) -> String: return "%s: %s (%s)" % [k, s.about(k, k).name, s.about(k, k).keeper])
		print("      ", names)
		# water, and a bed for everybody
		ok((s.town.folk_data.handy.get("well", []) as Array).size() > 0 or String(s.town.plan.layout.spec.size) == "village", "somewhere to draw water", (s.town.folk_data.handy.get("well", []) as Array).size())
		ok(P.filter(func(p: Dictionary) -> bool: return p.bed.is_empty() and p.role != "crew").is_empty(), "everybody has a bed")
		var up := {}
		for b: Dictionary in B: for it: Array in b.fit.items: up[String(it[0]).get_slice(":", 2) if String(it[0]).begins_with("t:") else String(it[0])] = 1
		print("      kinds of things in the houses: ", up.size(), "  Lisbon's own: ", up.keys().filter(func(k: String) -> bool: return load("res://scripts/town_plan.gd").meta().furniture.has(k)))
	print("ISLAM ", "PASS" if bad == 0 else "FAILED %d" % bad)
	quit(bad)
