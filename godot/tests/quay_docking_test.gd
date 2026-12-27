extends SceneTree
## Stage 2.40: every port can be put in at from anywhere along its water front: how long that is, that the small and the largest hull find a berth by whatever part of it they come to,
## clear of everything and near there, and that no spot which would do before does so no longer.
##   godot --headless -s tests/quay_docking_test.gd
var bad := 0
func ok(c: bool, what: String) -> void:
	print(("ok   " if c else "FAIL ") + what)
	if not c: bad += 1
func _initialize() -> void:
	var sc = load("res://scenes/main.tscn").instantiate()
	root.add_child(sc)
	await process_frame
	var W = root.get_node("World"); var T = sc.get_node("Towns")
	var none: Array = []; var lens := {}; var lost: Array = []; var moved: Array = []; var blocked: Array = []; var back: Array = []; var n := 0; var ends := 0; var ends_ok: Array = []
	for p in W.ports:
		if not p.has("front") or p.front.is_empty(): none.append(p.id); continue
		var L := 0.0
		for run in p.quay: for i in run.size() - 1: L += run[i].distance_to(run[i + 1])
		var kind: String = p.get("kind", "capital" if p.big else "port")
		lens.get_or_add(kind, []).append(L)
		if L < 1.0: none.append("%s (pier or point only)" % p.id)
		# what would do before
		var ring := Vector2(p.ring[0], p.ring[1])
		for a in 12:
			var q := ring + Vector2.from_angle(a * TAU / 12) * 69.0
			if W.height_at(q.x, q.y) < -2.0 and W.port_alongside(q).is_empty(): lost.append(p.id)
		# off both ends of the quay, 60 m out: a big ship may put in, and lies near there
		for run in p.quay:
			for e in [0, run.size() - 1]:
				for hull in [[18.0, 5.0], [50.0, 13.0]]:
					var c = run[e]
					var w := Vector2.INF
					for r in [60.0, 45.0, 75.0]:
						for a in 24:
							var q = c + Vector2.from_angle(a * TAU / 24) * (r + hull[0] * 0.3)
							if W.height_at(q.x, q.y) < -3.0 and not W.hull_blocked(q, a * TAU / 24, hull[0], hull[1]): w = q; break
						if w != Vector2.INF: break
					if w == Vector2.INF: continue
					n += 1
					var got = W.port_alongside(w, 0.0, hull[0])
					if got.is_empty(): ends_ok.append(p.id); continue
					var b: Dictionary = W.find_berth(got, hull[0], hull[1], w)
					if W.hull_blocked(b.pos, b.heading, hull[0], hull[1]): blocked.append("%s %d" % [got.id, hull[0]])
					if b.pos.distance_to(w) > 160.0: moved.append("%s %d: %d m" % [got.id, hull[0], b.pos.distance_to(w)])
	for k in lens:
		var l: Array = lens[k]; l.sort(); print("     %s: %d, quay %d .. %d m, middling %d" % [k, l.size(), l[0], l[-1], l[l.size() / 2]])
	ok(none.is_empty(), "every port has a water front %s" % [none])
	ok(lost.is_empty(), "nowhere lost that would do before %s" % [lost])
	ok(ends_ok.is_empty(), "%d hulls off the ends of the quays may put in %s" % [n, ends_ok])
	ok(blocked.is_empty(), "their berths are clear %s" % [blocked])
	ok(moved.size() <= n / 100, "and near where they came to; %d are not %s" % [moved.size(), moved])
	var t0 := Time.get_ticks_usec()
	for i in 200: W.port_alongside(Vector2(16238.0, -3850.0), 0.3, 40.0)
	print("     looking for a port: %.0f us" % ((Time.get_ticks_usec() - t0) / 200.0))
	var worst := 0.0; var few: Array = []
	for p in W.ports:
		t0 = Time.get_ticks_usec()
		var l: Array = T.dock_line(p)
		worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
		if l.size() < 6: few.append("%s %d" % [p.id, l.size()])
	print("     the line on the water: at the most %.0f ms; short ones %s" % [worst, few])
	print("ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit()
