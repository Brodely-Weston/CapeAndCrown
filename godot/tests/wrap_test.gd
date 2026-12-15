extends SceneTree
## Stage 1.51: the world wraps round the globe. Every lookup must give the same answer at x and at x + one turn of the
## world, and must run on smoothly across the seam (165 W) -- heights, coast distance, the sea map, currents, the
## routing grid -- and a path planned just past the seam must come back in the asking ship's own frame.
##   godot --headless -s tests/wrap_test.gd
func _initialize() -> void:
	await process_frame
	var W = root.get_node("World")
	var M = root.get_node("Merchants")
	while not M.ready_done: await process_frame
	print("WRAP width %.0f m (%.2f degrees), x0 %.0f, terrain %d cells wide" % [W.wrap_w, W.wrap_w / W.DEG, W.x0, W.tw])
	var rng := RandomNumberGenerator.new()
	rng.seed = 1502
	var worst := 0.0
	var worst_sea := 0.0
	for i in 4000:
		var x: float = W.x0 + rng.randf() * W.wrap_w
		var z: float = W.z0 + rng.randf() * W.th * W.cell
		for k in [-1.0, 1.0, 2.0]:
			worst = maxf(worst, absf(W.height_at(x, z) - W.height_at(x + k * W.wrap_w, z)))
			worst_sea = maxf(worst_sea, (W.current_at(x, z) - W.current_at(x + k * W.wrap_w, z)).length()
				+ (W.swell_at(x, z) - W.swell_at(x + k * W.wrap_w, z)).length())
	print("PERIODIC height worst %.4f m, sea worst %.4f" % [worst, worst_sea])
	# across the seam: step east along a few latitudes and look for jumps bigger than anywhere else
	var seam: float = W.x0 + W.wrap_w
	var jumps: Array = []
	for lat in [70.0, 66.0, 60.0, 54.0, 40.0, 20.0, 0.0, -20.0, -40.0]:
		var z: float = (36.0 - lat) * W.DEG
		var big := 0.0
		var at_seam := 0.0
		var prev: float = W.height_at(seam - 600.0, z)
		var xx := seam - 600.0
		while xx < seam + 600.0:
			xx += 15.0
			var h: float = W.height_at(xx, z)
			var d := absf(h - prev)
			if absf(xx - seam) < 16.0: at_seam = maxf(at_seam, d)
			else: big = maxf(big, d)
			prev = h
		jumps.append("%.0f: seam %.2f / elsewhere %.2f" % [lat, at_seam, big])
	print("SEAM height steps (m): ", jumps)
	# the routing grid wraps
	var c1: Vector2i = M._cell_of(Vector2(W.x0 + 50.0, 78000.0))
	var c2: Vector2i = M._cell_of(Vector2(W.x0 + W.wrap_w + 50.0, 78000.0))
	print("GRID cell at x0+50 %s, one turn later %s %s" % [c1, c2, "ok" if c1 == c2 else "MISMATCH"])
	var p := PackedVector2Array([Vector2(W.x0 - 200.0, 78000.0), Vector2(W.x0 + W.wrap_w - 100.0, 78000.0), Vector2(W.x0 + 300.0, 78000.0)])
	var u: PackedVector2Array = M._unwrap_path(p, Vector2(W.x0 - 200.0, 78000.0))
	print("UNWRAP %s -> %s" % [p, u])
	# the longitude readout wraps
	print("LON at x0 %.2f, at x0 + turn - 1 m %.2f, one turn on %.2f" % [W.longitude(W.x0), W.longitude(W.x0 + W.wrap_w - 1.0), W.longitude(W.x0 + W.wrap_w + 3000.0)])
	quit()
