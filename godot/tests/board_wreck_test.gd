extends SceneTree
## Stage 1.64: nobody boards a ship that has gone down.
##  1. The player lies alongside a hostile trader that has just been rammed and sunk: there is no prompt, B does
##     nothing, and a direct start() is refused.
##  2. A corsair crew bent on boarding the player (boarders set, alongside) when the player's ship is rammed and
##     wrecked: the corsairs give up boarding, no fight starts, and they don't steer alongside the wreck.
##  3. A boarding under way when the boarded ship sinks: the lines part ("abandoned").
##   godot --headless -s tests/board_wreck_test.gd
func _initialize() -> void:
	await process_frame
	var G = root.get_node("Game")
	var M = root.get_node("Merchants")
	G.arrival = "from_town"
	G.port_id = "lisbon"
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10: await process_frame
	var m = current_scene
	var B = m.boarding
	var problems: Array = []
	var sea := Vector2(6200.0, -1500.0)
	m.port_screen._select("nau")
	var s = m.ship
	s.set_crew_mix({"veteran": 60})
	m.port_screen.close()
	m._on_set_sail()
	s.position = Vector3(sea.x, 0.0, sea.y)
	s.heading = 0.0
	s.speed = 0.0
	s.sail = 0
	# --- 1. a sunk prize alongside
	var f: Dictionary = M.debug_fleet_from("lisbon", "coastal", 1, true)
	var t: Dictionary = f.ships[0]
	t.heading = 0.0
	t.speed = 0.0
	t.pos = sea + Vector2(float(s.beam) * 0.5 + float(t.B) * 0.5 + 3.0, 0.0)
	f.foes["player"] = 999.0
	t.held = true
	for i in 30: await process_frame
	t.erase("held")
	t.speed = 0.0
	for i in 3: await process_frame
	print("WRECK 1 afloat: prompt '%s'" % B.prompt())
	if not B.prompt().begins_with("B "): problems.append("no prompt alongside a live enemy (test setup)")
	# 3. (first) a boarding under way when she sinks: the lines part
	B.try_board()
	for i in 20: await process_frame
	var was_active: bool = B.active
	M.damage_ship(t, float(t.hp) + 10.0, "collision")
	for i in 5: await process_frame
	print("WRECK 3: boarding began %s; she sinks mid-boarding -> phase %s outcome %s" % [was_active, B.phase, B.outcome])
	if not was_active or B.outcome != "abandoned": problems.append("boarding not abandoned when she sank")
	while B.active: await process_frame
	for i in 3: await process_frame
	var why: String = B.try_board()
	B.start(true, f, t)
	print("WRECK 1 sunk: state %s, prompt '%s', try_board '%s', active after start() %s" % [t.state, B.prompt(), why, B.active])
	if B.prompt().begins_with("B "): problems.append("board prompt on a sunk ship")
	if B.active: problems.append("boarding started on a sunk ship")
	M.fleets.erase(f)
	# --- 2. corsairs ready to board, then we are wrecked
	var pf: Dictionary = M.debug_pirates_at("fusta", Vector2(sea.x + 410.0, sea.y), 0.0, true)
	var ps: Dictionary = pf.ships[0]
	ps.pos = sea + Vector2(float(s.beam) * 0.5 + float(ps.B) * 0.5 + 2.5, 0.0)
	ps.heading = 0.0
	ps.speed = 0.0
	ps.mix = {"veteran": 200}
	s.set_crew_mix({"novice": 6})
	pf.mode = "fight"
	pf.target = "player"
	pf.board_cd = 0.0
	ps.held = true
	B._cd.clear()
	var started0: int = int(B.log_counts.get("started", 0))
	pf.boarders = true
	s.apply_damage(s.hp + 1.0)
	B._npc_think()
	print("WRECK 2: player wrecked %s, corsairs boarders %s" % [s.wrecked, pf.get("boarders", false)])
	if pf.get("boarders", false): problems.append("corsairs still mean to board the wreck")
	ps.erase("held")
	for i in 120: await process_frame
	print("WRECK 2: boarding active %s, started since %d" % [B.active, int(B.log_counts.get("started", 0)) - started0])
	if B.active or int(B.log_counts.get("started", 0)) > started0: problems.append("a boarding began against the wreck")
	print("WRECK PROBLEMS %s" % [problems])
	quit()
