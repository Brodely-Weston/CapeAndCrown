extends SceneTree
## Stage 1.73: the component slots. Every ship has them, in step with her weight and guns; components (made up here: the
## game has none yet) go in and out only in port and only where they fit; they follow the ship through a change of
## command, a save, a change of hull and a loss, and none is ever lost or doubled on the way.
##   godot --headless --fixed-fps 30 -s tests/fittings_test.gd
var bad := 0

func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var W = root.get_node("World"); var G = root.get_node("Game"); var F = root.get_node("Fleet"); var M = root.get_node("Merchants")
	var SF = load("res://scripts/ship_fittings.gd")
	var odd: Array = []
	for id in SF.data().components:
		var c: Dictionary = SF.component(id)
		if not (c.kind in SF.kinds()) or c.effects.is_empty() or SF.effects_text(c.effects) == "" or not c.placeholder: odd.append(id)
	ok(odd.is_empty() and SF.data().components.size() == 13, "13 placeholder components, each with a slot to go in and an effect in words %s" % [odd])
	ok(SF.effects_text({"max_hull": 0.03, "food_use": -0.05, "salvage": 1}) == "+3% hull durability, -5% food eaten, can raise and haul wrecks", "effects read well")
	var big: Array = []
	for id in W.ships:
		if not (W.ships[id] is Dictionary): continue
		if SF.slots(id, "figurehead") != 1 or SF.slots(id, "special") != (1 if float(W.ships[id].tons) >= 150.0 else 0): big.append(id)
	ok(big.is_empty(), "a figurehead on every ship, special equipment on the large ones only %s" % [big])
	G.new_game()
	ok(G.components.size() == 13 and int(G.components.eq_ram) == 1, "a new game has one of each in store")
	var wrong: Array = []
	for id in W.ships:
		if not (W.ships[id] is Dictionary): continue
		var s: Dictionary = W.ships[id]
		if not s.has("slots") or (int(s.cannons) == 0) != (SF.slots(id, "cannon") == 0) or (float(s.speed) == 0.0) != (SF.slots(id, "sail") == 0): wrong.append(id)
	ok(wrong.is_empty(), "every ship has slots; guns and sails only where she carries them %s" % [wrong])
	ok(SF.slots_text("barca") == "armor 1, sails 1, cannons 1, figurehead 1", "the barca: " + SF.slots_text("barca"))
	SF._data.components = {"tplate": {"kind": "armor", "name": "Test plate", "blurb": "x", "effects": {"max_hull": 0.05}}, "tsail": {"kind": "sail", "name": "Test sail", "blurb": "x"}, "tgun": {"kind": "cannon", "name": "Test gun", "blurb": "x"}}
	G.new_game()
	G.arrival = "from_town"
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10: await process_frame
	var m = current_scene
	var total := func() -> int:
		var n := 0
		for id in G.components: n += int(G.components[id])
		for i in range(-1, F.ships.size()):
			var f: Dictionary = SF.of(i)
			for k in f: n += (f[k] as Array).size() - (f[k] as Array).count("")
		return n
	SF.store("tplate", 3); SF.store("tsail", 2); SF.store("tgun", 2)
	ok(G.ship_type == "barca" and m.ship.docked, "docked at Lisbon in a barca")
	ok(SF.fit(-1, "armor", 0, "tplate") and int(G.components.tplate) == 2, "a plate goes in")
	ok(not SF.fit(-1, "armor", 1, "tplate"), "there is no second armor slot")
	ok(not SF.fit(-1, "sail", 0, "tgun"), "a gun is not a sail")
	ok(not SF.fit(-1, "sail", 0, "nonsense"), "nor is nonsense")
	SF.unfit(-1, "cannon", 0)                              # (Stage 1.93: she comes with four swivels)
	G.components.erase("gun:berco:worn:4")
	ok(SF.fit(-1, "cannon", 0, "tgun") and SF.fit(-1, "cannon", 0, "tgun") and int(G.components.tgun) == 1, "a new gun puts the old one back in store")
	ok(SF.unfit(-1, "cannon", 0) and not SF.unfit(-1, "cannon", 0) and int(G.components.tgun) == 2, "and out again, once")
	SF.fit(-1, "sail", 0, "tsail")
	ok(total.call() == 7, "seven components still")
	# a second ship, a change of command
	var s2: Dictionary = M._new_ship("galleon")
	s2.pos = Vector2(m.ship.position.x + 60.0, m.ship.position.z)
	F.add_ship(s2, {})
	var hers: int = load("res://scripts/guns.gd").count(SF.of(0))
	for k in 5: SF.of(0).cannon[k] = ""
	for i in 5: await process_frame
	ok(SF.of(0).armor.size() == 5 and SF.of(0).cannon.size() == 5 and hers >= 30, "a galleon joins, and brings her %d guns" % hers)
	ok(SF.fit(0, "armor", 4, "tplate"), "her fifth armor slot takes a plate (%s)" % SF.why_not(0))
	ok(F.take_command(0) and G.ship_type == "galleon" and SF.of(-1).armor[4] == "tplate" and SF.of(0).armor[0] == "tplate" and SF.of(0).sail[0] == "tsail", "command shifts: each keeps her own")
	ok(total.call() == 7, "seven")
	SF.fit(-1, "armor", 0, "tplate")
	ok(is_equal_approx(SF.total(-1).get("max_hull", 0.0), 0.10) and is_equal_approx(SF.total(0).max_hull, 0.05), "two plates add up, on her own ship only")
	SF.unfit(-1, "armor", 0)
	# save and load
	var before := JSON.stringify([G.fittings, F.ships[0].fittings, G.components])
	var SG = load("res://scripts/save_game.gd")
	var keep := FileAccess.get_file_as_string(SG.path(5)) if SG.exists(5) else ""
	SG.write(5, m.save_state(), "test")
	G.fittings = {}; G.components = {}; F.ships[0].fittings = {}
	SG.load_slot(5)
	ok(JSON.stringify([G.fittings, F.ships[0].fittings, G.components]) == before, "a save brings it all back")
	if keep == "": SG.delete(5)
	else: FileAccess.open(SG.path(5), FileAccess.WRITE).store_string(keep)
	var L = root.get_node("Loading")
	var calm := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 120000:      # (until the loading screen has come and gone: the game is held while it is up)
		await process_frame
		calm = 0 if L.active or paused or current_scene == null or current_scene == m else calm + 1
		if calm > 30: break
	m = current_scene
	for i in 10: await process_frame
	# the screen
	var P = m.fittings_panel
	P.open()
	P._choose("cannon", 1)
	await process_frame
	var tiles := 0
	for r in P._rows.get_children(): tiles += r.get_child_count() - 1
	ok(tiles == 16, "the screen shows the galleon's 16 slots (%d)" % tiles)
	var press := func(text: String) -> bool:
		for b in P._stores.find_children("*", "Button", true, false):
			if b.text.begins_with(text) and not b.disabled:
				b.pressed.emit()
				return true
		return false
	ok(press.call("Fit") and SF.of(-1).cannon[1] == "tgun", "Fit fits")
	ok(press.call("Take out") and SF.of(-1).cannon[1] == "", "Take out takes out")
	# at sea: look, don't touch
	m.ship.docked = false
	P.refresh()
	ok(not press.call("Fit") and not SF.fit(-1, "cannon", 1, "tgun") and not SF.unfit(-1, "armor", 4) and P._note.text != "", "nothing is changed at sea: " + P._note.text)
	m.ship.docked = true
	P._choose("cannon", 4)
	P._pick.select(1)
	P._choose("", -1)
	ok(P._about.text.contains("30 tons"), "the other ship: " + P._about.text)
	P.close()
	var press_key := func(action: String) -> void:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = true
		m._unhandled_input(e)
	press_key.call("fittings")
	var opened: bool = P.visible
	press_key.call("pause")
	ok(opened and not P.visible and not paused, "I opens it, Esc closes it (and does not pause)")
	press_key.call("fleet"); press_key.call("fittings")
	ok(P.visible and not m.fleet_panel.visible, "it takes the Fleet screen's place")
	P.close()
	# another hull from the yard: all back in store; a wreck: gone with her
	m._on_ship_selected("rowboat")
	ok(SF.of(-1).armor.is_empty() and total.call() == 7, "into a rowboat: her plate goes to the stores")
	m._on_ship_selected("barca")
	SF.fit(-1, "armor", 0, "tplate")
	var lost = m.ship
	m.ship.docked = false
	lost.wrecked = true
	m._rescue()
	for i in 600:
		await process_frame
		if G.ship_type == "rowboat": break
	ok(G.ship_type == "rowboat" and total.call() == 6 and G.wreck.fittings.armor[0] == "tplate", "a wreck takes hers down (and keeps them for salvage)")
	# fewer slots than the save had
	var f: Dictionary = SF.shape("rowboat", {"armor": ["tplate"], "sail": ["gone"], "keel": ["tgun"]})
	ok(f.armor.is_empty() and total.call() == 8, "what no longer has a slot goes to the stores, what no longer exists is dropped")
	G.new_game()
	ok(G.components.is_empty() and SF.of(-1).armor[0] == "", "a new game begins with nothing")
	print("FITTINGS: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
