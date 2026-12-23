extends SceneTree
## Stage 1.90: what the second playtest asked for. Tunes and other sounds take turns, and no two tunes sound together; a harbour is not
## heard far out; no sound is heard again too soon; volumes begin at 40%; wages mount up and are paid in port, a debt leads to mutiny and
## slaves are owed nothing; docking no longer mends a hull and the shipwright's price is fair; a ship going down is not "fleeing"; ships
## can be picked out with a click; and each has a mark of its own on the small chart.
##   godot --headless --fixed-fps 60 -s tests/playtest2_test.gd
var bad := 0
func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var G = root.get_node("Game"); var W = root.get_node("World"); var E = root.get_node("Economy"); var M = root.get_node("Merchants"); var Mu = root.get_node("Music"); var S = root.get_node("Settings"); var L = root.get_node("Loading"); var C = root.get_node("Captain")
	# ---- volumes
	var file: String = S.PATH
	var had: String = FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""
	var cf := ConfigFile.new()
	cf.set_value("settings", "master", 0.8); cf.set_value("settings", "music", 0.7); cf.set_value("settings", "fps_cap", 60)
	cf.save(file)
	S.load_settings()
	ok(["master", "music", "sfx", "ambience"].all(func(k): return is_equal_approx(S.data[k], 0.4)) and S.data.fps_cap == 60, "every volume at 40%, the rest of an old file kept")
	S.set_value("music", 0.9)
	S.load_settings()
	ok(is_equal_approx(S.data.music, 0.9), "and once changed it stays")
	S.set_value("music", 0.4)
	if had == "": DirAccess.remove_absolute(file)
	else:
		var fa := FileAccess.open(file, FileAccess.WRITE); fa.store_string(had); fa.close()
	# ---- the sea
	G.new_game()
	G.arrival = "from_town"
	change_scene_to_file("res://scenes/main.tscn")
	for i in 5: await process_frame
	while not M.ready_done or L.active: await process_frame
	var m = current_scene
	for i in 5: await process_frame
	var sh = m.ship
	# ---- the shipwright
	ok(E.repair_cost("barca", 62.0) == 870 and E.repair_cost("barca", 31.0) == 435, "a barca, price 2900: half her hull %d ducats, all of it %d" % [E.repair_cost("barca", 31.0), E.repair_cost("barca", 62.0)])
	var dear: Array = []
	for t in W.ships:
		var st: Dictionary = W.ships[t]
		if E.repair_cost(t, float(st.hull_hp) * 0.99) > maxf(400.0, float(st.price)) * 0.3 + 1.0: dear.append(t)
	ok(dear.is_empty(), "never more than 30%% of her price; a galleon from a wreck %d of %d" % [E.repair_cost("galleon", 9999.0), W.ships.galleon.price])
	sh.docked = false
	sh.apply_damage(30.0)
	G.gold = 5000
	m._enter_port(W.port_by_id("lisbon"))
	ok(is_equal_approx(sh.hp, 32.0), "she docks as she is: %d of %d" % [sh.hp, sh.max_hp])
	var ps = m.port_screen
	ps._tabs.current_tab = 0
	ps._refresh()
	var texts: Array = ps._yard.get_children().map(func(c): return c.text)
	ok(texts.size() == 2 and "421" in texts[1], "at the harbour: %s" % [texts])
	G.gold = 100
	ps._refresh()
	ps._mend(100)
	ok(G.gold == 0 and sh.hp > 38.0 and sh.hp < 40.0, "a hundred ducats' worth: %.1f" % sh.hp)
	G.gold = 5000
	ps._mend(E.repair_cost("barca", sh.max_hp - sh.hp))
	ok(is_equal_approx(sh.hp, sh.max_hp) and G.gold < 5000, "and the rest: %d ducats left" % G.gold)
	# ---- wages
	sh.set_crew_mix({"novice": 6, "slave": 5, "experienced": 2})
	ok(E.daily_wages({"slave": 50}) == 0 and E.daily_wages() == 10, "slaves draw nothing: six novices, two old hands and five slaves cost %d a day" % E.daily_wages())
	G.gold = 1000; G.arrears = 0.0
	G.pass_time(1440.0 * 7)
	ok(G.gold == 1000 and int(G.arrears) == 70, "a week out: the purse is untouched and %d is due" % int(G.arrears))
	m._enter_port(W.port_by_id("sines"))
	ok(G.gold == 930 and G.arrears == 0.0 and G.unpaid == 0.0, "in port they are paid: %d" % G.gold)
	G.gold = 20
	G.pass_time(1440.0 * 10)
	m._enter_port(W.port_by_id("lisbon"))
	ok(G.gold == 0 and G.arrears > 0.0 and G.unpaid > 0.0 and G.unpaid_since == G.day and sh.crew_mix.get("slave", 0) == 5 and sh.crew_count < 13, "a hundred due and twenty in the purse: he owes %d, and %d hands are left %s" % [int(G.arrears), sh.crew_count, sh.crew_mix])
	# ---- mutiny
	var mu = m.mutiny
	var odds: Array = []
	for d in 12:
		G.day = G.unpaid_since + d
		odds.append(snappedf(mu.chance(), 0.01))
	ok(odds[4] == 0.0 and odds[5] > 0.0 and odds[11] < 0.71, "the chance of it by the day: %s" % [odds])
	var mix: Dictionary = sh.crew_mix.duplicate()
	sh.crew_mix = {"slave": 20, "novice": 1}
	ok(mu.chance() == 0.0, "slaves alone don't mutiny for wages")
	sh.crew_mix = mix
	sh.docked = false; ps.close()
	G.day = G.unpaid_since + 6
	mu.rise()
	ok(paused and mu.visible and mu._buttons[0].disabled, "they come aft: %s" % mu._text.text.right(90))
	var owed: float = G.arrears
	mu.answer(0)
	ok(mu._asking, "he can't pay with what he hasn't got")
	mu.answer(1)
	ok(not paused and G.arrears == ceilf(owed * 1.5) and G.promised and mu.chance() == 0.0, "a promise: %d now" % int(G.arrears))
	G.day += 6
	mu.rise()
	ok(mu._buttons[1].disabled, "not twice")
	G.gold = 5000
	mu._asking = false; mu.visible = false; paused = false
	var before: int = sh.crew_count
	mu._held()
	ok(sh.crew_count < before and G.arrears > 0.0 and E.paid_hands(sh.crew_mix) >= 1, "faced down: %d fewer, %d still owed" % [before - sh.crew_count, int(G.arrears)])
	mu.rise()
	mu.answer(0)
	ok(G.arrears == 0.0 and G.unpaid == 0.0 and mu.chance() == 0.0, "paid, and all is well")
	# ---- another ship
	var here := Vector2(sh.position.x, sh.position.z)
	M.fleets = M.fleets.filter(func(f): return (M.lead_pos(f) as Vector2).distance_to(here) > 3000.0)
	var f: Dictionary = {}
	while f.is_empty(): f = M.debug_pirates_at("skiff", here + Vector2(-120, 30), 0.0)
	for i in 3: await process_frame
	var ins = m.inspect
	ins.next()
	ok(ins.visible and is_same(ins._ref, f.ships[0]) and "chase" in ins._word.text.to_lower() or "attack" in ins._word.text.to_lower(), "looked at: %s / %s / %s" % [ins._title.text, ins._who.text, ins._word.text])
	for i in 2: await process_frame
	ok(ins._reds.filter(func(r): return r.visible).size() == 0, "the one looked at has the gold mark, not the red")
	ins.close()
	for i in 2: await process_frame
	ok(ins._reds.filter(func(r): return r.visible).size() == 1, "whoever is after us is marked in red")
	f.mode = "flee"; f.target = "player"
	ok(ins.doing(f, f.ships[0]) == "Running for it", "running")
	M.damage_ship(f.ships[0], 500.0, "gunfire")
	ok(ins.doing(f, f.ships[0]) == "Sinking" and "Sinking" in M.describe(f) and not "flee" in M.describe(f), "and, holed, sinking: she is running no more")
	f.ships[0].sink = 0.9
	ok(ins.doing(f, f.ships[0]) == "Sunk", "then sunk")
	M.fleets.erase(f)
	while f.is_empty() or f.ships[0].state == "sinking": f = M.debug_pirates_at("skiff", here + Vector2(-90, -60), 0.0)
	m.rig.yaw = 0.0
	for i in 3: await process_frame
	var cam: Camera3D = m.rig.cam
	var spot := Vector2.ZERO
	for y in 24:
		m.rig.yaw = y * TAU / 24.0
		m.rig._process(1.0)
		var at := Vector3(f.ships[0].pos.x, 3.5, f.ships[0].pos.y)
		if not cam.is_position_behind(at):
			spot = cam.unproject_position(at)
			if Rect2(Vector2.ZERO, root.get_visible_rect().size).has_point(spot): break
	var press := InputEventMouseButton.new(); press.button_index = MOUSE_BUTTON_LEFT; press.pressed = true; press.position = spot
	var up := press.duplicate(); up.pressed = false
	ins.input(press)
	ok(ins.input(up) and is_same(ins._ref, f.ships[0]), "a click picks her out, at %s" % spot)
	ins.close()
	ins.input(press)
	up.position = spot + Vector2(60, 0)
	ok(not ins.input(up) and not ins.visible, "a drag of the camera does not")
	ok(ins.captain_of(f, f.ships[0]) == ins.captain_of(f, f.ships[0]), "her master is %s" % ins.captain_of(f, f.ships[0]))
	M.fleets.erase(f)
	# ---- marks on the chart
	var Ic = load("res://scripts/ship_icon.gd")
	var kinds := {}
	for t in W.ships: kinds[Ic.shape(t)] = kinds.get(Ic.shape(t), 0) + 1
	ok(kinds.size() == 5 and Ic.scale_of("rowboat") < Ic.scale_of("barca") and Ic.scale_of("barca") < Ic.scale_of("nau") and Ic.scale_of("nau") < Ic.scale_of("greatShip"), "marks %s; a barca %.2f, a nau %.2f, a great ship %.2f" % [kinds, Ic.scale_of("barca"), Ic.scale_of("nau"), Ic.scale_of("greatShip")])
	# ---- the harbour from the sea
	var ra = m.get_node("RegionAudio")
	G.minutes = 660.0
	var dock := Vector2(W.port_by_id("lisbon").dock[0], W.port_by_id("lisbon").dock[1])
	var out: Vector2 = (M.roads(W.port_by_id("lisbon")) - dock).normalized()
	var heard: Array = []
	var cam0: Camera3D = ra.camera
	var probe := Node3D.new(); root.add_child(probe)
	var fake := Camera3D.new(); probe.add_child(fake)
	ra.camera = fake
	for d in [60, 120, 180, 240, 400, 800]:
		fake.global_position = Vector3(dock.x + out.x * d, 20, dock.y + out.y * d)
		ra.look()
		heard.append("%d m %.2f" % [d, float(ra.wanted().get("harbour", 0.0))])
		if d >= 240: ok(not ra.wanted().has("harbour"), "no harbour %d m out" % d)
	print("      · the harbour going out: ", heard)
	var town_calls := 0
	fake.global_position = Vector3(dock.x + out.x * 500, 20, dock.y + out.y * 500); ra.look()
	for c in ra.calls_here(): if c.where == "town": town_calls += 1
	ok(town_calls == 0, "nor any of a town's noises at 500 m")
	# ---- nothing twice in a short while
	fake.global_position = Vector3(dock.x + out.x * 40, 20, dock.y + out.y * 40); ra.look()
	var last := {}; var soonest := 1e9; var played := {}; ra._t = 0.0; ra._heard = {}
	for i in 600:
		ra._t += 13.0
		var c: Dictionary = ra.pick_call()
		if c.is_empty(): continue
		var id: String = ra.take_of(c.s)
		ra._heard["*" + String(c.s[0])] = ra._t; ra._heard[id] = ra._t
		if last.has(id): soonest = minf(soonest, ra._t - last[id])
		last[id] = ra._t; played[id] = played.get(id, 0) + 1
	ok(played.size() >= 20 and soonest >= 39.0, "at Lisbon by day %d different sounds in two hours, none again within %d s" % [played.size(), int(soonest)])
	var gone: Array = []
	for c in load("res://scripts/regions.gd").CALLS:
		for id in c.s: if not ResourceLoader.exists("res://assets/audio/region/%s.ogg" % id): gone.append(id)
	for d in [m.crew_audio.SHIP, m.crew_audio.CREW]:
		for k in d:
			for i in int(d[k]):
				if not ResourceLoader.exists("res://assets/audio/region/%s.ogg" % ("%s_%d" % [k, i] if int(d[k]) > 1 else k)): gone.append(k)
	ok(gone.is_empty(), "every sound is there %s" % [gone])
	ra.camera = cam0
	# ---- turns
	Mu.enabled = true
	Mu._wait = 30.0; Mu._since = 100.0; Mu._air = 0.0
	ok(Mu.let_ambient(), "between tunes other sounds may be heard")
	var n0: int = m.crew_audio.said
	sh.docked = false
	m.crew_audio.play(m.crew_audio.CREW)
	ok(m.crew_audio.said == n0 + 1 and Mu._air > 0.5, "the crew has something to say (%.1f s of it)" % Mu._air)
	Mu._wait = 0.01
	var waited := 0.0
	while not Mu.playing() and waited < 20.0:
		await process_frame
		waited += 1.0 / 60.0
	ok(Mu.playing() and waited > 2.0, "a tune that is due waits for them: %.1f s" % waited)
	ok(not Mu.let_ambient(), "and then they are quiet")
	var most := 0
	for t in ["the_road_to_seville", "serenissima", "blue_water"]:
		Mu._play(t)
		var both := 0.0
		for i in 150:
			await process_frame
			if Mu.sounding() > 1: both += 1.0 / 60.0
		most = maxi(most, Mu.sounding())
		ok(both < 2.0 and Mu.sounding() == 1, "changed to %s: two heard for %.1f s, then one" % [t, both])
	Mu.stop(0.3)
	for i in 40: await process_frame
	ok(not Mu.playing() and not Mu.let_ambient(), "just after a tune, nothing")
	for i in 330: await process_frame
	ok(Mu.let_ambient(), "and then the world again")
	# somebody playing on the shore gives way as well
	var g := AudioStreamPlayer3D.new(); g.stream = load("res://assets/audio/region/shore_spain.ogg"); m.add_child(g); g.play()
	Mu.guest(g, 5.0)
	Mu._play("lantern_watch")
	for i in 120: await process_frame
	ok(Mu.sounding() == 1 and not is_instance_valid(g), "whoever was playing on the shore stops for it")
	Mu.stop(0.1); Mu.enabled = false
	# ---- the letter
	var I = root.get_node("Inventory"); var Q = root.get_node("Quests")
	Q.new_game(); I.new_game(); Q.start_story("first_errand"); Q.active[0].at = 7
	ok(Q.step(Q.active[0]).give == ["letter_lagos"], "the errand gives him a letter at Lagos")
	Q._next(Q.active[0])
	ok(I.count("letter_lagos") == 1 and I.item("letter_lagos").keep and Q.step(Q.active[0]).item == "letter_lagos", "it is a thing among his belongings, not to be thrown away, and the last step wants it")
	I.remove("letter_lagos")
	ok(Q.why_not_hand(Q.active[0], "lisbon") != "", "without it the keeper won't pay")
	print("PLAYTEST2 ", "ALL OK" if bad == 0 else "PROBLEMS %d" % bad)
	quit()
