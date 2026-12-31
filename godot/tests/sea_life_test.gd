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
			ship.speed = 36.0                                          # (eighteen knots: nobody sits)
			await process_frame
			var s: Dictionary = wl._us()
			for b: Dictionary in g.m:
				var q: Vector2 = wl._hers(s, b.p)
				if b.y > wl._rig.w and b.y < wl._rig.z and Vector2(q.x / wl._rig.x, q.y / wl._rig.y).length() < 0.93: n += 1
				if b.s == "sit": n += 1000
		if n > 0: into[id] = n
	ok("no bird flies through her sails, and none sits at eighteen knots", into.is_empty(), str(into))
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
	# (Stage 2.68) at nine knots too, and without hanging about in the air
	wl.landed = 0
	var slow_ := 0.0
	for i in 30 * 60:
		ship.speed = 18.0
		await process_frame
		for g: Dictionary in wl.groups:
			for b: Dictionary in g.m: if b.s == "land": slow_ = maxf(slow_, float(b.st))
	ok("at nine knots they still come, and straight to their perch", wl.landed > 1 and slow_ < 12.0, "%d landings, %.1f s at most" % [wl.landed, slow_])
	for g: Dictionary in wl.groups:
		for b: Dictionary in g.m:
			if b.s == "sit" and not b.spot.man.is_empty(): ok("on a man's shoulder it looks where he does", absf(angle_difference(b.h, b.spot.on.global_rotation.y)) < 0.35, "%.2f" % angle_difference(b.h, b.spot.on.global_rotation.y))
	# and on somebody else's ship
	var f_: Dictionary = M.debug_pirates_at("raider", Vector2(ship.position.x, ship.position.z) + Vector2(60, 0), ship.heading, false)
	for i in 30 * 40:
		ship.speed = 6.0
		f_.ships[0].speed = 6.0
		f_.ships[0].pos = Vector2(ship.position.x, ship.position.z) + Vector2(60, 0)
		f_.ships[0].heading = ship.heading
		await process_frame
	ok("there are places on a ship close by too", wl._spots.any(func(q): return not q.of.is_empty()), "%d of %d" % [wl._spots.filter(func(q): return not q.of.is_empty()).size(), wl._spots.size()])
	var s_: Array = wl._spots.filter(func(q): return not q.of.is_empty() and q.man.is_empty())
	if not s_.is_empty():
		var b: Dictionary = wl.groups[0].m[0]
		wl._off(b)
		b.spot = s_[0]; s_[0].who = b; b.s = "land"; b.st = 0.0
		var there := false
		for i in 30 * 14:
			ship.speed = 6.0
			f_.ships[0].speed = 6.0
			f_.ships[0].pos = Vector2(ship.position.x, ship.position.z) + Vector2(60, 0)
			await process_frame
			if b.s == "sit": there = true
		ok("and a bird that makes for one gets there", there)
	for i in 40:
		ship.speed = 34.0
		await process_frame
	ok("at seventeen knots they are off", wl.groups.all(func(g): return g.m.all(func(b): return b.s != "sit" or not b.spot.of.is_empty())))
	# ---- ropes
	var R = ship._ropes
	ship.speed = 10.0
	for i in 60: await process_frame
	var P = R.phys
	ok("her ropes are reckoned", P != null and P._R.size() == R.rope_count() and R.rope_count() > 10, "%d ropes, %d sails" % [R.rope_count(), P._S.size()])
	var most := 0.0
	var wild := 0.0
	for i in 200:
		await process_frame
		most = maxf(most, P.strain)
		for r: Dictionary in P._R:
			for q: Vector3 in r.p:
				if not q.is_finite(): wild = INF
				wild = maxf(wild, minf(q.distance_to(r.a), q.distance_to(r.b)) / maxf(maxf(0.3, float(r.link) * 8.0), (r.a as Vector3).distance_to(r.b)))
	ok("and swing, though not out of all bounds", most > 0.02 and wild < 0.7, "%.2f, at most %.2f of their length" % [most, wild])
	print("      %.1f ms on the other processor for ropes and sails, %.0f us a frame for the animals" % [P.took, wl.spent_us])
	print("SEA LIFE: " + ("ALL OK" if bad == 0 else "%d FAILED" % bad))
	quit()
