extends SceneTree
## Stage 2.23: every set of guns has an arc of fire of its own: by where in the ship it stands, what gun it is, and what is in it.
##   godot --headless --path godot -s tests/arc_test.gd
var bad := 0
func ok(c: bool, what: String) -> void:
	print(("  ok   " if c else "  FAIL ") + what)
	if not c: bad += 1


func _initialize() -> void: _run()


func _run() -> void:
	await process_frame
	var W = root.get_node("World"); var G = root.get_node("Game"); var C = root.get_node("Combat"); var M = root.get_node("Merchants"); var L = root.get_node_or_null("Loading")
	var GU = load("res://scripts/guns.gd"); var SF = load("res://scripts/ship_fittings.gd")
	var width := func(type: String, slot_sets: Array, side: String, i: int, shot := "") -> float:
		var b: Dictionary = GU.batteries(type, {"cannon": slot_sets})
		var a: Vector2 = GU.arc(b[side][i], side, shot)
		return rad_to_deg(a.y - a.x) * 0.5
	# every ship's guns are placed
	var lost: Array = []
	for id in W.ships:
		var n: int = GU.room(id)
		if n == 0: continue
		var b: Dictionary = C.batteries(id)
		for side in b:
			var have: int = GU.places(id, side).size()
			if have < int(b[side]): lost.append("%s %s %d of %d" % [id, side, have, b[side]])
	ok(lost.is_empty(), "a place for every gun of every ship %s" % [lost])
	# the gun
	var one := func(k: String) -> float: return width.call("nau", ["gun:%s:2" % k, "", ""], "port", 0)
	var sak: float = one.call("saker"); var cul: float = one.call("culverin"); var bom: float = one.call("bombard"); var ber: float = one.call("berco"); var fal: float = one.call("falconet"); var bas: float = one.call("basilisk")
	ok(ber > fal and fal > sak and sak > cul and cul > bom and bom > bas, "a swivel %d°, falconet %d, saker %d, culverin %d, bombard %d, basilisk %d" % [ber, fal, sak, cul, bom, bas])
	# the shot
	var with := func(s: String) -> float: return width.call("nau", ["gun:saker:2", "", ""], "port", 0, s)
	ok(with.call("hail") > with.call("iron") and with.call("iron") > with.call("bar") and with.call("bar") > with.call("fire"), "a saker with hail %d°, iron %d, bar shot %d, wildfire %d" % [with.call("hail"), with.call("iron"), with.call("bar"), with.call("fire")])
	# the place
	var gal := ["gun:saker:16", "gun:saker:16", "gun:saker:8", "", ""]
	var low: float = width.call("galleon", gal, "port", 0); var up: float = width.call("galleon", gal, "port", 1)
	ok(low < sak and up > low, "sakers on a nau's deck %d°, on a galleon's gun deck %d, on the deck over it %d" % [sak, low, up])
	var nest: float = width.call("galleass", ["gun:saker:16", "gun:saker:16", "", "", ""], "bow", 0)
	var sled: float = width.call("galley", ["gun:courser:2", "gun:saker:6", ""], "bow", 0); var flank: float = width.call("galley", ["gun:courser:2", "gun:saker:6", ""], "bow", 1)
	ok(nest > 38.0 and sled < 16.0 and flank > sled and flank < nest, "in a galleass's castle %d°, a galley's great gun %d, those beside it %d" % [nest, sled, flank])
	var b2: Dictionary = GU.batteries("nau", {"cannon": ["gun:saker:2", "gun:saker:4", "gun:falconet:4"]})
	print("       a nau: ", b2.port.map(func(p): return GU.arc_text(p, "port")), "  ", b2.starboard.map(func(p): return GU.arc(p, "starboard")))
	var P: Dictionary = GU.batteries("caravelaRedonda", {"cannon": ["gun:falcon:2", "gun:falcon:6"]})
	var a: Vector2 = GU.arc(P.port[0], "port"); var s: Vector2 = GU.arc(P.starboard[0], "starboard")
	var ahead: Vector2 = C.battery_dir("bow", 0.0)
	ok((a.x + a.y) * (s.x + s.y) < 0.0, "port and starboard are mirrored: %s %s" % [a, s])
	# those forward look forward
	var fwd_most: Vector2 = GU.bearing_of("lightCaravel", "port", 2, 1, "saker"); var aft_most: Vector2 = GU.bearing_of("lightCaravel", "port", 0, 1, "saker")
	ok(fwd_most.x > 0.05 and aft_most.x < fwd_most.x, "her foremost gun looks %d° forward, her aftermost %d" % [rad_to_deg(fwd_most.x), rad_to_deg(aft_most.x)])
	var line: Vector2 = C.battery_dir("port", 0.0).rotated(fwd_most.x)
	ok(line.dot(ahead) > 0.0, "and forward is forward to port")
	# at sea, by hand
	G.new_game(); G.ship_type = "galleass"; G.arrival = "from_town"
	root.disable_3d = true
	change_scene_to_file("res://scenes/main.tscn")
	while not (M.ready_done and current_scene and (L == null or not L.active)): await process_frame
	var m = current_scene; var ship = m.ship
	m.port_screen.close(); m._on_set_sail()
	ship.position += Vector3(-2600, 0, 1500); ship.heading = 0.0
	M.fleets.clear()
	for i in 10: await process_frame
	var F: Dictionary = SF.of(-1)
	F.cannon = ["gun:culverin:8", "gun:berco:16", "", "", ""]
	G.shot = {"iron": 200, "lead": 200, "hail": 50}
	C.shot_kind = "iron"; C.player_reload = {}
	var beam: Vector2 = C.battery_dir("port", 0.0)
	var pv: Dictionary = C.preview("port", beam)
	ok(pv.on == pv.guns and pv.guns > 0, "straight out all %d of a side bear" % pv.guns)
	var wide: Dictionary = C.preview("port", beam.rotated(pv.arc.y - 0.03))
	ok(wide.on > 0 and wide.on < wide.guns, "far forward only %d of %d: %s" % [wide.on, wide.guns, wide.pieces.filter(func(p): return p.bears).map(func(p): return p.kind)])
	ok(C.player_fire("port", beam.rotated(pv.arc.y - 0.03)) == "fired", "they fire")
	ok(C.player_reload.keys().all(func(k): return String(k) == "port:1"), "and the culverins hold theirs: %s" % [C.player_reload])
	ok(C.player_fire("port", beam.rotated(pv.arc.y - 0.03)) == "loading", "those that bear are loading")
	ok(C.player_fire("port", beam) == "fired" and C.player_reload.has("port:0"), "straight out the culverins fire")
	C.player_reload = {}
	ok(C.side_toward(C.battery_dir("bow", 0.0).rotated(0.5)) == "bow" and C.side_toward(C.battery_dir("bow", 0.0).rotated(1.5)) == "starboard", "ahead: the castle; abeam: the side")
	# the picture on the water
	var bv = m.battle
	if bv:
		bv.side = "port"; bv.seen = C.preview("port", beam); bv._fill(); bv._paint()
		ok(bv._map != null and bv._fan.visible, "and it is drawn: %s" % bv._guns.text)
	print("ARCS: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(0 if bad == 0 else 1)
