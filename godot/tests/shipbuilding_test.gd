extends SceneTree
## Stage 2.12: ships built to order. What each material does to a ship's figures; what goes into her, out of the hold or from the yard; her time
## on the slip; that she keeps what she is built of through delivery, a change of command, a save, a hull repair and a loss; and that another
## wood, cloth, rope and bottom are really laid over her model.
##   godot --headless --fixed-fps 30 -s tests/shipbuilding_test.gd
var bad := 0

func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var W = root.get_node("World"); var G = root.get_node("Game"); var F = root.get_node("Fleet"); var M = root.get_node("Merchants"); var E = root.get_node("Economy")
	var Y = load("res://scripts/shipwright.gd"); var SG = load("res://scripts/save_game.gd")
	# --- the materials
	var odd: Array = []
	for p in Y.parts():
		if not Y.option(p, Y.ordinary(p)).effects.is_empty(): odd.append(p)
		for o in Y.options(p):
			var d: Dictionary = Y.option(p, o)
			for g in d.goods:
				if not E.goods.has(g): odd.append([o, g])
			for s in d.effects:
				if not Y.data().stats.has(s): odd.append([o, s])
			if d.look is String and d.look != "" and p == "wood":
				for k in 3:
					if not ResourceLoader.exists(Y.LOOKS + "planks_%s_%d.png" % [d.look, k]): odd.append([o, k])
	ok(odd.is_empty(), "every material has its goods, its figures and its textures %s" % [odd])
	var woods: Array = Y.options("wood").keys()
	woods.sort_custom(func(a, b): return float(Y.option("wood", a).effects.get("hull", 0.0)) < float(Y.option("wood", b).effects.get("hull", 0.0)))
	var steady := true
	for i in range(1, woods.size()):
		if woods[i] == "teak": continue               # (what one pays for in teak is that it is strong for its weight)
		var a: Dictionary = Y.option("wood", woods[i - 1]).effects; var b: Dictionary = Y.option("wood", woods[i]).effects
		if float(b.get("speed", 0.0)) >= float(a.get("speed", 0.0)) and woods[i - 1] != "teak": steady = false
	ok(steady and woods[0] == "cedar" and woods[-1] == "oak", "the sturdier the wood, the slower the ship: " + ", ".join(woods))
	for id in W.ships:
		if not (W.ships[id] is Dictionary): continue
		var s: Dictionary = Y.stats(id, {"wood": "oak", "sail": "cotton"})
		var can: bool = Y.can(id, "wood")
		if can and not (float(s.hull_hp) > float(W.ships[id].hull_hp) and (float(s.turn) < float(W.ships[id].turn))): odd.append(id)
		if not can and not is_same(s, W.ships[id]): odd.append(id)
	ok(odd.is_empty(), "oak makes every planked ship stouter and slower to turn; canoes are what they are %s" % [odd])
	ok(not Y.can("canoa", "wood") and Y.can("fuchuan", "wood") and not Y.can("fuchuan", "sail") and Y.can("nau", "sail"), "no planks on a dugout, no canvas on a junk")
	# --- at Lisbon
	G.new_game()
	G.arrival = "from_town"
	change_scene_to_file("res://scenes/main.tscn")
	while not (M.ready_done and current_scene): await process_frame
	for i in 10: await process_frame
	var m = current_scene
	ok(not m.port_screen._order_btn.visible and m.port_screen._ashore_note.visible and Y.builds_at("lisbon") and not Y.builds_at("seville"), "Lisbon's yard builds to order, Seville's does not yet; and it is asked for in the yard itself (Stage 2.44)")
	var h: Array = Y.hulls("lisbon")
	ok("nau" in h and not "rowboat" in h and h[0] == "bergantim", "hulls on offer: " + ", ".join(h))
	var b := {"wood": "oak", "sail": "flax", "rope": "coir", "bottom": "lead"}
	var bill: Dictionary = Y.bill("lightCaravel", b)
	print("      bill for a light caravel in oak: ", bill, "  ", Y.quote("lightCaravel", b, false), "  ", Y.days("lightCaravel", b), " days")
	ok(bill.has("timber") and bill.has("linen") and bill.has("coir") and bill.has("lead") and bill.has("iron"), "oak, canvas, coir, lead and iron go into her")
	G.cargo["timber"] = 10.0
	G.cargo["lead"] = 500.0
	var q0: Dictionary = Y.quote("lightCaravel", b, false); var q1: Dictionary = Y.quote("lightCaravel", b, true)
	ok(int(q0.total) - int(q1.total) == 10 * Y.yard_price("timber") + int(bill.lead) * Y.yard_price("lead"), "what he brings comes off the price")
	var gold: int = G.gold
	ok(Y.order("lisbon", "lightCaravel", b, "Santa Rita", true) and G.gold == gold - int(q1.total), "ordered and paid for")
	ok(not G.cargo.has("timber") and is_equal_approx(float(G.cargo.lead), 500.0 - float(bill.lead)), "his timber and lead have gone into her")
	ok(not Y.is_ready(G.yard[0]) and Y.deliver(G.yard[0]).is_empty(), "she can't be had before her time")
	ok(Y.order("lisbon", "nau", {"wood": "cedar"}, "", false) and not Y.order("lisbon", "barca", {}, "", false), "two slips, and no third ship")
	ok(not Y.order("seville", "barca", {}, "", false), "not at Seville")
	# --- a save with ships on the slips
	SG.write(5, {"scene": "sea"}, "test")
	var d: Dictionary = SG.peek(5)
	ok(d.game.yard.size() == 2 and d.game.yard[0].name == "Santa Rita", "the slips are in the save")
	G.yard = d.game.yard
	SG.delete(5)
	# --- delivery
	G.pass_time(1440.0 * 60.0)
	ok(Y.ready_at("lisbon") == 2, "both ready in time")
	G.port_id = "seville"
	ok(Y.deliver(G.yard[0]).is_empty(), "but only where she was built")
	G.port_id = "lisbon"
	var n0: int = F.ships.size()
	var s: Dictionary = Y.deliver(G.yard[0])
	var st: Dictionary = Y.stats("lightCaravel", b)
	ok(F.ships.size() == n0 + 1 and s.name == "Santa Rita" and is_equal_approx(float(s.max_hp), float(st.hull_hp)) and float(s.hp) == float(s.max_hp), "delivered: hull %d (ordinary %d)" % [int(s.max_hp), int(W.ships.lightCaravel.hull_hp)])
	ok(F.roster()[-1].build == b and CTcount(s) >= int(F.roster()[-1].crew_sail), "with hands enough to sail her: %d" % CTcount(s))
	ok(is_equal_approx(float(s.quick), float(st.speed) / float(W.ships.lightCaravel.speed)) and float(s.quick) < 1.0, "she sails at %.3f of an ordinary one's speed in company" % float(s.quick))
	# --- his flag to her, and back
	for i in 5: await process_frame
	ok(F.take_command(F.ships.find(s)), "flag shifted to her")
	var ship = m.ship
	ok(ship.type_id == "lightCaravel" and is_equal_approx(ship.max_hp, float(st.hull_hp)) and is_equal_approx(ship.max_speed, float(st.speed)) and G.ship_name == "Santa Rita", "her figures are the flagship's")
	ok(is_equal_approx(float(ship.stats.tear), 1.0 + 0.10 - 0.15) and is_equal_approx(float(ship.stats.ground), 0.6), "her rigging and her bottom too")
	ok(looks(ship.get_node("Model")) == [true, true, true, true], "oak, lead, flax and coir are to be seen on her %s" % [looks(ship.get_node("Model"))])
	SG.write(5, {"scene": "sea"}, "test")
	d = SG.peek(5)
	SG.delete(5)
	ok(d.game.ship_build == b and d.game.ship_name == "Santa Rita" and not d.fleet[0].has("x"), "in the save")
	F.load_state(d.fleet)
	var i0: int = F.ships.size() - 1
	ok(F.take_command(i0) and G.ship_type == "barca" and G.ship_build.is_empty() and G.ship_name == "", "back to the old barca: she is an ordinary one")
	ok(is_equal_approx(float(F.ships[-1].max_hp), float(st.hull_hp)) and F.ships[-1].build == b, "and the caravel keeps what she is made of")
	F.save_state(); var fs: Array = JSON.parse_string(JSON.stringify(F.save_state()))
	F.load_state(fs)
	ok(is_equal_approx(float(F.ships[-1].max_hp), float(st.hull_hp)) and F.ships[-1].name == "Santa Rita", "after a save too")
	# --- given up, lost
	F.take_command(F.ships.size() - 1)
	m._on_ship_selected("nau")
	ok(G.ship_build.is_empty() and is_equal_approx(ship.max_hp, float(W.ships.nau.hull_hp)), "another hull from the yard is an ordinary one")
	G.ship_build = {"wood": "oak"}
	ship.configure("nau")
	ok(is_equal_approx(ship.max_hp, roundf(float(W.ships.nau.hull_hp) * 1.22)) and looks(ship.get_node("Model"))[0], "the same hull rebuilt in oak")
	G.ship_build = {}
	ship.configure("nau")
	ok(not looks(ship.get_node("Model"))[0], "and in beech again: her own planks are back")
	# --- the screen
	m.shipyard.open("lisbon")
	for t in Y.hulls("lisbon"):
		m.shipyard.choose(t)
		for p in Y.parts():
			for o in Y.options(p): m.shipyard.pick(p, o)
	await process_frame
	ok(m.shipyard.visible and m.shipyard._slips.get_child_count() == 1, "every hull in every material on the screen; one ship on the slips")
	m.shipyard._fetch(G.yard[0])
	ok(G.yard.is_empty() and F.ships[-1].type == "nau" and F.ships[-1].build == {"wood": "cedar"}, "the cedar nau fetched from it")
	m.shipyard.close()
	G.new_game()
	ok(G.yard.is_empty() and G.ship_build.is_empty(), "a new game starts with empty slips")
	print("SHIPBUILDING: ", "ALL OK" if bad == 0 else "%d BAD" % bad)
	quit(mini(bad, 1))

func CTcount(s: Dictionary) -> int:
	var n := 0
	for k in s.mix: n += int(s.mix[k])
	return n

## [planks, bottom, cloth, rope]: which of them are another's than her own.
func looks(model: Node3D) -> Array:
	var out := [false, false, false, false]
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count() if mi.mesh else 0:
			var src := mi.mesh.surface_get_material(i)
			var mt = mi.get_surface_override_material(i)
			if src == null or not (mt is ShaderMaterial): continue
			if src.resource_name == "Hull":
				out[0] = out[0] or mt.get_shader_parameter("wood") == true
				out[1] = out[1] or mt.get_shader_parameter("bottom") == true
			elif src.resource_name.begins_with("Sail_"): out[2] = out[2] or mt.get_shader_parameter("cloth") == true
			elif src.resource_name.begins_with("Rope"): out[3] = out[3] or (mt.get_shader_parameter("albedo") as Color).is_equal_approx(Color(0.60, 0.33, 0.15))
	return out
