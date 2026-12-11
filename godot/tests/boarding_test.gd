extends SceneTree
## Stage 1.31: boarding in the sea scene, start to finish (sped up 8x).
##  1. The player (a nau with 60 veterans) lies alongside a hostile coastal trader and boards her: the trader must
##     be taken, join the player's fleet with a prize crew, and then crew and cargo move between the ships, the
##     flag shifts to the prize and back, and the fleet survives a save round trip.
##  2. A corsair fusta lies alongside the player's barca (6 novices) and boards her; when the player is losing the
##     deck she strikes her colours: the corsairs must strip the hold and take half the purse.
##  3. The boarding checks: too far, too fast, across a stern.
##   godot --headless -s tests/boarding_test.gd
func _initialize() -> void:
	await process_frame
	var G = root.get_node("Game")
	var W = root.get_node("World")
	var M = root.get_node("Merchants")
	var F = root.get_node("Fleet")
	var CT = load("res://scripts/crew_types.gd")
	G.arrival = "from_town"
	G.port_id = "lisbon"
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10: await process_frame
	var m = current_scene
	var B = m.boarding
	var sea := Vector2(6200.0, -1500.0)          # open water off the Tagus
	# --- 1. the player boards
	m.port_screen._select("nau")
	var s = m.ship
	s.set_crew_mix({"veteran": 60})
	m.port_screen.close()
	m._on_set_sail()
	s.position = Vector3(sea.x, 0.0, sea.y)
	s.heading = 0.0
	s.speed = 0.0
	s.sail = 0
	var f: Dictionary = M.debug_fleet_from("lisbon", "coastal", 1, true)
	var t: Dictionary = f.ships[0]
	f.cargo = {"wine": 12.0, "salt": 8.0}
	t.heading = 0.0
	t.speed = 0.0
	t.pos = sea + Vector2(float(s.beam) * 0.5 + float(t.B) * 0.5 + 3.0, 0.0)
	f.foes["player"] = 999.0
	t.held = true                                 # (keep her still until the boarding takes over)
	for i in 30: await process_frame
	t.erase("held")
	t.speed = 0.0
	var gold0: int = G.gold
	print("BOARD check alongside: '%s'  prompt: %s" % [B.check(B._geo_player(), B._geo_npc(t)), B.prompt()])
	var why: String = B.try_board()
	print("BOARD try_board -> '%s' active %s" % [why, B.active])
	Engine.time_scale = 8.0
	var waited := 0.0
	while B.active and waited < 30.0:
		await process_frame
		waited += 1.0 / 60.0
	Engine.time_scale = 1.0
	print("BOARD 1: outcome %s, sim losses ours %d theirs %d, fleet %d ship(s), gold +%d, log %s" % [B.outcome, B.sim.a_lost, B.sim.d_lost, F.ships.size(), G.gold - gold0, B.log_counts])
	if F.ships.size() > 0:
		var p: Dictionary = F.ships[0]
		print("BOARD prize: %s crew %s cargo %s hp %.0f/%.0f; flagship crew now %d" % [p.type, p.mix, p.cargo, p.hp, p.max_hp, s.crew_count])
		print("BOARD in Merchants fleet role %s: %s" % [F.escort().get("role", "-"), (F.escort().get("ships", []) as Array).has(p)])
		var moved: int = F.transfer_crew(-1, 0, 5)
		G.cargo["food"] = float(G.cargo.get("food", 0.0)) + 6.0
		var mc: float = F.transfer_cargo(-1, 0, "food", 4.0)
		var back: float = F.transfer_cargo(0, -1, "wine", 3.0)
		print("BOARD transfers: crew %d -> prize (now %d), food %.0f -> prize, wine %.0f -> flagship (hold %s)" % [moved, CT.count(p.mix), mc, back, G.cargo])
		var before_type: String = s.type_id
		print("BOARD take command: %s; flagship %s -> %s, fleet now %s" % [F.take_command(0), before_type, s.type_id, F.ships.map(func(x): return x.type)])
		print("BOARD take back: %s; flagship %s" % [F.take_command(0), s.type_id])
		var saved: Array = F.save_state()
		F.load_state(saved)
		print("BOARD save round trip: %d ship(s) %s" % [F.ships.size(), F.ships.map(func(x): return [x.type, CT.count(x.mix), x.cargo.size()])])
		# a few seconds' sailing: the prize follows
		s.sail = 3
		W.wind_base = s.heading                   # wind from astern (a fair test of keeping station)
		Engine.time_scale = 4.0
		for k in 6:
			for i in 300: await process_frame
			var ep: Vector2 = F.ships[0].pos
			var me2 := Vector2(s.position.x, s.position.z)
			var fwd2 := Vector2(-sin(s.heading), -cos(s.heading))
			print("BOARD prize following: %.0f m from the flagship (%.0f m astern), her speed %.1f kn, ours %.1f kn, state %s" % [ep.distance_to(me2), -(ep - me2).dot(fwd2), F.ships[0].speed * 0.5, s.speed * 0.5, F.ships[0].state])
		Engine.time_scale = 1.0
	# --- 2. corsairs board the player
	F.new_game()
	m.port_screen.open(W.port_by_id("lisbon"), s.type_id)
	m.port_screen._select("barca")
	s.set_crew_mix({"novice": 6})
	m.port_screen.close()
	m._on_set_sail()
	s.position = Vector3(sea.x + 400.0, 0.0, sea.y)
	s.heading = 0.0
	s.speed = 0.0
	s.sail = 0
	G.cargo["wine"] = 5.0
	G.gold = 2000
	var pf: Dictionary = M.debug_pirates_at("fusta", Vector2(sea.x + 400.0 + 10.0, sea.y), 0.0, true)
	var ps: Dictionary = pf.ships[0]
	ps.pos = Vector2(s.position.x, s.position.z) + Vector2(float(s.beam) * 0.5 + float(ps.B) * 0.5 + 2.5, 0.0)
	ps.heading = 0.0
	ps.speed = 0.0
	pf.mode = "fight"
	pf.target = "player"
	print("BOARD 2: pirates %s, crew %d (%s)" % [M.short_name(pf), CT.count(ps.mix), ps.mix])
	Engine.time_scale = 8.0
	waited = 0.0
	var chose := false
	while waited < 40.0:
		await process_frame
		waited += 1.0 / 60.0
		if B.active and B.phase == "choice" and not chose:
			chose = true
			print("BOARD 2: losing the deck: can cut loose %s (%.0f%%); striking our colours" % [B.sim.can_break(), B.sim.break_chance() * 100.0])
			B._choose("surrender")
		if not B.active and B.log_counts.get("started", 0) >= 2 and B.outcome != "":
			break
		ps.speed = 0.0
	Engine.time_scale = 1.0
	print("BOARD 2: outcome %s, our losses %d, theirs %d; gold %d (was 2000), cargo %s, crew left %d" % [B.outcome, B.sim.d_lost, B.sim.a_lost, G.gold, G.cargo, s.crew_count])
	# --- 3. the checks
	var a := {"pos": Vector2(0, 0), "heading": 0.0, "L": 20.0, "B": 6.0, "speed": 0.0}
	var b := {"pos": Vector2(9.0, 0), "heading": 0.0, "L": 20.0, "B": 6.0, "speed": 0.0}
	var far := {"pos": Vector2(20.0, 0), "heading": 0.0, "L": 20.0, "B": 6.0, "speed": 0.0}
	var fast := {"pos": Vector2(9.0, 0), "heading": 0.0, "L": 20.0, "B": 6.0, "speed": 12.0}
	var astern := {"pos": Vector2(0, 26.0), "heading": 0.0, "L": 20.0, "B": 6.0, "speed": 0.0}      # (heading 0 = bow toward -z)
	var bow_on := {"pos": Vector2(0, -26.0), "heading": PI, "L": 20.0, "B": 6.0, "speed": 0.0}
	var t_bone := {"pos": Vector2(13.5, 0), "heading": PI * 0.5, "L": 20.0, "B": 6.0, "speed": 0.0}
	print("BOARD checks: side by side '%s', far '%s', fast '%s', on her stern '%s', bow to bow '%s', bow into her side '%s'" % [B.check(a, b),
		B.check(a, far), B.check(a, fast), B.check(a, astern), B.check(a, bow_on), B.check(t_bone, a)])
	quit()
