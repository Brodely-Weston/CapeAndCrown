extends SceneTree
## Stage 2.44: the corsair's challenge answered with real keys and a real click; armour and sails (stock, prices, what they do); ships and guns bought in person in Lisbon and Lagos; several
## errands at once and the one that is followed; the letter for the tavern keeper's own hand; the town on a big sheet; heads on pillows.
##   godot --headless --path godot -s tests/playtest4_test.gd [-- lisbon lagos sea]
var bad := 0
var G; var Q; var W; var M; var SF; var SO

func ok(c: bool, what: String, more := "") -> void:
	print(("ok    " if c else "FAIL  ") + what + ("  --  " + more if more != "" else ""))
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func until(f: Callable, secs := 120.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if f.call(): return true
		await process_frame
	return false

func key(k: int) -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k; e.keycode = k; e.pressed = on
		Input.parse_input_event(e)
		Input.flush_buffered_events()

func click(c: Control) -> void:
	var at: Vector2 = root.get_final_transform() * c.get_global_rect().get_center()
	var m := InputEventMouseMotion.new()
	m.position = at; m.global_position = at
	Input.parse_input_event(m); Input.flush_buffered_events()
	await process_frame
	for on in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = on; e.position = at; e.global_position = at
		Input.parse_input_event(e); Input.flush_buffered_events()
		await process_frame

func town(port: String) -> Node:
	G.port_id = port
	G.arrival = "in_town"
	G.minutes = 10.0 * 60.0
	change_scene_to_file("res://scenes/town.tscn")
	await frames(2)
	await until(func(): return current_scene and current_scene.get("ready_to_play"), 240.0)
	await frames(3)
	return current_scene

func to_keeper(t: Node, role: String) -> bool:
	t.hud.hide_dialog()
	for p in t.folk.people:
		if p.role == "keeper" and p.key == role:
			for r in [1.6, 2.0, 2.5, 3.0]:
				for i in 16:
					var q: Vector3 = p.node.global_position + Vector3(cos(i * TAU / 16), 0, sin(i * TAU / 16)) * float(r)
					if t.town.room_at(q).is_empty(): continue
					t.player.global_position = q + Vector3(0, 0.05, 0)
					await frames(2)
					if t._near_is_keeper and t._near.key == role: return true
	return false

func _run() -> void:
	await process_frame
	G = root.get_node("Game"); Q = root.get_node("Quests"); W = root.get_node("World"); M = root.get_node("Merchants")
	SF = load("res://scripts/ship_fittings.gd"); SO = load("res://scripts/ship_outfit.gd")
	var pick: Array = Array(OS.get_cmdline_user_args())
	G.new_game()
	if pick.is_empty() or "rules" in pick: _rules()
	if pick.is_empty() or "lisbon" in pick: await _lisbon()
	if pick.is_empty() or "lagos" in pick: await _lagos()
	if pick.is_empty() or "sea" in pick: await _sea()
	print("PLAYTEST 4: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(bad)

func _rules() -> void:
	# what lies in the yards of the world, over a year
	var n := {"worn": 0, "used": 0, "sound": 0, "fine": 0}
	var all := 0
	for p in W.ports:
		for r in 12:
			for id: String in SO.stock_at(p, r):
				n[SO.state_of(id)] += 1
				all += 1
	var share := func(k: String) -> float: return float(n[k]) / all
	ok(share.call("worn") + share.call("used") > 0.68 and share.call("sound") > 0.15 and share.call("sound") < 0.3 and share.call("fine") > 0.02 and share.call("fine") < 0.06, "mostly cheap, now and then good, seldom excellent", "%d%% poor, %d%% fair, %d%% good, %.1f%% excellent of %d" % [share.call("worn") * 100, share.call("used") * 100, share.call("sound") * 100, share.call("fine") * 100, all])
	ok(SO.price("fit:doubling:fine") > SO.value("fit:doubling:fine") * 1.3 and SO.price("fit:doubling:sound") == SO.value("fit:doubling:sound") and SO.price("fit:doubling:worn") < 0.4 * SO.price("fit:doubling:sound"), "the excellent is dearer than it is worth", "%d for %d worth; %d good; %d poor" % [SO.price("fit:doubling:fine"), SO.value("fit:doubling:fine"), SO.price("fit:doubling:sound"), SO.price("fit:doubling:worn")])
	# what they do, without a ship at sea
	G.ship_type = "nau"
	G.fittings = {}
	G.ship_hp = SF.hull("nau", {}, SF.of(-1)) * 0.5
	var bare: float = SF.hull("nau", {}, SF.of(-1))
	SF.store("fit:doubling:sound")
	ok(SF.fit(-1, "armor", 0, "fit:doubling:sound") and SF.hull("nau", {}, SF.of(-1)) == roundf(bare * 1.07) and absf(G.ship_hp - roundf(bare * 1.07) * 0.5) < 0.6, "armour adds to her hull, and as much of it is whole as before", "%d, %d with it; half of it %.1f" % [bare, SF.hull("nau", {}, SF.of(-1)), G.ship_hp])
	ok(SF.unfit(-1, "armor", 0) and absf(G.ship_hp - bare * 0.5) < 0.6, "and is taken out again")
	# several errands, and the one he follows
	var a: Dictionary = {}
	var b: Dictionary = {}
	for i in 40:
		var q: Dictionary = Q.make("passage", "lisbon", "board")
		if q.is_empty(): continue
		if a.is_empty(): a = q
		elif q.title != a.title: b = q; break
	Q.start_story("first_errand")
	ok(Q.accept(a) == "" and Q.accept(b) == "" and Q.active.size() == 3, "three errands at once")
	var rung := func() -> int: return Q.places().filter(func(e): return e.tracked).size()
	ok(Q.now_tracked().id == "first_errand" if Q.now_tracked().has("id") else false, "the story is followed first")
	Q.track(b)
	ok(Q.is_tracked(b) and not Q.is_tracked(a) and rung.call() == 1 and Q.places().size() >= 2, "he follows another: one ring, whatever he has in hand", "%d places, %d ringed" % [Q.places().size(), rung.call()])
	var st: Dictionary = JSON.parse_string(JSON.stringify(Q.save_state()))
	Q.load_state(st)
	ok(Q.now_tracked().title == b.title, "and still does after a save and a load")
	Q.abandon(Q.now_tracked())
	ok(Q.now_tracked().get("id", "") == "first_errand" and Q.active.size() == 2, "given up, and he follows the next")
	G.new_game()

func _lisbon() -> void:
	G.new_game()
	G.gold = 20000
	Q.start_story("first_errand")
	Q.active[0].at = (Q.active[0].steps as Array).size() - 1
	Q.give_item("letter_lagos")
	# not from the port's screen
	ok(Q.business("lisbon").is_empty(), "the letter is not to be handed in from the port")
	var t := await town("lisbon")
	var f: Array = t.town.plan.buildings.filter(func(b): return b.role == "Foundry")
	ok(f.size() == 1 and t.hud.minimap._polys.any(func(p): return p[2] == "Guns"), "Lisbon has a gunfoundry, and it is on the map", str(f[0].c) if f.size() else "")
	ok(await to_keeper(t, "Foundry"), "somebody keeps it")
	t._interact()
	t.hud.choose(0)
	await frames(2)
	var guns: int = root.get_node("Combat").player_batteries().get("port", []).size()
	ok(t.yard.visible and t.yard._guns.get_child_count() > 5 and not t.player.input_enabled, "guns and shot across the counter")
	SF.unfit(-1, "cannon", 0)
	ok(t.yard._guns.buy_guns("falconet", 2) and SF.of(-1).cannon[0] == "gun:falconet:2", "bought, and fitted")
	key(KEY_ESCAPE)
	await frames(2)
	ok(not t.yard.visible and not t.pause.is_open(), "Esc closes it, and nothing else")
	ok(await to_keeper(t, "Shipyard"), "the master shipwright")
	t._interact()
	t.hud.choose(0)
	await frames(2)
	ok(t.yard.visible and t.yard._ships._ship_buttons.size() > 3, "his ships", "%d" % t.yard._ships._ship_buttons.size())
	t.yard._ships.select("caravelaRedonda")
	await frames(3)
	ok(G.ship_type == "caravelaRedonda" and is_instance_valid(t.ship) and t.ships.any(func(s): return s.node == t.ship) and int(G.components.get("gun:falconet:2", 0)) == 1, "another ship: she lies at the quay, and his guns are in store")
	t.yard._tabs.current_tab = 1
	await frames(2)
	var stock: Array = SO.stock(t._port)
	var gold: int = G.gold
	ok(SO.buy(t._port, 0) and G.gold == gold - SO.price(stock[0]) and SO.stock(t._port)[0] == "" and not SO.buy(t._port, 0), "armour or a sail out of the store, once", stock[0])
	t.yard.close()
	# the big map
	key(KEY_M)
	await frames(4)
	ok(t.big_map.visible and t.big_map._s < 4.0 and not t.player.input_enabled, "M: the whole town", "%.2f px a metre over %s m" % [t.big_map._s, t.big_map._all.size])
	t.big_map.zoom(3.0, t.big_map._map.size * 0.3)
	key(KEY_M)
	await frames(2)
	ok(not t.big_map.visible, "and away again")
	# the letter
	ok(t.hud.minimap.goal != Vector2.INF or Q.town_place() == "Tavern", "the mark is over the tavern")
	ok(await to_keeper(t, "Tavern"), "the keeper")
	t._interact()
	var texts: Array = t.hud._opts.map(func(o): return o[0])
	ok("Your cousin's letter, from Lagos." in texts, "he asks for the letter", str(texts[0]))
	t.hud.choose(texts.find("Your cousin's letter, from Lagos."))
	await frames(1)
	ok(Q.finished.has("first_errand") and t._farewell, "and has it from his own hand")
	t._farewell = false

func _lagos() -> void:
	G.new_game()
	G.gold = 20000
	var t := await town("lagos")
	ok(await to_keeper(t, "Foundry"), "Lagos: the keeper of the King's arms")
	t._interact()
	t.hud.choose(0)
	await frames(2)
	ok(t.yard.visible and not t.yard._guns.get_children().is_empty() and t.yard._title.text.contains("Armoury"), t.yard._title.text)
	t.yard.close()
	ok(await to_keeper(t, "Shipyard"), "... and the shipwright")
	t._interact()
	ok(t.hud._opts.size() >= 3 and t.hud._opts.size() <= 5, "what he may be asked", str(t.hud._opts.map(func(o): return o[0])))
	t.hud.hide_dialog()
	ok(await to_keeper(t, "Store"), "and the salt-house still has its factor")

func _sea() -> void:
	G.new_game()
	G.arrival = "from_town"
	change_scene_to_file("res://scenes/main.tscn")
	await frames(2)
	await until(func(): return M.ready_done and current_scene and current_scene.get("ambush") != null, 240.0)
	await frames(10)
	var m := current_scene
	var P = m.port_screen
	var hid := func() -> Array: return range(P._tabs.get_tab_count()).filter(func(i: int) -> bool: return P._tabs.is_tab_hidden(i)).map(func(i: int) -> String: return P._tabs.get_tab_title(i))
	ok(hid.call().size() == 3 and P._ashore_note.visible and not P._order_btn.visible, "at Lisbon ships and guns are to be had ashore", str(hid.call()))
	P.open(W.port_by_id("cambay"), G.ship_type)          # (Stage 2.79: every port is walked in now)
	ok(hid.call().size() == 3 and P._ashore_note.visible and not P._order_btn.visible, "and at Cambay, as in every port", str(hid.call()))
	P._tabs.current_tab = 7
	await frames(2)
	ok(P._store._list.get_child_count() > 3, "armour and sails on a tab of their own")
	# her figures, at once
	var hp: float = m.ship.max_hp
	var v: float = m.ship.max_speed
	SF.store("fit:wales:sound"); SF.store("fit:topsail:sound")
	SF.fit(-1, "armor", 0, "fit:wales:sound"); SF.fit(-1, "sail", 0, "fit:topsail:sound")
	ok(m.ship.max_hp > hp and m.ship.max_speed > v and absf(m.ship.hp - m.ship.max_hp) < 0.6, "armour and a sail: her figures change", "hull %d to %d, speed %.2f to %.2f" % [hp, m.ship.max_hp, v, m.ship.max_speed])
	var had: float = m.ship.max_hp
	m.ship.configure(G.ship_type)
	ok(m.ship.max_hp == had, "and stay so when she is made ready again")
	P.close()
	m.ship.docked = false
	for how in ["key", "mouse"]:
		m.ambush.hurry = true
		m.ambush._enter(Vector2(m.ship.position.x + 300, m.ship.position.z))
		await until(func(): return m.ambush._asking, 20.0)
		await frames(5)
		if how == "key": key(KEY_2)
		else: await click(m.ambush._board)
		await frames(5)
		ok(not m.ambush._asking and not paused and not m.ambush.visible, "the corsair's challenge is answered with the %s" % how)
		await frames(10)
