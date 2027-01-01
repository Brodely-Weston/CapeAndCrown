extends SceneTree
## Stage 2.27: sailing is the same at any frame rate -- the same speed, the same turn, the same roll -- and in every weather she stays on the water: neither
## under it nor above it. Ropes stay made fast. Ships met leave wakes.  godot --headless -s tests/sailing_test.gd
var bad := 0


func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


func _run() -> void:
	await process_frame
	seed(11)
	var G: Node = root.get_node("Game")
	var W: Node = root.get_node("World")
	var We: Node = root.get_node("Weather")
	G.new_game()
	G.arrival = "sea"
	G.time_scale = 0.0
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	var s: Node = current_scene
	for i in 20: await process_frame
	s.set_process(false)
	s.npcs.set_process(false)
	W.set_process(false)
	We.set_process(false)
	var sh = s.ship
	sh.set_process(false)
	for id: String in ["barca", "nau", "galleon"]:
		sh.configure(id)
		var runs: Array = []
		for fps: int in [20, 30, 60, 144]:
			We.focus = Vector2(-12000, -2000)
			We.force(5)
			W.storm = 0.8
			W.sea_wind = Vector2(0.6, -0.8)
			W.time = 700.0
			W.wind_base = 0.4
			sh.docked = false
			sh.wrecked = false
			sh.position = Vector3(-12000, 0, -2000)
			sh.heading = -0.6          # (the wind abeam: it had been so nearly ahead that the least thing decided whether she came about)
			sh.speed = 0.0
			sh.sail = 3
			sh.sail_set = 0.0
			for v: String in ["_roll", "_roll_v", "_pitch", "_pitch_v", "_heave_v", "yaw_rate", "helm", "rudder"]: sh.set(v, 0.0)
			var dt := 1.0 / fps
			var roll := 0.0
			var gap := 0.0
			var wh := 0.0
			for i in 60 * fps:
				W.time += dt
				sh.turn_input = 1.0 if i > 20 * fps and i < 30 * fps else 0.0
				sh.sim(dt)
				roll = maxf(roll, absf(sh._roll))
				if i > 5 * fps:
					var h: PackedFloat32Array = W.hull_heights(sh.position.x, sh.position.z, sh.forward().x, sh.forward().z, sh.length * 0.4, sh.beam)
					wh = (h[0] * 2.0 + h[1] + h[2] + h[3] + h[4]) / 6.0
					gap = maxf(gap, absf(sh.position.y + 0.3 - wh))
			runs.append([sh.position, sh.speed, sh.heading, roll, gap])
		var far := 0.0
		var turn := 0.0
		var rolls: Array = runs.map(func(r): return r[3])
		for r in runs:
			far = maxf(far, Vector2(r[0].x - runs[2][0].x, r[0].z - runs[2][0].z).length())
			turn = maxf(turn, absf(angle_difference(r[2], runs[2][2])))
		var run: float = Vector2(runs[2][0].x + 12000, runs[2][0].z + 2000).length()
		ok("%s: a minute's sailing ends in the same place at 20, 30, 60 and 144 frames a second" % id, far < run * 0.05 and turn < 0.06, "%.0f m run, %.1f m apart, %.3f rad" % [run, far, turn])
		ok("%s: and she rolls as much" % id, rolls.max() - rolls.min() < 0.05 and rolls.max() > 0.03, str(rolls.map(func(r): return snappedf(rad_to_deg(r), 0.1))))
		ok("%s: she stays on the water in a gale" % id, runs.all(func(r): return r[4] < 2.2), str(runs.map(func(r): return snappedf(r[4], 0.01))))
		# the ropes
		var R = sh._ropes
		for i in 3: await process_frame
		R._process(0.016)
		var off := 0.0
		for i in R._ropes.size():
			var a: Color = R._img.get_pixel(i, 0)
			var b: Color = R._img.get_pixel(i, 1)
			off = maxf(off, Vector3(a.r, a.g, a.b).distance_to(R.global_transform.affine_inverse() * R._ropes[i].a.global_position))
			off = maxf(off, Vector3(b.r, b.g, b.b).distance_to(R.global_transform.affine_inverse() * R._ropes[i].b.global_position))
		ok("%s: her %d ropes are where they are made fast" % [id, R._ropes.size()], off < 0.06, "%.3f m" % off)
	# the wakes of others
	W.set_process(true)
	var M: Node = root.get_node("Merchants")
	var found := false
	s.npcs.set_process(true)
	s.npcs.sync_load = true
	for f in M.fleets:
		if (f.ships as Array).is_empty() or f.ships[0].state != "sail" or f.role == "escort": continue
		var p: Vector2 = f.ships[0].pos
		if W.coast_distance(p.x, p.y) < 500.0: continue
		s.rig.set_process(false)
		s.rig.cam.global_position = Vector3(p.x + 60, 30, p.y + 60)
		sh.position = Vector3(p.x + 300, 0, p.y + 300)
		for i in 240: await process_frame
		for v in s.npcs._ships.values():
			if v.get("wake") and v.wake.visible and v.wake._pts.size() > 5: found = true
		if found: break
	ok("a ship under way leaves a wake", found)
	print("SAILING TEST ", "PASSED" if bad == 0 else "FAILED (%d)" % bad)
	quit(1 if bad else 0)
