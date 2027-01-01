extends SceneTree
## The weather: its bands, the wind bent round a storm (the other way south of the line), cells that form, move and disperse about the player wherever he is, country and season, a leap across the map and the seam of it
## (Stage 2.82), and where rain is seen to fall in a town.
##   godot --headless -s tests/weather_test.gd
var bad := 0


func _initialize() -> void: _run.call_deferred()
func ok(yes: bool, what: String) -> void:
	print("ok    " if yes else "FAIL  ", what)
	if not yes: bad += 1


func _run() -> void:
	await process_frame
	var W = root.get_node("Weather"); var Wo = root.get_node("World"); var G = root.get_node("Game")
	W.process_mode = Node.PROCESS_MODE_DISABLED
	var D: float = Wo.DEG
	var at := func(lon: float, lat: float) -> Vector2: return Vector2((lon + 20.0) * D, (36.0 - lat) * D)
	W.focus = Vector2(3200, -760); W._process(0.1)
	var said: Array = []
	var last := [-1.0, -1.0]
	var rising := true
	for lvl in 6:
		W.force(lvl)
		said.append("%s %.2f" % [W.kind_name(W.local), W.local])
		rising = rising and W.kind_index(W.local) == lvl and W.rain_amount(W.local) >= last[0] and W.sea_state(W.local) >= last[1]
		last = [W.rain_amount(W.local), W.sea_state(W.local)]
	ok(rising, "six bands, each wetter and rougher than the last: %s" % [said])
	# ---- round a storm
	W.force(5)
	var c: Dictionary = W.cells[0]
	var turns: Array = []
	for lat in [40.0, -25.0]:
		c.pos = at.call(-30.0, lat)
		var t := 0.0
		for a in 8:
			var off := Vector2(cos(a * TAU / 8), sin(a * TAU / 8)) * 500.0
			var w: Vector2 = W.modify_wind(c.pos + off, 0.3, 1.0)
			t += off.normalized().cross(Vector2(-sin(w.x), -cos(w.x)))
		turns.append(snappedf(t, 0.01))
	ok(turns[0] < -0.5 and turns[1] > 0.5, "the wind goes round a storm against the clock in the north, and with it in the south %s" % [turns])
	var far: Vector2 = W.modify_wind(c.pos + Vector2(4000, 0), 0.3, 1.0)
	ok(far.is_equal_approx(Vector2(0.3, 1.0)), "and is left alone four kilometres off")
	# ---- about the player, wherever he is
	W.base_override = -1.0
	var kept_of := {}
	for where: Array in [["Lisbon", -10.5, 38.6, 60], ["Calicut in the monsoon", 74.5, 11.3, 190], ["Calicut in winter", 74.5, 11.3, 10], ["the Red Sea", 37.5, 22.0, 60], ["Malacca", 101.5, 2.5, 60], ["Chile's desert", -72.5, -22.0, 60]]:
		G.day = posmod(int(where[3]) - Wo.START_DAY_OF_YEAR, 365)
		W.focus = at.call(where[1], where[2])
		W._process(0.05)
		var near := true
		var rainy := 0.0
		var ids := {}
		var n := 0
		for step in 40000:
			W._process(1.0)
			for k: Dictionary in W.cells:
				ids[k.id] = true
				near = near and W.focus.distance_to(k.pos) < W.GONE + 50.0
			n += W.cells.size()
			if W.rain_amount(W.local) > 0.02: rainy += 1.0 / 40000.0
		ok(near and ids.size() > 5 and W.cells.size() <= W.MAX_CELLS, "%-24s wetness %.2f: %3d cells in eleven hours, %.1f about him at a time, rain on him %4.1f%% of it" % [where[0], W.wet, ids.size(), n / 40000.0, rainy * 100.0])
		kept_of[where[0]] = rainy
	var of := func(k: String) -> float: return kept_of[k]
	ok(of.call("Calicut in the monsoon") > of.call("Calicut in winter") * 2.0 and of.call("the Red Sea") < of.call("Lisbon") * 0.6 and of.call("Malacca") > of.call("Lisbon") and of.call("Chile's desert") < of.call("Lisbon") * 0.6, "wet where and when it is wet")
	# ---- across the map, and round it
	W.focus = at.call(-10.5, 38.6)
	W._process(0.05)
	var kept: Array = W.cells.filter(func(k: Dictionary) -> bool: return W.focus.distance_to(k.pos) > W.GONE)
	ok(kept.is_empty() and W.local >= 0.0 and absf(W.local - W.intensity_at(W.focus)) < 0.01, "after a leap the old weather is left behind, and the new is there at once")
	W.force(3)
	var was: Vector2 = W.cells[0].pos - W.focus
	var w0: float = W.intensity_at(W.focus)
	W.shift(Wo.wrap_w)
	W._process(0.001)
	ok(W.cells.size() == 1 and (W.cells[0].pos - W.focus).distance_to(was) < 1.0 and absf(W.intensity_at(W.focus) - w0) < 0.01, "and over the seam of the map it comes along")
	# ---- where the rain falls in a town
	var S = load("res://scripts/rain_splash.gd").new()
	root.add_child(S)
	var asked := [0]
	var level := func(q: Vector2) -> float:
		asked[0] += 1
		return 1.0 if q.x > 0.0 else NAN
	for i in 120: S.falls(1.0 / 60.0, 1.0, 1.0, Vector3(5, 0, 5), 24.0, 0.2, level, [])
	var dry := 0
	for p: Vector3 in S._places: if p.x <= 0.0 or p.distance_to(Vector3(5, 1, 5)) > 24.6: dry += 1
	ok(dry == 0 and S._places.size() == S.PLACES and asked[0] < 120 * 30, "%d places for the drops, none where it cannot rain; asked for %d in two seconds" % [S._places.size(), asked[0]])
	S.free()
	print("WEATHER: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(0 if bad == 0 else 1)
