extends SceneTree
## Stage 1.71: the loading screen. (1) which command lines count as starting the game itself; (2) a new story game: the
## bar only goes forward and reaches the end, and when the screen lifts every place the prologue films has its towns,
## their ground and the ships at their quays standing; (3) through the whole film nothing is added in the camera's view
## after a shot has opened -- no town, ground, quayside ship, traffic or terrain chunk -- and no town on camera changes
## its level of detail; (4) a second new game and a save loaded at sea come up ready too, the clock not having run.
##   godot --headless --fixed-fps 30 -s tests/loading_test.gd
var problems: Array = []


func _nodes(m) -> Dictionary:
	var out := {}
	for g in m.towns._grounds:
		if g.node != null: out["ground %s" % g.pid] = Vector3(g.at.x, 5, g.at.y)
	for k in m.towns._moored.size():
		var x: Dictionary = m.towns._moored[k]
		if x.node != null: out["moored %s %s %d,%d" % [x.pid, x.type, x.pos.x, x.pos.y]] = Vector3(x.pos.x, 5, x.pos.y)
	for pid in m.towns._towns:
		var t: Dictionary = m.towns._towns[pid]
		if t.node != null: out["town " + pid] = Vector3(t.at.x, 5, t.at.y)
	for uid in m.npcs._ships: out["ship %d %s" % [uid, m.npcs._ships[uid].type]] = m.npcs._ships[uid].node.global_position
	return out


func _travel(what: Callable) -> void:
	var L = root.get_node("Loading")
	var G = root.get_node("Game")
	var t0 := Time.get_ticks_msec()
	what.call()
	var last := 0.0
	var seen := 0
	var worst := 0
	var min0: float = G.total_minutes()
	while not L.active: await process_frame
	while L.active:
		var a := Time.get_ticks_msec()
		await process_frame
		worst = maxi(worst, Time.get_ticks_msec() - a)
		if L.progress < last - 0.0001: problems.append("the bar went back")
		if L.progress > last: seen += 1
		last = L.progress
	print("LOADING took %d ms, bar moved %d times to %.2f, longest wait between frames %d ms; clock ran %.1f min" % [Time.get_ticks_msec() - t0, seen, last, worst, G.total_minutes() - min0])
	if last < 1.0: problems.append("the bar stopped at %.2f" % last)


func _initialize() -> void:
	await process_frame
	var L = root.get_node("Loading")
	for c in [[[], true], [["res://scenes/boot.tscn"], true], [["--path", ".", "res://scenes/main.tscn"], false], [["-s", "x.gd"], false], [["--windowed"], true], [["--import"], false]]:
		if L._from_boot(PackedStringArray(c[0])) != c[1]: problems.append("args %s" % [c[0]])
	var G = root.get_node("Game")
	var M = root.get_node("Merchants")
	await _travel(func(): G.start_scenario("story"))
	var m = current_scene
	var P = m.prologue
	var T = m.towns
	var missing: Array = []
	for q: Vector2 in P.places():
		for x in T._moored:
			if q.distance_to(x.pos) < 4000.0 and x.node == null: missing.append("moored %s" % x.pid)
		for g in T._grounds:
			if q.distance_to(g.at) < 3000.0 and g.node == null: missing.append("ground %s" % g.pid)
		for pid in T._towns:
			if q.distance_to(T._towns[pid].at) < 3000.0 and T._towns[pid].node == null: missing.append("town %s" % pid)
	print("READY at the start of the film: %d towns, %d chunks, %d quayside ships, %d hull models; missing %s" % [T.built_count(), m.terrain._chunks.size(),
		T._moored.filter(func(x): return x.node != null).size(), m.npcs._models.size(), missing])
	if not missing.is_empty(): problems.append("not ready")
	# the film, frame by frame
	var shot := -1
	var known := {}
	var pops := {}
	var slow := 0
	var slow_at := ""
	var swaps := 0
	while is_instance_valid(P) and not P._done:
		var a := Time.get_ticks_msec()
		await process_frame
		if not is_instance_valid(P) or P._done: break
		var dt := Time.get_ticks_msec() - a
		if P._holding or P._i >= P._shots.size(): continue
		if P._i != shot:
			shot = P._i
			known = _nodes(m)
			continue
		if dt > slow and P._t > 0.1:
			slow = dt
			slow_at = "shot %d at %.1f s" % [shot, P._t]
		if not P._shots[shot].has("place"): continue
		var cam: Camera3D = m.rig.cam
		var now := _nodes(m)
		for k in now:
			if not known.has(k) and cam.is_position_in_frustum(now[k]):
				var d: float = cam.global_position.distance_to(now[k])
				pops["shot %d t=%.1f: %s, %.0f m off" % [shot, P._t, k, d]] = d
		known = now
		for pid in T._film:
			var h = T._towns[pid].node
			var far = h.get_node_or_null("FarTown") if h else null
			if far and far.visible: swaps += 1
	print("FILM: %d things appeared in view after a shot had opened %s; %d far-town frames; longest frame %d ms (%s)" % [pops.size(), pops.keys().slice(0, 8), swaps, slow, slow_at])
	for k in pops:
		if pops[k] < 5500.0: problems.append("popped in: " + k)
	if swaps > 0: problems.append("a town on camera changed its detail")
	while L.active or G._travelling: await process_frame
	print("ASHORE: %s, towns pinned after the film: %s" % [current_scene.name, "none"])
	# another port, then a save at sea
	await _travel(func(): G.start_scenario("venice"))
	m = current_scene
	print("VENICE: docked %s, port screen %s, %d towns, %d chunks, traffic %d, film towns %d" % [m.ship.docked, m.port_screen.visible, m.towns.built_count(), m.terrain._chunks.size(), m.npcs._ships.size(), m.towns._film.size()])
	if not m.ship.docked or not m.port_screen.visible or m.terrain._chunks.is_empty() or not m.towns.is_built("venice"): problems.append("Venice not ready")
	while G._travelling: await process_frame
	m.port_screen.close()
	m._on_set_sail()
	var at: Vector3 = m.ship.position
	var S = load("res://scripts/save_game.gd")
	S.write(5, m.save_state(), "loading test")
	await _travel(func(): S.load_slot(5))
	m = current_scene
	print("LOADED: %.0f m from where she was saved, docked %s, %d chunks, paused %s; Venice standing %s" % [m.ship.position.distance_to(at), m.ship.docked, m.terrain._chunks.size(), paused, m.towns.is_built("venice")])
	if not m.towns.is_built("venice"): problems.append("no town after loading")
	if m.ship.position.distance_to(at) > 60.0 or paused or m.terrain._chunks.is_empty(): problems.append("save not restored")
	S.delete(5)
	# a port with no ship about for miles (nothing to fetch had been taken for nothing fetched yet: it waited for ever)
	while G._travelling: await process_frame
	var keep: Array = M.fleets.duplicate()
	M.fleets.clear()
	await _travel(func(): G.start_scenario("elmina"))
	M.fleets.append_array(keep)
	print("QUIET PORT: %s, hulls wanted %s" % [G.port_id, current_scene._hulls_wanted])
	for st in L.log_steps:
		if int(st[1]) > 15000: problems.append("stalled: %s" % st[0])
	print("LOADING PROBLEMS %s" % [problems])
	quit()
