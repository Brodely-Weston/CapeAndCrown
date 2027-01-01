extends SceneTree
## Stage 2.71, 2.73: the towns of Southeast and East Asia and of the Americas (Stages 2.74 and 2.75) (PORT=malacca,pegu,kyoto...): who keeps what, whose house of prayer it is, how they sit, what they are called and what they say.
var bad := 0
func ok(yes: bool, what: String, more: Variant = "") -> void:
	if not yes: bad += 1
	print("%s  %s  --  %s" % ["ok  " if yes else "FAIL", what, str(more).left(260)])


func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	var G := root.get_node("Game")
	var ports := (OS.get_environment("PORT") if OS.has_environment("PORT") else "pegu,ayutthaya,thanglong,panduranga,malacca,palembang,demak,gelgel,cebu,ternate,singapura,nanjing,quanzhou,hanseong,jeju,kyoto,sakai,obama,naha,ishikari,cempoala,tehuantepec,campeche,zama,yaguana,waitukubuli,gaira,maracaibo,kirimure,jocay,pachacamac,chanchan,copiapo,ainil,ushuaia").split(",")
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
		var B: Array = s.town.plan.buildings
		var of := func(role: String) -> Array: return B.filter(func(b: Dictionary) -> bool: return b.role == role)
		var keepers: Array = P.filter(func(p: Dictionary) -> bool: return p.role == "keeper" and p.key in ["Church", "Chapel"])
		var open_air: bool = B.any(func(b: Dictionary) -> bool: return b.role in ["Altar", "Rewe"]) or pid in ["hanuabada", "kiriwina", "hienghene"]          # (Stage 2.77: a marae, an ahu, poles: no roof over them)
		ok(open_air or pid in ["sao_bras", "ishikari", "copiapo"] or P.size() < 60 or not (of.call("Church") as Array).is_empty(), "a great house of prayer", (of.call("Church") as Array).map(func(b: Dictionary) -> String: return b.type))
		ok((open_air or pid in ["sao_bras", "ishikari", "copiapo"] or P.size() < 60 or not keepers.is_empty()) and keepers.all(func(p: Dictionary) -> bool: return p.title in ["Taoist Priest", "Master of Rites", "Buddhist Monk", "Shrine Priest", "Zen Abbot", "Zen Monk", "Keeper of the Rites", "Imam", "Fandiyaru", "Muezzin", "Keeper of the Shrine", "Friar", "Chaplain", "Nambudiri", "Temple Priest", "Brahmin", "Priest", "Bhikkhu", "Abbot", "Jain Priest", "Pujari", "Monk", "Priest of the Tower", "Babaylan"] and p.sex == "M" or folk._census("region", "") in folk.NEW_WORLD and p.sex == "M" and p.title != ""), "kept by its own priests", keepers.map(func(p: Dictionary) -> String: return p.title + " " + p.name))
		print("      faith ", folk.faith(), "  ", (of.call("Chapel") as Array).map(func(b: Dictionary) -> String: return b.type))
		var seats := {"prayer": 0, "floor": 0, "": 0, "others": 0}
		for b: Dictionary in B:
			for v: Dictionary in b.fit.seats:
				if b.meta.type == "church": seats.others += 1
				else: seats[v.get("how", "")] += 1
		if folk.walk.plan.layout.kit.get("floor", false): ok(seats.floor > (3 if pid == "sao_bras" else 10) and seats[""] == 0, "they sit on mats, and nowhere on benches indoors", seats)
		else: ok(seats[""] > 20, "they sit on chairs at tables", seats)
		var praying: Array = P.filter(func(p: Dictionary) -> bool: return p.act == "church" and String(p.seat).begins_with("Church_Patron"))
		ok(open_air or P.size() < 60 or pid in ["ishikari", "copiapo"] or praying.size() >= 1, "at noon some are at prayer", praying.size())
		var odd: Array = P.filter(func(p: Dictionary) -> bool: return p.role == "keeper" and p.sex == "W" and p.key in ["Shipyard", "Foundry", "Guild", "Church", "Chapel"])
		ok(odd.is_empty(), "shipyards and temples are kept by men", odd.map(func(p: Dictionary) -> String: return p.title))
		var L := {}
		for p: Dictionary in P: L[(p.look as Dictionary).region] = int(L.get((p.look as Dictionary).region, 0)) + 1
		var own: String = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_layouts.json"))[pid].folk.region
		ok(float(L.get(own, 0)) / P.size() > 0.5, "dressed as people are here", L)
		var ours: Array = folk.FIRST + folk.FIRST_F
		var called: Array = P.filter(func(p: Dictionary) -> bool: return String(p.name).get_slice(" ", 0) in ours and (p.look as Dictionary).region != "iberia" and p.role != "crew" and (p.look as Dictionary).region != "guinea")
		ok(pid == "mpinda" or called.is_empty(), "nobody is called João", called.slice(0, 4).map(func(p: Dictionary) -> String: return p.name))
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
		var over: Array = B.filter(func(b: Dictionary) -> bool: return b.get("afloat", false))
		var lower: Array = over.filter(func(b: Dictionary) -> bool: return b.y < 1.5)
		if pid in ["palembang", "brunei", "sulu"]: ok(over.size() > 12 and lower.is_empty(), "houses stand over the water, level with their walks", over.size())
		var guards: Array = P.filter(func(p: Dictionary) -> bool: return p.role == "guard" and (p.look as Dictionary).wear.has("body") and (p.look as Dictionary).wear.body.id in ["doublet", "pelote"])
		ok(guards.is_empty(), "no guard in a doublet", guards.size())
		# water, and a bed for everybody
		ok((s.town.folk_data.handy.get("well", []) as Array).size() > 0 or String(s.town.plan.layout.spec.size) == "village", "somewhere to draw water", (s.town.folk_data.handy.get("well", []) as Array).size())
		ok(P.filter(func(p: Dictionary) -> bool: return p.bed.is_empty() and p.role != "crew").is_empty(), "everybody has a bed")
		var up := {}
		for b: Dictionary in B: for it: Array in b.fit.items: up[String(it[0]).get_slice(":", 2) if String(it[0]).begins_with("t:") else String(it[0])] = 1
		print("      kinds of things in the houses: ", up.size(), "  Lisbon's own: ", up.keys().filter(func(k: String) -> bool: return load("res://scripts/town_plan.gd").meta().furniture.has(k)))
	print("WINDS ", "PASS" if bad == 0 else "FAILED %d" % bad)
	quit(bad)
