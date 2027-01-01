extends SceneTree
## Stage 2.20: ships of later than 1502 (tools/data/build_ship_stats.py: LATER), while they are tried. Free, at Lisbon and nowhere else; armed, manned and stored when taken; nobody else sails
## them. The galleass: her guns shared between bow and sides, all three batteries fire; her oarsmen and oars are drawn together, and only those near the camera are whole people.
##   godot --headless --path godot --fixed-fps 30 -s tests/later_ships_test.gd
var bad := 0

func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var W = root.get_node("World"); var G = root.get_node("Game"); var M = root.get_node("Merchants"); var L = root.get_node_or_null("Loading"); var C = root.get_node("Combat"); var EC = root.get_node("Economy")
	var GU = load("res://scripts/guns.gd"); var SF = load("res://scripts/ship_fittings.gd"); var SW = load("res://scripts/shipwright.gd"); var CT = load("res://scripts/crew_types.gd")
	var later: Array = W.ships.keys().filter(func(k: String) -> bool: return W.ships[k].has("later"))
	ok(later.size() > 0 and later.all(func(k: String) -> bool: return int(W.ships[k].price) == 0 and int(W.ships[k].later) > 1502), "ships of later than 1502, all free: %s" % ", ".join(later))
	ok(not W.ports.any(func(p: Dictionary) -> bool: return p.get("ships", []).any(func(k: String) -> bool: return k in later)) and not SW.hulls("lisbon").any(func(k: String) -> bool: return k in later), "in no port's own list of hulls, nor built to order")
	var sail := false
	for k in M.KINDS if "KINDS" in M else {}: for t in later: sail = sail or t in M.KINDS[k].get("ships", [])
	ok(not sail, "no merchant sails one")
	# ---- how her guns are shared out
	var odd: Array = []
	for n in range(2, 41, 2):
		var B: Dictionary = GU.batteries("galleass", {"cannon": [GU.set_id("saker", mini(n, 20)), GU.set_id("falcon", n - 20) if n > 20 else ""]})
		var c := func(w: String) -> int: return B.get(w, []).reduce(func(a: int, p: Dictionary) -> int: return a + int(p.n), 0)
		if c.call("bow") + c.call("port") + c.call("starboard") != n or c.call("port") != c.call("starboard") or absf(c.call("bow") - n * 0.25) > 1.01: odd.append([n, c.call("bow"), c.call("port")])
	ok(odd.is_empty(), "however many guns, a quarter ahead and as many on one side as the other %s" % str(odd))
	ok(C.batteries("galleass") == {"bow": 10, "port": 15, "starboard": 15} and C.batteries("galley") == {"bow": 12} and not C.batteries("nau").has("bow"), "10 ahead and 15 a side; a galley's still all ahead, a nau's all on her sides")
	# ---- in the game
	G.new_game(); G.ship_type = "barca"; G.crew_mix = {"novice": 6}; G.shot = {}
	root.disable_3d = true
	change_scene_to_file("res://scenes/main.tscn")
	while not (M.ready_done and current_scene and (L == null or not L.active)): await process_frame
	var m = current_scene; var ps = m.port_screen; var ship = m.ship
	var offered := func(pid: String) -> Array:
		ps._build_ship_rows(W.port_by_id(pid))
		return ps._ship_buttons.map(func(b: Button) -> String: return b.get_meta("id"))
	ok(later.all(func(k: String) -> bool: return k in offered.call("lisbon")), "Lisbon's yard offers them")
	ok(["porto", "venice", "constantinople", "seville"].all(func(p: String) -> bool: return not later.any(func(k: String) -> bool: return k in offered.call(p))), "Porto, Venice, Constantinople and Seville do not")
	var own_guns: Array = []
	for id: String in later:
		m._current_port = W.port_by_id("lisbon")
		var gold: int = G.gold
		m._on_ship_selected(id)
		own_guns = G.components.keys().filter(func(k: String) -> bool: return k.begins_with("gun:"))
		for i in 5: await process_frame
		var st: Dictionary = W.ships[id]
		ok(ship.type_id == id and G.gold == gold, "%s: taken, and not a ducat paid" % st.name)
		ok(GU.count(SF.of(-1)) == int(st.cannons) and CT.count(ship.crew_mix) == int(st.crew_max) and ship.crew_sail, "%s: %d guns, %d hands" % [st.name, GU.count(SF.of(-1)), CT.count(ship.crew_mix)])
		ok(EC.days_left("food", ship.crew_mix) >= 25.0 and EC.days_left("water", ship.crew_mix) >= 25.0 and EC.hold_used() <= EC.hold_capacity() + 0.01, "%s: stores for %d days" % [st.name, int(EC.days_left("water", ship.crew_mix))])
		ok(EC.repair_cost(id, 50.0) == 0, "%s: mended for nothing" % st.name)
	ps._select("barca")
	for i in 5: await process_frame
	ok(ship.type_id == "barca" and GU.count(SF.of(-1)) == 0 and G.components.keys().filter(func(k: String) -> bool: return k.begins_with("gun:")) == own_guns and EC.hold_used() < 10.0, "given up again for a barca: what was lent with her is handed back (hold %d)" % int(EC.hold_used()))
	# ---- the galleass at sea
	m._current_port = W.port_by_id("lisbon")
	if ship.type_id != "galleass": m._on_ship_selected("galleass")
	ps.close(); m._on_set_sail()
	ship.position = Vector3(ship.position.x - 2600.0, 0, ship.position.z + 1500.0)
	for i in 20: await process_frame
	M.fleets.clear()
	for side: String in ["bow", "port", "starboard"]:
		var got: String = C.player_fire(side)
		ok(got == "fired" and C.player_ready(side) < 0.5, "the %s battery: %s" % [side, got])
	var f := Vector2(-sin(ship.heading), -cos(ship.heading))
	ok(C.side_toward(f) == "bow" and C.side_toward(f.rotated(PI * 0.5)) == "starboard" and C.side_toward(f.rotated(-PI * 0.5)) == "port", "looking ahead and to either side finds the battery there")
	var crew = ship.crew
	ship.sail = 0
	var away: float = ship.position.x
	for i in 240:
		ship.rowing = true; ship.stamina = 1.0
		await process_frame
	ok(ship.speed > 2.0 and absf(ship.position.x - away) + absf(ship.position.z) > 5.0, "she goes under oars (%.1f kn)" % (ship.speed * 0.5))
	ok(crew.rowers.size() == 40 and crew.oar_bank != null and crew.oar_bank.get_child_count() <= 12, "forty oars in %d sheaves" % (crew.oar_bank.get_child_count() / 2 if crew.oar_bank else 0))
	var cam: Camera3D = m.rig.cam
	m.rig.set_process(false)
	for d: float in [60.0, 6.0]:
		for i in 6:
			cam.global_position = ship.global_position + Vector3(0, 5, 0) + ship.global_basis.x * d
			await process_frame
		var whole: int = crew.rowers.filter(func(r: Dictionary) -> bool: return (r.node as Node3D).visible).size()
		var plain: int = crew.oarsmen._lots.reduce(func(a: int, l: MultiMesh) -> int: return a + l.visible_instance_count, 0)
		ok(whole + plain == 40 and (whole == 0 if d > 30.0 else whole > 3 and whole <= 10), "from %d m: %d whole men at the oars, %d figures" % [int(d), whole, plain])
	# ---- Stage 2.24: the Santisima Trinidad: four decks of guns, a wheel, topgallants and headsails
	m.rig.set_process(true)
	G.crew_mix = {}; ship.configure("santisimaTrinidad")
	ship.set_crew_count(int(ship.stats.crew_max))
	SF.of(-1).cannon = GU.fit_out({"type": "santisimaTrinidad", "uid": 1}).cannon
	load("res://scripts/ship_guns.gd").arm(ship.get_node("Model"), SF.of(-1), "player")
	G.shot = {"iron": 900, "stone": 900, "lead": 900}
	C.player_reload = {}
	for i in 30: await process_frame
	var sg = load("res://scripts/ship_guns.gd").of("player")
	ok(sg != null and sg.count() == 134 and C.batteries("santisimaTrinidad") == {"port": 67, "starboard": 67}, "134 guns at her ports, 67 a side")
	var heights := {}
	for g: Dictionary in sg._guns: heights[roundi(g.rest.origin.y / 2.1)] = true
	ok(heights.size() >= 4, "on four decks")
	ok(ship._sails.size() == 13 and ship.wheel != null and ship.tiller == null, "%d sails, and a wheel" % ship._sails.size())
	ship.sail = 3; ship.heading = W.wind_at(ship.position.x, ship.position.z).x + 0.7      # (the wind on her quarter)
	for i in 2400: await process_frame
	ok(ship.speed > 3.0, "she gathers way under full sail: %.1f kn after 80 s" % (ship.speed * 0.5))
	var w0: float = ship.wheel.rotation.z; var h0: float = ship.heading
	Input.action_press("turn_left" if InputMap.has_action("turn_left") else "ui_left")
	for i in 240: await process_frame
	Input.action_release("turn_left" if InputMap.has_action("turn_left") else "ui_left")
	ok(absf(ship.wheel.rotation.z - w0) > 1.0 and absf(ship.heading - h0) > 0.02, "the wheel goes round (%.1f rad) and she answers (%.2f)" % [ship.wheel.rotation.z - w0, ship.heading - h0])
	ok((ship.crew.captain.node.position as Vector3).distance_to(ship.crew._stand_home) < 0.35, "with the captain behind it")          # (Stage 2.68: a step nearer, within reach of its spokes)
	ok(C.player_fire("port") == "fired", "and fires her broadside")
	print("LATER SHIPS: %s" % ("ALL OK" if bad == 0 else "%d BAD" % bad))
	quit(1 if bad else 0)
