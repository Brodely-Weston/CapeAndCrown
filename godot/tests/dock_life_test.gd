extends SceneTree
## Stage 2.62: the ships at a town's quay: a plank to each that can have one, stevedores up and down it with their loads, townspeople aboard for a while, and the captain's own hands at their ease.
##   PORT=lisbon SHIP=nau godot --headless --path godot --fixed-fps 30 -s tests/dock_life_test.gd

var bad := 0


func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var port := OS.get_environment("PORT") if OS.has_environment("PORT") else "lisbon"
	G.arrival = "in_town"
	G.port_id = port
	G.minutes = 600.0
	G.time_scale = 0.0
	if OS.has_environment("SHIP"): G.ship_type = OS.get_environment("SHIP")
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame
	await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	var L: Node3D = s.life
	var F: Node3D = s.folk
	print("      %s: %d ships, %d with a plank: %s" % [port, s.ships.size(), L.decks.size(), L.decks.map(func(d: Dictionary) -> String: return "%s%s %.1f m, up %.1f, %d for loads, %d idle" % [d.type, " (his)" if d.own else "", d.foot.distance_to(d.head), d.head.y - d.foot.y, d.berths.size(), d.idle.size() + d.looks.size()])])
	ok("the captain's ship has a plank to the quay", L.decks.any(func(d: Dictionary) -> bool: return d.own))
	var steep: Array = L.decks.filter(func(d: Dictionary) -> bool: return absf(d.head.y - d.low.y) > Vector2(d.head.x - d.low.x, d.head.z - d.low.z).length() * 0.9)
	ok("none is as steep as a ladder", steep.is_empty(), str(steep.map(func(d: Dictionary) -> String: return d.type)))
	# ---- a place with room about it, and a way to it over clear deck
	var lost: Array = []
	for d: Dictionary in L.decks:
		for v: Dictionary in d.looks + d.idle + d.berths.map(func(b: Dictionary) -> Dictionary: return b.place) + d.ring.get("spots", []):
			var way: PackedVector3Array = L.on(d.k, v.pos)
			if way.size() < 3 or way[-1].distance_to(v.pos) > 0.05: lost.append([d.type, v.pos])
			for i in range(4, way.size()):
				if way[i].distance_to(way[i - 1]) > 1.2: lost.append([d.type, "a leap of %.1f" % way[i].distance_to(way[i - 1])]); break
	ok("every place aboard can be come to", lost.is_empty(), str(lost.slice(0, 4)))
	s.player.set_physics_process(false)
	s.player.global_position = L.decks[-1].wait + Vector3(L.decks[-1].out.x, 0.1, L.decks[-1].out.y) * 8.0
	var roles := {}
	var crossed := {}
	var wet := 0
	var met := 0
	var was_y := {}
	var jumps := 0
	for i in 30 * int(OS.get_environment("SECS") if OS.has_environment("SECS") else "150"):
		await physics_frame
		for p: Dictionary in F.people:
			if int(p.deck) < 0: was_y.erase(p.id); continue
			roles[p.role] = roles.get(p.role, {})
			roles[p.role][p.id] = true
			var at: Vector3 = p.node.global_position
			if at.y < -0.1: wet += 1
			if was_y.has(p.id) and at.distance_to(was_y[p.id]) > 0.6: jumps += 1
			was_y[p.id] = at
		if i % 10 == 0:
			for d: Dictionary in L.decks:
				var up := 0
				var down := 0
				for p: Dictionary in F.people:
					if L.on_plank(d, p, true) and int(p.deck) == int(d.k): up += 1; crossed[p.id] = true
					if L.on_plank(d, p, false) and int(p.deck) == int(d.k) and p.get("let", false): down += 1; crossed[p.id] = true
				if up > 0 and down > 0: met += 1
	print("      aboard: %s; over the planks: %d; loads set down %d, aboard now %d; given up finding a way %d" % [roles.keys().map(func(r: String) -> String: return "%s %d" % [r, roles[r].size()]), crossed.size(), F.hauled, F.berths.filter(func(b: Dictionary) -> bool: return b.has("deck") and not b.load.is_empty()).size(), F.teleports])
	ok("his own hands are aboard", roles.has("crew") or L.hands() == 0)
	ok("stevedores go aboard", roles.has("dock") or not L.decks.any(func(d: Dictionary) -> bool: return not d.berths.is_empty()) or not F.people.any(func(p: Dictionary) -> bool: return p.role == "dock"))
	ok("nobody walks on the water, and nobody is all at once elsewhere", wet == 0 and jumps == 0, "%d, %d" % [wet, jumps])
	ok("nobody goes through another on a plank", met == 0, str(met))
	print("DOCK_LIFE %s: %d failed" % [port, bad])
	quit(1 if bad > 0 else 0)
