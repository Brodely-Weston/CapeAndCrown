extends SceneTree
## Stage 2.63: a wreck found, raised, towed, brought into port, left there, taken out again, restored and in the fleet.
##   godot --headless --path godot --fixed-fps 30 -s tests/wrecks_test.gd          (--pics=/tmp/dir with a screen: pictures)

var bad := 0


func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var W: Node = root.get_node("World")
	var F: Node = root.get_node("Fleet")
	var Wr: GDScript = load("res://scripts/wrecks.gd")
	var WV: GDScript = load("res://scripts/wreck_view.gd")
	var pics := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--pics="): pics = a.substr(7)
	G.new_game()
	var kinds := {}
	for w: Dictionary in G.wrecks: kinds[Wr.size_name(w.type)] = kinds.get(Wr.size_name(w.type), 0) + 1
	ok("a new game lays wrecks off the coasts", G.wrecks.size() >= 35, "%d: %s" % [G.wrecks.size(), kinds])
	for key: String in Wr.data().named:
		var mine: Array = G.wrecks.filter(func(w: Dictionary) -> bool: return w.key == key)
		ok("the %s lies off %s" % [Wr.data().named[key].name, Wr.data().named[key].near], mine.size() == 1)
	ok("sizes: a barca small, a caravel medium, a nau large, a great ship massive", [Wr.size_name("barca"), Wr.size_name("caravelaRedonda"), Wr.size_name("nau"), Wr.size_name("greatShip")] == ["small", "medium", "large", "massive"])
	G.ship_type = "nau"
	G.ship_hp = -1.0
	G.fittings = {}
	G.crew_mix = {}
	G.gold = 400000
	G.port_id = "lisbon"
	G.wrecks = []
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await physics_frame
	var m: Node = current_scene
	var s: Node3D = m.ship
	var V: Node3D = m.wrecks
	m.port_screen.close()
	m._on_set_sail()
	# ---- one off the coast, in water where she can lie
	var p: Dictionary = W.port_by_id("lisbon")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var at: Vector2 = Wr._site(p, "caravelaRedonda", 300.0, 1500.0, rng)
	ok("there is a place for one off Lisbon", at != Vector2.INF, str(at))
	var w: Dictionary = Wr.add("caravelaRedonda", at, 0.6)
	s.position = Vector3(at.x + 14.0, 0, at.y + 4.0)
	s.heading = 0.0
	s.speed = 0.0
	for i in 60: await physics_frame
	ok("she is seen from the ship, and marked", w.known)
	ok("she is offered to be raised", V.prompt().begins_with("F  —  Raise"), V.prompt())
	V.act()
	ok("but not without the tackle for it", V.raising.is_empty())
	G.fittings = {}
	root.get_node("Game").fittings = {"special": ["eq_salvage"]}
	ok("(he has it now)", Wr.has_tackle())
	var big: Dictionary = Wr.add("greatShip", at + Vector2(2000, 0), 0.0)
	ok("nor a ship of a greater size than his own", Wr.why_not_raise(big) != "", Wr.why_not_raise(big))
	V.act()
	ok("the cables go down", not V.raising.is_empty())
	for i in 60 * 16:
		s.speed = 0.0
		await physics_frame
		if pics != "" and i == 560: await _shot(pics + "/1_raising.png", s, V, w)
	ok("she is up, and in tow", w.state == "tow" and V.raising.is_empty())
	ok("the fleet has no ship more for it", F.ships.is_empty())
	# ---- on the rope
	var L := float(W.ships[w.type].length)
	var least := INF
	var most := 0.0
	var free_run := 0.0
	W.wind_base = 0.0
	for i in 60 * 60:
		s.sail = 3
		await physics_frame
		if i > 1500: free_run = maxf(free_run, s.speed)
		var d: float = V.apart(w.pos, Vector2(-sin(w.heading), -cos(w.heading)), L)[0] - (s.beam + float(W.ships[w.type].beam)) * 0.5
		least = minf(least, d)
		most = maxf(most, d)
		if i == 2000: s.helm = 1.0
		if i > 2000 and i < 2500: s.rudder = 1.0
		if pics != "" and i == 1900: await _shot(pics + "/2_tow.png", s, V, w)
	ok("she follows at the length of the rope", least > 0.5 and most < Wr.rope(w) + 10.0, "%.1f .. %.1f m between them; rope %.1f m" % [least, most, Wr.rope(w)])
	ok("it costs him way", s.tow_drag < 0.75, "%.0f%% of it left; %.1f of %.1f" % [s.tow_drag * 100.0, free_run, s.max_speed])
	# ---- into port, and out
	m._enter_port(p)
	ok("in port she lies in the harbour", w.state == "port" and w.port == "lisbon" and Wr.in_tow().is_empty())
	ok("in water, clear of the ship", W.height_at(w.pos.x, w.pos.y) < -1.0 and (w.pos as Vector2).distance_to(Vector2(s.position.x, s.position.z)) > (L + s.length) * 0.5, "%.0f m off" % (w.pos as Vector2).distance_to(Vector2(s.position.x, s.position.z)))
	m.port_screen.close()
	m._on_set_sail()
	ok("he may sail without her", w.state == "port")
	m._enter_port(p)
	ok("or have her in tow again", Wr.take_out(w) == "" and w.has("goes"))
	m.port_screen.close()
	m._on_set_sail()
	var here := Vector2(s.position.x, s.position.z)
	ok("all of it lies in open water when he leaves", w.state == "tow" and WV.clear(w.pos, w.heading, L, 5.0) and WV.clear(here, s.heading, s.length, s.beam), "%.0f m of ship, rope and wreck" % ((w.pos as Vector2).distance_to(here) + (L + s.length) * 0.5))
	if pics != "": await _shot(pics + "/3_leaving.png", s, V, w)
	var lost := 0
	for id: String in ["antwerp", "venice", "bergen", "conwy", "dublin", "ceuta", "calicut", "macau", "mombasa", "stockholm", "santo_domingo", "alexandria"]:
		var q: Dictionary = W.port_by_id(id)
		if q.is_empty(): continue
		m._enter_port(q)
		if m._current_port.id != id: continue
		m.port_screen.close()
		Wr.take_out(w)
		m._on_set_sail()
		if not (w.state == "tow" and WV.clear(w.pos, w.heading, L, 5.0) and WV.clear(Vector2(s.position.x, s.position.z), s.heading, s.length, s.beam)):
			lost += 1
			print("      cramped: ", id)
	ok("and so in a dozen other ports", lost <= 1, "%d where it doesn't" % lost)
	# ---- the yard
	m._enter_port(p)
	m.port_screen.close()
	var q := Wr.quote(w) as Dictionary
	ok("to restore her is cheaper than to build her, and quicker", int(q.ducats) < int(q["new"]) * 0.65 and int(q.days) < load("res://scripts/shipwright.gd").days(w.type, {}), str(q))
	var before: int = G.gold
	ok("he pays, and she goes on the slip", Wr.restore(w) and w.state == "yard" and G.gold == before - int(q.ducats), Wr.why_not_restore(w))
	ok("she isn't ready the same day", Wr.fetch(w).is_empty())
	var kept: Array = Wr.save_state()
	Wr.load_state(JSON.parse_string(JSON.stringify(kept)))
	w = Wr.by_id(int(w.id))
	ok("a save keeps her", w.state == "yard" and w.pos is Vector2)
	G.day += int(q.days)
	var got: Dictionary = Wr.fetch(w)
	ok("and then she is a ship of his fleet", not got.is_empty() and F.ships.size() == 1 and float(got.hp) > 0.0, str(load("res://scripts/renown.gd") != null))
	ok("and no wreck any more", Wr.by_id(int(w.id)).is_empty())
	var tale: String = ""
	Wr.new_game()
	tale = Wr.hearsay("southampton")
	ok("a tavern keeper knows of the one off his port", tale != "", tale)
	print("WRECKS: %d failed" % bad)
	quit(1 if bad > 0 else 0)


func _shot(path: String, s: Node3D, V: Node3D, w: Dictionary) -> void:
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.far = 4000.0
	var mid := (s.position + Vector3(w.pos.x, 0, w.pos.y)) * 0.5
	cam.global_position = mid + Vector3(38, 20, 24)
	cam.look_at(mid + Vector3(0, 2, 0))
	cam.make_current()
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	cam.queue_free()
