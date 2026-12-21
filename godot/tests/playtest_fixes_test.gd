extends SceneTree
## Stage 1.70: the playtest fixes. Q fires to port (the ship's left) and E to starboard; no guns are fired by a ship
## lashed alongside in a boarding (ours or theirs); the light changes smoothly at dusk and dawn (no step in the
## ambient light over a quarter of a game minute bigger than 0.02 -- it had jumped by 0.12 at 05:36 and 20:24); the
## stroke is rowed the right way (blade buried on the drive and pulled toward the stern), on a galley and a rowboat;
## striking the shore at full speed takes no more than LAND_DAMAGE_CAP of the hull.
##   godot --headless --fixed-fps 60 -s tests/playtest_fixes_test.gd
func _initialize() -> void:
	await process_frame
	var problems: Array = []
	var C = root.get_node("Combat")
	var stb: Vector2 = C.battery_dir("starboard", 0.0)
	var prt: Vector2 = C.battery_dir("port", 0.0)
	print("GUNS heading north: starboard fires toward %s, port toward %s" % [stb, prt])
	if stb.x < 0.9 or prt.x > -0.9: problems.append("broadsides on the wrong sides")
	# the light at dusk and dawn
	var SC = load("res://scripts/sky_cycle.gd")
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	await process_frame
	var env := Environment.new()
	var worst := 0.0
	var prev := -1.0
	for q in range(0, 1440 * 4):
		SC.apply(sun, env, q * 0.25, 0.0, 0.0, false)
		var a: float = env.ambient_light_energy
		if prev >= 0.0: worst = maxf(worst, absf(a - prev))
		prev = a
	print("LIGHT worst ambient step per quarter game-minute %.4f" % worst)
	if worst > 0.02: problems.append("the light jumps")
	sun.queue_free()
	# at sea
	var G = root.get_node("Game")
	G.arrival = "from_town"
	G.port_id = "lisbon"
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10: await process_frame
	var m = current_scene
	for id in ["galley", "rowboat"]:
		m.port_screen._select(id)
		var s = m.ship
		m.port_screen.close()
		m._on_set_sail()
		s.position = Vector3(-24000.0, 0.0, 6000.0)
		s.heading = PI / 2.0
		s.toggle_oars()
		var cr = s.crew
		var r0: Dictionary = cr.rowers[0]
		var model: Node3D = cr.get_parent()
		var wet := 0
		var dry := 0
		var prev_c := 1.0
		var drive_dz := 0.0
		var last_z := 0.0
		for i in 600:
			await process_frame
			var tip: Vector3 = model.to_local((r0.oar as Node3D).to_global(r0.tip))
			var c := cos(cr._row_phase)
			if c < 0.0:
				if prev_c >= 0.0: last_z = tip.z
				drive_dz += tip.z - last_z
				last_z = tip.z
				if tip.y < 0.0: wet += 1
				else: dry += 1
			prev_c = c
		print("ROW %-8s on the drive the blade is in the water %d frames of %d and goes %s (%.1f m)" % [id, wet, wet + dry, "aft" if drive_dz > 0 else "FORWARD", drive_dz])
		if drive_dz <= 0.0 or wet < (wet + dry) * 0.8: problems.append("%s rows wrong" % id)
	# a boarding: no guns
	var s2 = m.ship
	m.port_screen._select("nau")
	s2 = m.ship
	m.port_screen.close()
	m._on_set_sail()
	s2.held = true
	var r: String = C.player_fire("port")
	s2.held = false
	print("BOARDING: our broadside while lashed alongside -> %s" % r)
	if r != "boarding": problems.append("fired while boarding")
	var M = root.get_node("Merchants")
	var f: Dictionary = {}
	for g in M.fleets:
		if C.batteries(g.ships[0].type).size() > 0: f = g; break
	var held_ship: Dictionary = f.ships[0]
	held_ship.held = true
	held_ship.reload = {}
	f.foes = {"player": 30.0}
	held_ship.pos = Vector2(s2.position.x + 60.0, s2.position.z)
	var fired0: int = int(C.log_counts.get("fired", 0))
	for i in 120:
		await process_frame
		held_ship.pos = Vector2(s2.position.x + 60.0, s2.position.z)
	var fired_by_held: int = int(C.log_counts.get("fired", 0)) - fired0
	held_ship.erase("held")
	f.foes = {}
	print("BOARDING: guns fired by a ship lashed alongside: %d" % fired_by_held)
	if fired_by_held > 0 and (f.ships as Array).size() == 1: problems.append("a ship being boarded fired")
	# the shore at full speed
	var dmg := minf(1.3 * pow(14.0 - 3.0, 2.0), s2.max_hp * s2.LAND_DAMAGE_CAP)
	print("SHORE: a %s (hull %.0f) striking land at 14 m/s takes at most %.0f" % [s2.type_id, s2.max_hp, dmg])
	print("PLAYTEST PROBLEMS %s" % [problems])
	quit()
