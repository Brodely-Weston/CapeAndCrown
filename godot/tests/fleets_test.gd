extends SceneTree
## Stage 2.85: how the merchant fleets choose where to go, and what that costs. Every kind has somewhere to go from wherever it may come to; then some hours of the sea go by, and it is counted how many
## sail empty, how evenly they are spread, whether those paid off are replaced, and how long the longest steps take.
##   godot --headless --path . -s tests/fleets_test.gd [-- hours]
var bad := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "WRONG ") + what)
	if not ok: bad += 1
func us() -> int: return Time.get_ticks_usec()
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	var M = root.get_node("Merchants"); var W = root.get_node("World")
	while not M.ready_done: await process_frame
	var a := OS.get_cmdline_user_args()
	var hours := float(a[0]) if a.size() > 0 else 2.0
	# what there is
	var at := {}
	var stuck: Array = []
	for k: String in M.KINDS:
		for p: Array in M._kind_pairs(k): at[p[0].id] = true; at[p[1].id] = true
		if M._kind_pairs(k).is_empty(): stuck.append(k + " (no voyages at all)")
		var to := {}
		for p: Array in M._kind_pairs(k): to[p[1].id] = true
		for id: String in to:
			if M._kind_pairs_from(k, id).is_empty() and M._home_of({"kind": k, "to": id, "hails": M._kind_pairs(k)[0][0].id}) == "": stuck.append(k + ":" + id)
	check(stuck.is_empty(), "every kind can go on, or home, from every port it comes to %s" % [stuck.slice(0, 6)])
	var none: Array = W.ports.filter(func(p): return not at.has(p.id)).map(func(p): return p.id)
	check(none.size() <= 7, "ports no merchant goes to: %s" % [none])
	var astray: Array = []
	for k: String in ["northsea", "hanse", "wine", "biscay", "grain", "coastal"]:
		for p: Array in M._kind_pairs(k): if W.longitude(p[1].dock[0]) < -32.0: astray.append(k + ":" + p[1].id)
	check(astray.is_empty(), "no trader of the Old World in the New %s" % [astray.slice(0, 5)])
	var roles := {}
	for f in M.fleets: roles[f.role] = int(roles.get(f.role, 0)) + 1
	check(int(roles.patrol) >= 55 and int(roles.patrol) <= 80, "fleets: %s" % roles)
	# frames, as at sea
	var n := 0; var sum := 0.0; var worst := 0.0; var over := 0
	for i in 300: M._process(1.0 / 60.0)
	for i in 3600:
		var t := us(); M._process(1.0 / 60.0); var ms := (us() - t) / 1000.0
		sum += ms; worst = maxf(worst, ms); n += 1
		if ms > 8.0: over += 1
	print("      a frame: %.2f ms, the longest %.1f ms, over 8 ms %d of %d" % [sum / n, worst, over, n])
	# the hours
	M.pick_ms = 0.0; M.pick_calls = 0; M.pick_fails = {}; M.arrivals = 0
	for k: String in M.trade_log: M.trade_log[k] = 0
	var last := {}; var dep := 0; var conv := 0; var visits := {}; var by := {}; var tot := 0.0; var long := 0.0; var late := 0
	var steps := int(hours * 3600.0 / 0.25)
	for i in steps:
		var t := us(); M._process(0.25); var ms := (us() - t) / 1000.0
		tot += ms; long = maxf(long, ms)
		for f in M.fleets:
			if f.role != "trade": continue
			var key: String = str(f.from) + ">" + str(f.to) + f.state
			if f.state == "sail" and last.get(f.id, key) != key:
				dep += 1; visits[f.to] = int(visits.get(f.to, 0)) + 1
				if int(M._bound_for().get(f.to, 0)) > 2: conv += 1
			if f.state == "port" and float(f.wait) < -60.0: late += 1
			last[f.id] = key
		if i % (steps / 12) == steps / 24:
			for p in W.ports:
				var q := Vector2(p.dock[0], p.dock[1]); var c := 0
				for f in M.fleets: if f.role == "trade" and M.lead_pos(f).distance_to(q) < 6000.0: c += 1
				by[p.id] = float(by.get(p.id, 0.0)) + c / 12.0
	var nt: int = M.fleets.filter(func(f): return f.role == "trade").size()
	print("      %.1f h: step of a quarter second %.2f ms, the longest %.1f; %d choices, %.2f ms each" % [hours, tot / steps, long, M.pick_calls, M.pick_ms / maxi(1, M.pick_calls)])
	var T: Dictionary = M.trade_log
	check(float(T.ballast) / maxi(1, int(T.loads) + int(T.ballast)) < 0.12, "sailed empty %d of %d; spent on goods %d, taken %d, refitted %d" % [T.ballast, int(T.loads) + int(T.ballast), T.spent_goods, T.revenue, T.refinanced])
	check(late < 40, "nobody lies waiting for her orders (%d)" % late)
	check(nt >= M.FLEET_COUNT - 12, "merchant fleets %d of %d, paid off and replaced %d, warships hired %d, raids %d" % [nt, M.FLEET_COUNT, M.moved, M.hired, M._raids.size()])
	var fails := 0
	for k: String in M.pick_fails: fails += M.pick_fails[k]
	check(fails <= M.pick_calls * 0.06, "choices that came to nothing %d of %d %s" % [fails, M.pick_calls, M.pick_fails.keys().slice(0, 6)])
	var em := 0; var cr := 0
	for p: String in by:
		if by[p] < 0.25: em += 1
		if by[p] > 6.0: cr += 1
	print("      departures %d to %d ports, %d to where two others were bound already; next to no merchantmen about %d ports, more than six about %d; lisbon %.1f" % [dep, visits.size(), conv, em, cr, by.lisbon])
	var v: Array = visits.keys(); v.sort_custom(func(x, y): return visits[x] > visits[y])
	print("      most gone to: %s" % [v.slice(0, 12).map(func(x): return "%s %d" % [x, visits[x]])])
	# raids on the way: gone round, or sailed with a warship
	var far: Array = M.fleets.filter(func(f): return f.role == "trade" and f.state == "port" and f.get("abstract", false) and f.kind in ["hanse", "baltic", "biscay", "grain", "levant", "wine", "caravels", "northsea"] and f.ships.reduce(func(t, x): return t + float(x.tons), 0.0) > 70.0 and M._kind_pairs_from(f.kind, f.to).size() > 3)
	if not far.is_empty():
		var f: Dictionary = far[0]
		var go := func() -> Dictionary:
			var to := {}
			for i in 300:
				var c: Array = M._choose({"kind": f.kind, "from": f.to, "reach": INF, "cap": 200.0, "wallet": 9000.0})
				if not c.is_empty(): to[c[0]] = int(to.get(c[0], 0)) + 1
			return to
		M._raids = []
		var was: Dictionary = go.call()
		var top: String = was.keys().reduce(func(x, y): return x if was[x] >= was[y] else y)
		var pa: Dictionary = W.port_by_id(f.to); var pb: Dictionary = W.port_by_id(top)
		for i in 3: M._raids.append([Vector2(pa.dock[0], pa.dock[1]).lerp(Vector2(pb.dock[0], pb.dock[1]), 0.6 + 0.15 * i), M._clock])
		var now: Dictionary = go.call()
		check(int(now.get(top, 0)) < int(was[top]) * 0.75 or was.size() == 1, "after three raids on the way from %s to %s it is chosen %d times in 300, not %d" % [f.to, top, now.get(top, 0), was[top]])
		f.from = f.to; f.to = top; f.wallet = 9000.0
		var n0: int = f.ships.size(); var h := 0
		for i in 40:
			f.ships = f.ships.filter(func(s): return not s.get("escort", false))
			M._hire(f)
			if f.ships.any(func(s): return s.get("hired", false)): h += 1
		check(h > 8 or M.danger(f.from, f.to) < M.HIRE_AT, "and a warship goes with her %d times in 40 (%s)" % [h, M.short_name(f)])
	var dry := 0
	for f in M.fleets: dry += (M._aground(f) as Array).size()
	check(dry == 0, "nobody aground (%d)" % dry)
	print("FLEETS: %s" % ("ALL OK" if bad == 0 else "%d WRONG" % bad))
	quit(1 if bad else 0)
