extends SceneTree
## Stage 2.65: berths, beds and nights (PORT=lagos,...): the crew aboard don't stand in one another, small ships lie at a pier or a lowered quay, an inn has a keeper for
## the day and one for the night who live under its roof, a bed is rented and walked to, and at any hour somebody is about.
var bad := 0
func ok(yes: bool, what: String, more: Variant = "") -> void:
	if not yes: bad += 1
	print("%s  %s  --  %s" % ["ok  " if yes else "FAIL", what, str(more).left(260)])


func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	var G := root.get_node("Game")
	for pid in (OS.get_environment("PORT") if OS.has_environment("PORT") else "lagos,lisbon").split(","):
		G.arrival = "in_town"; G.port_id = pid; G.minutes = 1200.0; G.ship_type = "barca"; G.gold = 5000; G.crew_mix = {}; G.lodging = {}
		change_scene_to_file("res://scenes/town.tscn")
		await process_frame
		await process_frame
		var s: Node = current_scene
		while not s.ready_to_play: await process_frame
		var F: Node = s.folk
		print("---- ", pid, "  ", F.people.size(), " people")
		# the ship
		var plan = s.town.plan
		if not plan.quay.is_empty(): ok(not plan.piers.is_empty() or not plan.dips.is_empty(), "a pier, or a part of its quay lowered", [plan.piers.size(), plan.dips.size()])
		var crew: Array = F.people.filter(func(p: Dictionary) -> bool: return p.role == "crew")
		var close := {}
		var been := {}
		s.player.global_position = s.town.ship_at.spawn
		for k in 40:
			for i in 60: await process_frame
			for a: Dictionary in crew:
				been.get_or_add(a.id, []).append(a.node.global_position)
				for b: Dictionary in crew:
					if int(b.id) > int(a.id) and a.node.global_position.distance_to(b.node.global_position) < 0.35: close[[a.id, b.id]] = int(close.get([a.id, b.id], 0)) + 1
		ok(close.values().all(func(n: int) -> bool: return n < 5), "nobody of the crew stands in another", close)
		ok(crew.is_empty() or been.values().any(func(w: Array) -> bool: return w.any(func(v: Vector3) -> bool: return v.distance_to(w[0]) > 0.5)), "and they get about", crew.size())
		# who keeps the house
		var kept: Array = F.people.filter(func(q: Dictionary) -> bool: return q.role == "keeper" and q.key in ["Inn", "Tavern"])
		for home: String in F.homes:
			if not F.homes[home].role in ["Inn", "Tavern"]: continue
			var two: Array = kept.filter(func(q: Dictionary) -> bool: return q.home == home)
			ok(two.size() == 2 and two[0].shift != two[1].shift, home + ": one by day, one by night, and both live there", two.map(func(q: Dictionary) -> String: return q.name + " " + str(q.shift)))
			ok(not (F.homes[home].guest as Array).is_empty(), "    and a bed for a guest")
		# every hour of the day
		var fewest := 9999
		var at_ := 0
		for h in 24:
			var n: int = F.people.filter(func(q: Dictionary) -> bool: return q.role != "crew" and not F._activity(q, h * 60.0 + 20.0) in ["sleep", "home"]).size()
			if n < fewest: fewest = n; at_ = h
		ok(fewest >= (3 if F.people.size() > 60 else 1), "there is always somebody up", "%d at %d o'clock" % [fewest, at_])
		# a night there
		for q: Dictionary in kept:
			if q.act != "work": continue
			var gold: int = G.gold
			ok(s._rented.is_empty(), "no bed is his yet")
			s._rent(q, 6)
			ok(not s._rented.is_empty() and G.gold == gold - 6, "a bed rented", G.gold)
			if s._rented.is_empty(): break
			s.player.global_position = s._rented.pos + Vector3(0.6, 0.1, 0.6)
			s.hud.hide_dialog()
			for i in 20: await process_frame
			ok(s._at_bed, "he stands by it", s._near.get("title", ""))
			s._sleep(0, s._rented.role)
			for i in 400: await process_frame
			ok(G.minutes < 1200.0 and s._rented.is_empty(), "slept, and up in the morning", G.clock_text())
			for k: Dictionary in kept:
				if k.act == "work": ok((k.node.global_position as Vector3).distance_to(k.target.pos) < 1.5, "    %s (%s) is at his post" % [k.title, k.shift], (k.node.global_position as Vector3).distance_to(k.target.pos))
			break
	print("TOWN NIGHTS: ", "ALL OK" if bad == 0 else "%d BAD" % bad)
	quit(1 if bad else 0)
