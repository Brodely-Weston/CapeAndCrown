extends SceneTree
## Stage 2.39: finds each pirate lair (the table below) a place on the coast near where it is meant to be, and writes data/lairs.json for scripts/lairs.gd: low, fairly level ground by the
## shore, out of the way of every port, with deep water close to.
##   godot --headless --path godot -s ../tools/world/place_lairs.gd
# id, name, lat, lon, haunts (ports off which its people hunt -> weight; {} = those of Merchants.LAIRS nearest to it), ships of its own (what stands in for the corsairs' usual ones), what is known of it
const EAST := {"barca": "kobaya", "bergantim": "kobaya", "feluca": "kobaya", "fusta": "sekibune", "galiot": "sekibune", "galleon": "sekibune"}
const MALAY := {"barca": "dhoni", "bergantim": "lancaran", "feluca": "lancaran", "fusta": "lancaran", "galiot": "lancaran", "galleon": "jong"}
const MALABAR := {"barca": "dhoni", "bergantim": "parao", "feluca": "parao", "fusta": "parao", "galiot": "parao", "galleon": "parao"}
const TABLE := [
	["barbary", "The Kabyle cove", 36.75, 5.6, {}, {}, "A cove under the Kabyle hills, west of Bougie, where the fustas are drawn up on the shingle."],
	["syrtis", "The Mahdia sandbanks", 33.2, 11.6, {}, {}, "On the flat Tunisian shore, behind sandbanks where no deep ship dares follow."],
	["sale", "The Atlantic cove", 33.0, -8.8, {}, {}, "A gap in the surf of the Moroccan coast, known to few who are not corsairs."],
	["connacht", "The drowned valleys", 53.8, -10.0, {}, {}, "In the drowned valleys of the Irish west, where the rovers' galleys lie among a hundred islands."],
	["brittany", "The Breton rocks", 47.9, -4.5, {}, {}, "Behind the rocks off Quiberon, a night's sail from the Channel trade."],
	["epirus", "The Acarnanian shore", 39.9, 19.9, {}, {}, "A bay of the mainland behind Leucas, over against the Ionian islands."],
	["cyclades", "The Carian cove", 37.6, 26.2, {}, {}, "A cove of the Anatolian shore behind the islands, whose people ask no questions."],
	["malabar", "The Kanara creek", 11.6, 75.5, {"calicut": 2, "cannanore": 1}, MALABAR, "Paraos lie hidden behind the palms, and are at sea in the time it takes to say a prayer."],
	["lingga", "The Berhala mangroves", 0.3, 104.6, {"malacca": 3, "palembang": 1}, MALAY, "Among the mangroves of the Sumatran shore, south of the strait: huts, boats, and no questions."],
	["goto", "The Goto anchorage", 32.7, 128.7, {"hakata": 2, "hirado": 1, "ningbo": 1}, EAST, "The wako's anchorage in the islands west of Kyushu."]
]
func _initialize() -> void: _r.call_deferred()
func _r() -> void:
	await process_frame
	var W: Node = root.get_node("World"); var M: Node = root.get_node("Merchants")
	while not M.ready_done: await process_frame
	var out := {"_doc": "Stage 2.39: the pirate lairs, written by tools/world/place_lairs.gd (the table is there). at: the middle of the place; face: the way from it to the water (radians, heading); shore: where the water begins; roads: where the ships lie."}
	var rng := RandomNumberGenerator.new(); rng.seed = 1502
	var port_far := func(p: Vector2) -> float:
		var d := INF
		for o: Dictionary in W.ports: d = minf(d, Vector2(o.town[0], o.town[1]).distance_to(p))
		return d
	for t: Array in TABLE:
		var c := Vector2((float(t[3]) + 20.0) * W.DEG, (36.0 - float(t[2])) * W.DEG)
		var best: Array = []; var bs := -INF
		for k in 240000:
			if k == 60000 and not best.is_empty(): break
			var p := c + Vector2.from_angle(rng.randf() * TAU) * (3600.0 if k < 60000 else 3000.0) * sqrt(rng.randf())
			var h: float = W.height_at(p.x, p.y)
			if h < 1.5 or h > (9.0 if k < 60000 else 18.0): continue
			var a := rng.randf() * TAU
			var d := Vector2(-sin(a), -cos(a))
			var shore := -1.0
			for s in range(10, 90, 4):
				if W.height_at(p.x + d.x * s, p.y + d.y * s) < 0.0: shore = s; break
			if shore < (26.0 if k < 60000 else 18.0): continue
			var q: Vector2 = p + d * (shore + 62.0)
			if W.height_at(q.x, q.y) > -3.6: continue
			var roads: Vector2 = p + d * (shore + 120.0)
			if W.height_at(roads.x, roads.y) > -4.0 or not M._clear_line(q, roads): continue
			if port_far.call(p) < (2200.0 if k < 60000 else 1300.0): continue
			var lo := INF; var hi := -INF
			for i in 12:
				for r in [14.0, 26.0, 36.0]:
					var e: Vector2 = p + Vector2.from_angle(i * TAU / 12) * r
					var g: float = W.height_at(e.x, e.y)
					if e.distance_to(p + d * shore) > r * 0.8: lo = minf(lo, g); hi = maxf(hi, g)
			if lo < 0.4: continue
			var cell: Vector2i = M._cell_of(roads)
			var near: Vector2i = M._nearest_open(cell)
			var np: Vector2 = M._cell_pos(near.x, near.y)
			if np.distance_to(roads) > 260.0 or not M._clear_line(roads, np): continue
			var score := -(hi - lo) * 3.0 - p.distance_to(c) * 0.002 - absf(shore - 38.0) * 0.15
			if score > bs: bs = score; best = [p, a, p + d * shore, roads, hi - lo]
		if best.is_empty(): print("LAIR none for ", t[0]); continue
		for hp in t[4]: if W.port_by_id(hp).is_empty(): print("LAIR no port ", hp)
		out[t[0]] = {"name": t[1], "at": [snappedf(best[0].x, 0.1), snappedf(best[0].y, 0.1)], "face": snappedf(best[1], 0.001), "shore": [snappedf(best[2].x, 0.1), snappedf(best[2].y, 0.1)],
			"roads": [snappedf(best[3].x, 0.1), snappedf(best[3].y, 0.1)], "haunts": t[4], "ships": t[5], "blurb": t[6]}
		print("LAIR %s at %s, %.0f m from where it was meant, relief %.1f m, nearest port %.0f m" % [t[0], best[0], (best[0] as Vector2).distance_to(c), best[4], port_far.call(best[0])])
	var f := FileAccess.open("res://data/lairs.json", FileAccess.WRITE); f.store_string(JSON.stringify(out, " ")); f.close()
	quit()
