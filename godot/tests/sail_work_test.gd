extends SceneTree
## Stage 2.84: the hands at the ropes (scripts/sail_work.gd), and no rope left lying about the deck.
## For a few hulls: places found; sail made and taken in by people who go there; yards swung; every rope taken in within seconds; everybody back at his post.
##   godot --headless --fixed-fps 30 --path . -s tests/sail_work_test.gd [-- type,type | all]
var bad := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  WRONG: ", what)

func slack(s: Node3D) -> float:
	var w := 0.0
	for rp: Dictionary in s._ropes._ropes: w = maxf(w, float(rp.rest) - (rp.la as Vector3).distance_to(rp.lb) * float(rp.give))
	return w

func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	var W := root.get_node("World")
	var types: Array = ["barca", "lightCaravel", "caravelaRedonda", "nau", "galley", "carraque", "fuchuan", "xebec"]
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): types = W.ships.keys() if args[0] == "all" else Array(args[0].split(","))
	for id: String in types:
		if not W.ships.has(id) or not W.ships[id] is Dictionary or float(W.ships[id].get("sail_rate", 0)) <= 0.0: continue
		var s: Node3D = load("res://scripts/ship.gd").new()
		root.add_child(s)
		s.configure(id)
		if s._sails.is_empty() or s.crew.rigging == null:
			s.free()
			continue
		s.set_crew_count(int(s.stats.crew_max))
		s.position = Vector3(3000, 0, -1200)
		s.heading = W.wind_at(3000.0, -1200.0).x + 0.9
		for i in 30: await process_frame
		var R = s.crew.rigging
		var by := {}
		for p: Dictionary in R.places: by[p.kind] = int(by.get(p.kind, 0)) + 1
		var n := 0
		var said := ""
		for order: int in [3, 0, 3]:
			s.sail = order
			var t := 0
			var most := 0
			var b := 0
			while t < 2400 and absf(s.sail_set - order / 3.0) > 0.005:
				await process_frame
				t += 1
				most = maxi(most, R.at_sail)
				b = maxi(b, R.at_brace)
			check(t < 2400, "%s: order %d never done (%.2f)" % [id, order, s.sail_set])
			if not R.places.is_empty(): check(most > 0 or R.nobody and t < 300, "%s: nobody came for order %d" % [id, order])
			said += " %d: %.1fs (%d hands, %d at braces)" % [order, t / 30.0, most, b]
		# about: the wind on her other side
		s.heading = wrapf(s.heading - 1.9, -PI, PI)
		var worst := 0.0
		var b := 0
		for i in 240:
			await process_frame
			worst = maxf(worst, slack(s))
			b = maxi(b, R.at_brace)
		check(slack(s) < 0.10, "%s: %.2f m of rope still loose" % [id, slack(s)])
		check(worst < 0.8, "%s: %.2f m of rope loose" % [id, worst])
		for i in 1100: await process_frame
		var out: Array = s.crew.sailors.filter(func(m: Dictionary) -> bool: return m.has("sw"))
		check(out.is_empty(), "%s: %d not back at work" % [id, out.size()])
		for m: Dictionary in s.crew.sailors:
			if m.get("aboard", true): check(s.crew.space.at(m.bp) > 0, "%s: a man off the deck" % id)
		print("%-18s %d sailors, places %s;%s; about: %d at braces, loosest %.2f m, then %.2f" % [id, s.crew.sailors.size(), by, said, b, worst, slack(s)])
		s.free()
		await process_frame
	print("sail_work_test: ", "all well" if bad == 0 else "%d wrong" % bad)
	quit(1 if bad else 0)
