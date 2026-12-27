extends SceneTree
## Stage 1.87: the first errand, from the captain's own house to the keeper's thanks: the town (he wakes at home, the keeper is up
## and waiting, the request is made and taken), fitting out in Lisbon in any order, the corsair outside the safe waters (fight and
## flee), the market at Lagos, the letter, a save and a load, and what happens if the ship is lost on the way.
##   godot --headless -s tests/intro_test.gd
var bad := 0
var Q; var G; var W; var E; var M; var L

func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func at() -> int: return int(Q.active[0].at) if not Q.active.is_empty() else -1
func now() -> String: return String(Q.step(Q.active[0]).do) if not Q.active.is_empty() else ""

func frames(n: int) -> void:
	for i in n: await process_frame

func until(f: Callable, secs := 120.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if f.call(): return true
		await process_frame
	return false

func sea() -> Node:
	change_scene_to_file("res://scenes/main.tscn")
	await frames(2)
	await until(func(): return M.ready_done and current_scene and current_scene.get("ambush") != null and (L == null or not L.active), 240.0)
	await frames(5)
	return current_scene

func town(arrival: String) -> Node:
	G.arrival = arrival
	change_scene_to_file("res://scenes/town.tscn")
	await frames(2)
	await until(func(): return current_scene and current_scene.get("ready_to_play"), 240.0)
	await frames(3)
	return current_scene

## Ask the keeper, from in front of his counter.
func to_keeper(t: Node) -> bool:
	t.hud.hide_dialog()
	for p in t.folk.people:
		if p.role == "keeper" and p.key == "Tavern":
			var k: Node3D = p.node
			for r in [1.6, 2.0, 2.5, 3.0]:
				for i in 16:
					var q: Vector3 = k.global_position + Vector3(cos(i * TAU / 16), 0, sin(i * TAU / 16)) * float(r)
					if t.town.room_at(q).is_empty(): continue
					t.player.global_position = q + Vector3(0, 0.05, 0)
					await frames(2)
					if t._near_is_keeper and t._near.key == "Tavern": return true
	return false

func _run() -> void:
	await process_frame
	Q = root.get_node("Quests"); G = root.get_node("Game"); W = root.get_node("World"); E = root.get_node("Economy"); M = root.get_node("Merchants")
	L = root.get_node_or_null("Loading")
	var ShipC = load("res://scripts/ship.gd")
	var said: Array = []
	Q.told.connect(func(t: String): said.append(t))
	# ---- at home
	G.new_game()
	var t: Node = await town("start")
	ok(Q.active.size() == 1 and Q.active[0].id == "first_errand" and at() == 0, "a new game begins with the first errand")
	ok(not t._room.is_empty() and t._room.b.role == "Captain" and t.hud.dialog_open(), "he wakes in his own house: %s" % t.place_name(t._room.b) if not t._room.is_empty() else "he is not indoors")
	var house: Dictionary = {}
	var tavern: Dictionary = {}
	for b in t.town.plan.buildings:
		if b.role == "Captain": house = b
		if b.role == "Tavern": tavern = b
	print("      · house ", house.type, " at ", house.step, ", ", int((house.step as Vector2).distance_to(tavern.step)), " m from the tavern; furniture ", house.fit.items.map(func(i): return i[0]))
	ok(t.folk.people.all(func(p): return p.home != "Captain"), "nobody else lives there")
	ok(t.folk.keeper_present("Tavern"), "the tavern keeper is up at eight in the morning")
	t.hud.hide_dialog()
	# he can walk out by the door: the way from the bed to the tavern is open
	var map: RID = t.get_world_3d().navigation_map
	var from: Vector3 = t.player.global_position
	var path := NavigationServer3D.map_get_path(map, from, Vector3(tavern.step.x, t.town.ground_y(tavern.step), tavern.step.y), true)
	var long := 0.0
	for i in range(1, path.size()): long += path[i].distance_to(path[i - 1])
	ok(path.size() > 1 and path[-1].distance_to(Vector3(tavern.step.x, path[-1].y, tavern.step.y)) < 1.5, "from his bed to the tavern door on foot: %d m" % int(long))
	# walked: the captain himself goes along it, out of the house
	var out := false
	var k := 0
	var secs := 0.0
	while k < path.size() and secs < 40.0:
		var d: Vector3 = path[k] - t.player.global_position
		if Vector2(d.x, d.z).length() < 0.45: k += 1; continue
		t.cam_rig.yaw = atan2(-d.x, -d.z)
		t.player.auto_move = Vector2(0, -1)
		await physics_frame
		secs += 1.0 / 60.0
		if t._room.is_empty(): out = true; break
	t.player.auto_move = Vector2.ZERO
	await frames(3)
	ok(out and at() == 1, "he goes out by his door (%.1f s), and the errand goes on: %s" % [secs, Q.step(Q.active[0]).text])
	ok(t._mark.visible and Vector2(t._mark.global_position.x, t._mark.global_position.z).distance_to(tavern.step) < 1.0 and t.hud.minimap.goal != Vector2.INF, "the gold mark is over the tavern's door")
	# ---- the tavern
	ok(await to_keeper(t), "the keeper is at his counter")
	await frames(3)
	if bad > 0: print("(stopped)"); quit(); return
	ok(at() == 2, "in the tavern")
	t._interact()
	ok(t.hud.dialog_open() and t.hud._opts.size() == 3, "he has something to ask: %s…" % t.hud._d_text.text.left(60))
	t.hud.choose(2)
	ok(not t.hud.dialog_open() and at() == 2, "it can wait")
	t._interact()
	t.hud.choose(1)
	t.hud.choose(0)
	t.hud.choose(0)
	t.hud.choose(0)
	ok(at() == 3 and now() == "all" and t.hud.dialog_open(), "taken on: %s" % str(Q.active[0].at))
	t.hud.choose(0)
	ok(not t.hud.dialog_open(), "and good day")
	await frames(3)
	ok(Q.town_place() == "Ship" and t._mark.visible, "now to the ship")
	# ---- fitting out
	G.arrival = "from_town"
	var s: Node = await sea()
	var ps = s.port_screen
	ok(ps.visible and ps._errand.visible and ps._tabs.get_tab_title(1).ends_with("•") and ps._tabs.get_tab_title(2).ends_with("•") and ps._tabs.get_tab_title(3).ends_with("•"), "the list is on the port screen: %s" % ps._errand.text.replace("\n", " / "))
	ps._buy("salt", 10)
	ps._buy("wine", 4)
	ok(at() == 3 and not ps._tabs.get_tab_title(1).ends_with("•"), "the goods")
	E.player_buy("lisbon", "food", E.provision_need("food", 40.0, s.ship.crew_mix))
	E.player_buy("lisbon", "water", E.provision_need("water", 40.0, s.ship.crew_mix))
	ok(at() == 3, "provisions for the six")
	var hired := 0
	for o in ps._offers():
		var n := mini(4 - hired, int(o.left))
		if n > 0: ps._sign_on(o.type, n, int(o.price)); hired += n
	ok(hired == 4 and G.crew_mix.values().reduce(func(a, b): return a + b) == 10, "four hands to be had in Lisbon on the first day: %s" % G.crew_mix)
	ok(at() == 3 and ps._tabs.get_tab_title(2).ends_with("•"), "ten eat more than six: more provisions")
	E.player_buy("lisbon", "food", E.provision_need("food", 40.0, s.ship.crew_mix))
	E.player_buy("lisbon", "water", E.provision_need("water", 40.0, s.ship.crew_mix))
	await until(func(): return at() == 4, 3.0)
	ok(at() == 4 and now() == "sail", "all aboard: %s   (hold %d of %d)" % [Q.step(Q.active[0]).text, int(E.hold_used()), int(E.hold_capacity())])
	# ---- out of the safe waters
	ps.close(); ps.set_sail.emit()
	ok(at() == 5, "he sails")
	var ready_state: Dictionary = JSON.parse_string(JSON.stringify({"quests": Q.save_state(), "cargo": G.cargo, "crew": G.crew_mix}))
	for how in ["flee", "fight", "lost"]:
		print("  -- ", how)
		Q.load_state(ready_state.quests)
		G.cargo = ready_state.cargo.duplicate()
		s.ship.configure("barca")
		s.ship.set_crew_mix(ready_state.crew.duplicate())
		s.ship.hp = s.ship.max_hp if s.ship.get("max_hp") != null else s.ship.hp
		s.port_screen.close()
		var road: Vector2 = M.roads(W.port_by_id("lisbon"))
		var p := M.route_path("lisbon", "lagos") as PackedVector2Array
		# along the way to Lagos, as far as the edge of what is safe
		var run := 0.0
		s.ship.docked = false
		var sprung_at := -1.0
		for i in range(1, p.size()):
			var steps := int(p[i].distance_to(p[i - 1]) / 20.0) + 1
			for j in steps:
				var q: Vector2 = p[i - 1].lerp(p[i], float(j) / steps)
				s.ship.position = Vector3(q.x, 0, q.y)
				var dd := p[i] - p[i - 1]
				s.ship.heading = atan2(-dd.x, -dd.y)
				s.ambush._t = 1.0
				await process_frame
				if s.ambush._asking: sprung_at = q.distance_to(road); break
			if sprung_at > 0.0: break
		ok(sprung_at > 750.0 and sprung_at < 950.0, "she comes for him %d m from Lisbon's roads (safe to 750)" % int(sprung_at))
		if sprung_at < 0.0: continue
		var f: Dictionary = M.fleet_by_id(s.ambush.fleet_id)
		ok(paused and s.ambush.visible and f.ships.size() == 1 and int(f.ships[0].crew) == 7 and W.height_at(f.ships[0].pos.x, f.ships[0].pos.y) < -2.0, "everything waits for his answer; one barca, %d hands, hull %d of %d" % [f.ships[0].crew, f.ships[0].hp, f.ships[0].max_hp])
		if how == "flee":
			s.ambush.choose(false)
			ok(not paused and at() == 6 and "Outrun" in Q.step(Q.active[0]).text, "he runs")
			# away from her, all sail
			var clock := 0.0
			s.ship.sail = 3
			while at() == 6 and clock < 400.0:
				var foe: Vector2 = M.lead_pos(f)
				var away := Vector2(s.ship.position.x, s.ship.position.z) - foe
				var want := atan2(-away.x, -away.y)
				# (keep to the water, and off the wind's eye)
				for turn in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
					var h: float = want + float(turn)
					var ahead := Vector2(s.ship.position.x, s.ship.position.z) + Vector2(-sin(h), -cos(h)) * 180.0
					if W.height_at(ahead.x, ahead.y) < -3.0 and ShipC.sail_efficiency("square", angle_difference(W.wind_at(ahead.x, ahead.y).x, h)) > 0.3: want = h; break
				s.ship.turn_input = clampf(angle_difference(s.ship.heading, want) * 2.0, -1.0, 1.0)
				await process_frame
				clock += root.get_process_delta_time()
			ok(at() == 7, "and gets clear of her in %d s, at %d m; hull %d" % [int(clock), int(M.lead_pos(f).distance_to(Vector2(s.ship.position.x, s.ship.position.z))) if not f.is_empty() else 0, int(s.ship.hp)])
		elif how == "fight":
			s.ambush.choose(true)
			ok(not paused and at() == 6 and "Drive" in Q.step(Q.active[0]).text, "he stands")
			f.ships[0].our_shot = Time.get_ticks_msec()
			M.damage_ship(f.ships[0], 500.0, "gunfire")
			await until(func(): return at() == 7, 5.0)
			ok(at() == 7, "she sinks, and the way is clear")
		else:
			s.ambush.choose(true)
			said.clear()
			s.ship.apply_damage(s.ship.hp + 1.0)
			await until(func(): return at() == 7, 5.0)
			ok(at() == 7 and s.ship.wrecked, "he is sunk")
			s._rescue()
			await until(func(): return s.ship.docked, 15.0)
			await frames(5)
			ok(s.ship.docked and E.aboard("salt") if E.has_method("aboard") else s.ship.docked and Q.aboard("salt") == 0.0, "landed at %s without his goods" % s._current_port.name)
			ok(said.any(func(x): return "bought again" in x) and Q.active.size() == 1, "he is told how to go on")
		for fl in M.fleets.duplicate():
			if fl.id == f.get("id", -5): M.fleets.erase(fl)
	# ---- Lagos: with new goods bought after the loss
	G.cargo = {"salt": 12.0, "wine": 4.0, "food": 3.0, "water": 3.0}
	s.ship.configure("barca")
	s._enter_port(W.port_by_id("lagos"))
	ok(at() == 7 and s.port_screen._errand.visible, "at Lagos: " + s.port_screen._errand.text.replace("\n", " / "))
	ok(Q.business("lagos").is_empty() and Q.business("lagos", "Store").size() == 1, "nothing to be done about it from the ship: it is for the factor of the salt-house (tests/lagos_test.gd goes to him)")
	s.port_screen._sell("wine", 1)
	ok(Q.why_not_hand(Q.active[0], "lagos") != "" and Q.town_place() == "Ship", "short of a measure of wine: %s" % Q.why_not_hand(Q.active[0], "lagos"))
	G.cargo["wine"] = 4.0
	var before_: int = G.gold
	ok(Q.hand(Q.active[0], "lagos") and at() == 8 and Q.has_item("letter_lagos") and G.gold > before_ and int(G.cargo.get("salt", 0)) == 2, "the goods are his, paid with %d ducats, and the letter is ours: %s" % [G.gold - before_, root.get_node("Inventory").stacks])
	await frames(2)
	s.inventory.open()
	await frames(2)
	ok(s.inventory.visible and s.inventory._grid.get_child_count() >= 24, "it is among his belongings")
	s.inventory.close()
	# ---- saved and loaded
	var I = root.get_node("Inventory")
	var st = JSON.parse_string(JSON.stringify(Q.save_state()))
	var si = JSON.parse_string(JSON.stringify(I.save_state()))
	Q.new_game()
	I.new_game()
	ok(not Q.has_item("letter_lagos"), "a new game has none")
	Q.load_state(st)
	I.load_state(si)
	ok(at() == 8 and Q.has_item("letter_lagos"), "a save brings it back")
	# ---- and home
	G.port_id = "lisbon"
	G.minutes = 9.0 * 60.0
	t = await town("in_town")
	ok(t.folk.keeper_present("Tavern") and Q.active.size() == 1, "the keeper is waiting")
	ok(await to_keeper(t), "at his counter again")
	var purse: int = G.gold
	t._interact()
	ok("letter" in String(t.hud._opts[0][0]).to_lower(), "“%s”" % t.hud._opts[0][0])
	t.hud.choose(0)
	ok(Q.active.is_empty() and Q.finished.has("first_errand") and not Q.has_item("letter_lagos") and G.gold == purse + 600, "handed over, paid, and done: %s" % t.hud._d_text.text.left(50))
	ok(not Q.start_story("first_errand"), "and not to be done twice")
	await frames(3)
	ok(not t._mark.visible, "no mark any more")
	print("INTRO TEST ", "ALL OK" if bad == 0 else "PROBLEMS %d" % bad)
	quit()
