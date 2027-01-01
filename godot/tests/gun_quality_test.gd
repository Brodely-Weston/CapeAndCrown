extends SceneTree
## Stage 2.18: what guns are made of and how they have kept. Every metal in every state has its figures, looks and pictures; better is better and rust is worse; founders sell what they can cast;
## old guns are bought, restored, fitted, sold, fired and saved as what they are; other people's guns are as such people keep them.
##   godot --headless --path godot --fixed-fps 30 -s tests/gun_quality_test.gd
var bad := 0

func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var G = root.get_node("Game"); var C = root.get_node("Combat"); var W = root.get_node("World"); var M = root.get_node("Merchants"); var L = root.get_node_or_null("Loading")
	var GU = load("res://scripts/guns.gd"); var SF = load("res://scripts/ship_fittings.gd"); var SG = load("res://scripts/ship_guns.gd")
	var D: Dictionary = GU.data()
	var S: Array = D.states.keys()
	# ---- figures
	var odd: Array = []
	var n := 0
	for k: String in D.guns:
		var b: Dictionary = GU.gun(k)
		for m: String in GU.metals_of(k):
			var last := {}
			for s: String in S:
				var id: String = GU.key(k, m, s)
				var g: Dictionary = GU.gun(id)
				n += 1
				if g.is_empty() or GU.base(id) != k or GU.metal(id) != m or GU.state(id) != s or GU.parts(GU.set_id(id, 4)) != [id, 4]: odd.append(id); continue
				if GU.picture(id) == null or not ResourceLoader.exists("res://assets/textures/guns/%s.png" % m): odd.append([id, "no looks"])
				if g.takes != b.takes or int(g.lb) != int(b.lb) or float(g.accuracy) > 0.97: odd.append([id, "changed"])
				if not last.is_empty() and not (g.damage < last.damage and g.range < last.range and g.accuracy < last.accuracy and g.reload > last.reload and g.price < last.price): odd.append([id, "no worse than the last"])
				last = g
				if GU.later(k): continue          # (lent for nothing while they are tried)
				if GU.mend_cost(GU.set_id(id, 4)) > 0 != (s != "pristine"): odd.append([id, "mending"])
				if s != "pristine" and GU.worth(GU.mended(GU.set_id(id, 4))) >= GU.worth(GU.set_id(id, 4)) + GU.mend_cost(GU.set_id(id, 4)): odd.append([id, "money for nothing"])
		var ms: Array = GU.metals_of(k)
		var poor: Dictionary = GU.gun(GU.key(k, ms[0]))
		var rich: Dictionary = GU.gun(GU.key(k, ms[-1]))
		if not (poor.damage < b.damage and b.damage < rich.damage and poor.price < b.price and b.price < rich.price and poor.range < rich.range and poor.reload > rich.reload): odd.append([k, "metals"])
	ok(odd.is_empty() and n > 300, "%d guns of every metal and state, each worse as it rusts, and dearer as the metal is better %s" % [n, odd.slice(0, 5)])
	ok(GU.gun("saker:steeled").is_empty() and GU.gun("saker:bronze").is_empty() and GU.gun("saker:cheese").is_empty() and GU.parts("gun:saker:rusty") == ["", 0] and GU.gun("bombard:rusty").name == "Rusty wrought-iron bombard" and GU.gun("saker:royal:worn").name == "Worn royal saker", "no nonsense; names: %s, %s, %s" % [GU.gun("bombard:fine:ruined").name, GU.gun("falconet:rusty").name, GU.gun("berco:leaded:worn").name])
	print("      a royal saker: ", GU.figures("saker:royal"), " (", GU.make_effects("saker:royal"), "); a corroded one: ", GU.figures("saker:rusty"), " (", GU.make_effects("saker:rusty"), ")")
	ok(GU.metals_at(W.port_by_id("lisbon"), "saker").size() == 5 and GU.metals_at({"kind": "village"}, "saker") == ["leaded", "bronze"], "a capital's founders have every metal, a village's two")
	# ---- other people's
	var sum := {}
	for r: String in ["pirate", "trade", "patrol"]:
		var f := {"role": r, "ships": []}
		var worth := 0.0
		M.fleets.append(f)
		for u in 150:
			var s := {"type": "nau", "uid": 1000 + u}
			f.ships.append(s)
			var fit: Dictionary = GU.fit_out(s)
			var st: Dictionary = {}
			for c in fit.cannon: if c != "": st[GU.state(GU.parts(c)[0])] = true
			if st.size() != 1: odd.append([r, fit.cannon])
			worth += float(GU.data().states[st.keys()[0]].price) / 150.0
		M.fleets.erase(f)
		sum[r] = snappedf(worth, 0.01)
	ok(odd.is_empty() and sum.pirate < sum.trade and sum.trade < sum.patrol, "corsairs' guns are the worst kept, patrols' the best: %s %s" % [sum, odd.slice(0, 4)])
	ok(GU.fit_out({"type": "nau", "uid": 1, "guns_new": true}).cannon.all(func(c): return c == "" or GU.key(GU.base(GU.parts(c)[0])) == GU.parts(c)[0]), "straight from the founder they are ordinary, and new")
	# ---- in port
	G.new_game()
	ok(GU.sets(G.fittings)[0].kind == "berco:worn", "the barca's old swivels are worn: %s" % GU.make_effects("berco:worn"))
	G.arrival = "from_town"
	change_scene_to_file("res://scenes/main.tscn")
	while not (M.ready_done and current_scene and (L == null or not L.active)): await process_frame
	for i in 10: await process_frame
	var m = current_scene
	var ps = m.port_screen
	G.gold = 1000000
	ps._port = W.port_by_id("lisbon")
	var gold: int = G.gold
	ok(ps.mend_guns("gun:berco:worn:4", 0) and GU.sets(SF.of(-1))[0].kind == "berco" and gold - G.gold == GU.mend_cost("gun:berco:worn:4"), "restored aboard, for %d" % (gold - G.gold))
	ok(not ps.mend_guns("gun:berco:4", 0), "what is as new needs nothing")
	ps._select("nau")
	ok(ps.buy_guns("saker:royal", 4) and SF.of(-1).cannon[0] == "gun:saker:royal:4", "a royal set is bought and fitted")
	ok(not ps.buy_guns("saker:rusty", 4) and not ps.buy_guns("saker:steeled", 4), "nobody sells rust as new, or bronze of steel")
	ps._port = W.ports.filter(func(p): return p.kind == "village" and not GU.sold_at(p).is_empty())[0]
	ok(not ps.buy_guns(GU.key(GU.sold_at(ps._port)[0], GU.metals_of(GU.sold_at(ps._port)[0])[-1]), 2), "a village has no such metal")
	ps._port = W.port_by_id("lisbon")
	var lots := 0
	for month in 24: lots += GU.old_at(ps._port, month).size()
	var old: Array = ps.old_guns()
	ok(lots > 30 and not old.is_empty() and old.all(func(id): return GU.state(GU.parts(id)[0]) != "pristine" and GU.price(id) < GU.price(GU.mended(id))), "old guns in the yard: %s" % [old.map(func(id): return "%s for %d (%d restored)" % [GU.component(id).name, GU.price(id), GU.price(id) + GU.mend_cost(id)])])
	SF.of(-1).cannon[1] = "gun:falconet:2"; SF.of(-1).cannon[2] = "gun:falconet:2"
	ok(ps.buy_old(0) and int(G.components.get(old[0], 0)) == 1 and not ps.buy_old(0), "bought once, and gone")
	var stored: String = old[0]
	gold = G.gold
	ok(ps.mend_guns(stored) and not G.components.has(stored) and int(G.components.get(GU.mended(stored), 0)) >= 1 and G.gold < gold, "restored in store: %s" % GU.component(GU.mended(stored)).name)
	ok(ps.sell_guns(GU.mended(stored)), "and sold")
	G.day = 31
	ok(ps.old_guns().size() == GU.old_at(ps._port, 1).size() and not ps.old_guns().has(""), "next month there is another lot")
	G.day = 0
	# ---- on deck, and fired
	SF.of(-1).cannon[0] = "gun:saker:royal:4"
	SF.of(-1).cannon[1] = "gun:saker:ruined:2"
	SF.of(-1).cannon[2] = "gun:bombard:rusty:4"
	G.shot = {"iron": 100, "lead": 100, "stone": 100}
	ps.close()
	m._on_set_sail()
	for i in 5: await process_frame
	m.ship.show_guns()
	var guns = SG.of("player")
	ok(guns.count() == 10 and guns.find_children("Guns_*", "", false, false).size() >= 3, "ten guns on her deck, three sorts")
	var seen := {}
	for mm in guns.find_children("Guns_*", "", true, false):
		for i in mm.multimesh.mesh.get_surface_count():
			var t = mm.multimesh.mesh.surface_get_material(i).get_shader_parameter("albedo_texture")
			if t and t.resource_name != "": seen[t.resource_name] = true
	ok(seen.has("royal_pristine") and seen.has("bronze_ruined") and seen.has("iron_rusty"), "their looks: %s" % [seen.keys()])
	for k in ["saker", "saker:royal", "saker:ruined"]: print("      %s at 150 m: %.2f" % [k, C.chance(k, "iron", 150.0)])
	ok(C.chance("saker:royal", "iron", 150.0) > C.chance("saker", "iron", 150.0) and C.chance("saker", "iron", 150.0) > C.chance("saker:ruined", "iron", 150.0) and C.chance("saker:royal", "iron", 240.0) > 0.0 and C.chance("saker", "iron", 240.0) == 0.0, "the better gun strikes oftener, and reaches further")
	ok(C.player_fire("port") == "fired", "she fires")
	var left: Array = C.preview("port", C.battery_dir("port", m.ship.heading)).pieces.map(func(p): return p.loads_in)
	ok(left[0] < left[1], "and the royal set is loaded sooner: %s s" % [left])
	for i in 60: await process_frame
	m.fittings_panel.open()
	await process_frame
	ok(m.fittings_panel._guns.text.contains("Royal saker"), m.fittings_panel._guns.text)
	m.fittings_panel.close()
	# ---- saved
	var SV = load("res://scripts/save_game.gd")
	var keep := FileAccess.get_file_as_string(SV.path(5)) if SV.exists(5) else ""
	SV.write(5, m.save_state(), "test")
	var d: Dictionary = SV.peek(5)
	ok(d.game.fittings.cannon[0] == "gun:saker:royal:4" and d.game.old_guns.has("lisbon"), "saved")
	if keep == "": SV.delete(5)
	else: FileAccess.open(SV.path(5), FileAccess.WRITE).store_string(keep)
	print("GUN QUALITY: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)
