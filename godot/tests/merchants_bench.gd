extends SceneTree
## Frame cost of the merchant simulation at the game's own frame rate (60 steps a second), with the player's
## view at a port (Lisbon by default; TW_BENCH_PORT to change). Prints ms per frame and how the fleets are held.
##   godot --headless -s tests/merchants_bench.gd
func _initialize() -> void:
	await process_frame
	await process_frame
	var M = root.get_node("Merchants")
	var W = root.get_node("World")
	var G = root.get_node("Game")
	if OS.has_environment("TW_BENCH_PORT"):
		G.port_id = OS.get_environment("TW_BENCH_PORT")
	while not M.ready_done:
		await process_frame
	# settle, then measure
	var a0: int = M.astar_calls
	var am0: float = M.astar_ms
	var pm0: float = M.pick_ms
	var pc0: int = M.pick_calls
	for i in 300: M._process(1.0 / 60.0)
	var t0 := Time.get_ticks_usec()
	var worst := 0.0
	for i in 1800:
		var t1 := Time.get_ticks_usec()
		M._process(1.0 / 60.0)
		worst = maxf(worst, (Time.get_ticks_usec() - t1) / 1000.0)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / 1800.0
	var ships := 0
	var abstract := 0
	for f in M.fleets:
		ships += (f.ships as Array).size()
		if f.get("abstract", false): abstract += 1
	print("BENCH %d fleets, %d ships, %d abstract: %.2f ms/frame (worst %.1f ms)" % [M.fleets.size(), ships, abstract, ms, worst])
	print("ASTAR %d calls %.0f ms; picks %d, %.0f ms" % [M.astar_calls - a0, M.astar_ms - am0, M.pick_calls - pc0, M.pick_ms - pm0])
	quit()
