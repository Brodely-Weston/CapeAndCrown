extends SceneTree
## Stage 2.56: whales and dolphins keep out of ships' hulls, birds out of their sails; under seven knots birds come and sit on her yards, her top and her people, and over it they go; and her ropes swing.
##   godot --headless --path godot --fixed-fps 30 -s tests/sea_life_test.gd      (TYPE=nau)
var bad := 0
func _initialize() -> void: _run.call_deferred()
func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])

func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game"); var M: Node = root.get_node("Merchants"); var W: Node = root.get_node("World"); var L: Node = root.get_node_or_null("Loading")
	G.new_game()
	G.ship_type = OS.get_environment("TYPE") if OS.has_environment("TYPE") else "nau"
	G.arrival = "from_town"
	change_scene_to_file("res://scenes/main.tscn")
	while not (M.ready_done and current_scene and (L == null or not L.active)): await process_frame
	for i in 20: await process_frame
	var m: Node = current_scene
	var ship: Node3D = m.ship
	if ship.docked: m.set_sail() if m.has_method("set_sail") else ship.set("docked", false)
	ship.docked = false
	var sea := Vector2(W.port_by_id("lisbon").dock[0] - 5200.0, W.port_by_id("lisbon").dock[1] + 2600.0)
	ship.position = Vector3(sea.x, 0, sea.y)
	G.minutes = 700.0
	var wl = m.wildlife
	wl.quiet = false
	for i in 30: await process_frame
	wl.groups.clear()
	# ---- what swims, in her way
	var model: Node3D = ship.get_node("Model")
	var worst := {}
	var saw := {}
	for id: String in wl.D.sea:
		if not wl.D.sea[id].act in ["pod", "leapers", "whale", "shark", "drift", "heads"]: continue
		wl.groups.clear()
		var f := Vector2(-sin(ship.heading), -cos(ship.heading))
		var g: Dictionary = wl.make(id, Vector2(ship.position.x, ship.position.z) + f * (float(ship.length) * 0.5 + 25.0))
		g.film = true
		for a: Dictionary in g.m: if g.act == "whale": a.s = "up"; a.n = 5; a.blown = 0; a.st = 3.0
		var deep := 0.0
		for i in 240:
			ship.speed = 12.0
			await process_frame
			var s: Dictionary = wl._us()
			for a: Dictionary in g.m:
				if a.s in ["under", "gone"] or g.act == "line": continue
				var q: Vector2 = wl._hers(s, a.p)
				deep = maxf(deep, wl._half(s, q.y) - absf(q.x))
		saw[id] = true
		if deep > 0.05: worst[id] = snappedf(deep, 0.01)
	ok("nothing swims through her", worst.is_empty(), "%d kinds of meeting; %s" % [saw.size(), worst])
	# ---- birds and canvas
	wl._spots_of = null
	wl._look_for_spots()
	ok("there are places to perch", wl._spots.size() > 8, "%d; her rig %.1v" % [wl._spots.size(), wl._rig])
	var into := {}
	for id: String in wl.D.birds:
		wl.groups.clear()
		var g: Dictionary = wl.make(id, Vector2(ship.position.x + 30.0, ship.position.z + 20.0), "birds")
		g.film = true
		g.e.day = false
		var n := 0
		for i in 400:
			ship.speed = 18.0                                          # (nine knots: nobody sits)
			await process_frame
			var s: Dictionary = wl._us()
			for b: Dictionary in g.m:
				var q: Vector2 = wl._hers(s, b.p)
				if b.y > wl._rig.w and b.y < wl._rig.z and Vector2(q.x / wl._rig.x, q.y / wl._rig.y).length() < 0.93: n += 1
				if b.s == "sit": n += 1000
		if n > 0: into[id] = n
	ok("no bird flies through her sails, and none sits at nine knots", into.is_empty(), str(into))
	# ---- slower, they come aboard
	wl.groups.clear()
	wl.landed = 0
	for k in 3:
		var g: Dictionary = wl.make("gulls", Vector2(ship.position.x + 30.0, ship.position.z + 20.0), "birds")
		g.film = true
		g.life = 1e6
	var sat := {}
	var from := ship.position
	var off := 0.0
	var together := 0
	for i in 30 * 90:
		ship.speed = 8.0
		await process_frame
		var now := 0
		for g: Dictionary in wl.groups:
			for b: Dictionary in g.m:
				if b.s == "sit":
					now += 1
					sat["a sailor" if not b.spot.man.is_empty() else String(b.spot.on.name).get_slice("_", 0)] = true
					off = maxf(off, Vector3(b.p.x, b.y, b.p.y).distance_to(wl._spot_at(b.spot)))
		together = maxi(together, now)
	print("      she has gone %.0f m" % from.distance_to(ship.position))
	ok("at four knots they come and sit", wl.landed > 2, "%d landings, %d at once, on %s" % [wl.landed, together, sat.keys()])
	ok("and stay where they sit", off < 0.6, "%.2f m" % off)
	for i in 40:
		ship.speed = 17.0
		await process_frame
	ok("at eight knots and a half they are off", wl.groups.all(func(g): return g.m.all(func(b): return b.s != "sit")))
	# ---- ropes
	var R = ship._ropes
	ok("her ropes swing", R.swing and R._s.size() == R.rope_count() and R.rope_count() > 10, "%d ropes" % R.rope_count())
	var most := 0.0
	var wild := 0.0
	for i in 200:
		await process_frame
		most = maxf(most, R.moved)
		for k in R._s.size(): if not R._s[k].is_finite(): wild = INF
		for k in R._s.size(): wild = maxf(wild, R._s[k].length() / maxf(0.3, float(R._ropes[k].rest)))
	ok("and not out of all bounds", most > 0.05 and wild < 0.6, "%.2f m from rest on the whole, at most %.2f of their length" % [most, wild])
	var t0 := Time.get_ticks_usec()
	for i in 100: R._swing(0.016)
	print("      %.0f us a frame for the ropes, %.0f for the animals" % [(Time.get_ticks_usec() - t0) / 100.0, wl.spent_us])
	print("SEA LIFE: " + ("ALL OK" if bad == 0 else "%d FAILED" % bad))
	quit()
