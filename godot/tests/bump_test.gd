extends SceneTree
## Stage 1.80: people keep clear of each other. Every ship type's crew is put through ten minutes of work with far more
## changes of task than usual: no two may stand in one another, nobody may leave the deck, and the work must get done.
##   godot --headless --path godot -s tests/bump_test.gd [-- --only=nau,galley]

class Hull:
	extends RefCounted
	var type_id := ""
	var tiller: Node3D
	var whipstaff: Node3D
	var beam := 5.0
	var rowing := false
	var stamina := 1.0

const DT := 1.0 / 30.0
var fails := 0


func _initialize() -> void: _run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("  FAIL ", what)


func _run() -> void:
	await process_frame
	seed(1502)
	var W: Node = root.get_node("World")
	var DS: Script = load("res://scripts/deck_space.gd")
	var BS: Script = load("res://scripts/body_space.gd")
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7).split(",")
	for id: String in W.ships:
		if not only.is_empty() and not id in only: continue
		var model: Node3D = load(load("res://scripts/ship.gd").model_path(id)).instantiate()
		root.add_child(model)
		var h := Hull.new()
		h.type_id = id
		h.beam = W.ships[id].beam
		h.tiller = model.find_child("Tiller", true, false)
		h.whipstaff = model.find_child("Whipstaff", true, false)
		var crew: Node3D = load("res://scripts/crew.gd").new()
		model.add_child(crew)
		crew.setup(h, {"seed": 7})
		crew.set_process(false)
		var d: RefCounted = DS.of(id)
		var bad := 0
		var worst := 0.0
		var off := 0
		var jumps := 0
		var done := 0
		var longest := 0.0
		var tiller0 := h.tiller.rotation.y if h.tiller else 0.0
		var n := 18000 if only.is_empty() else 36000
		if crew.sailors.is_empty(): n = 30
		var at := {}
		var t0 := Time.get_ticks_usec()
		for k in n:
			if h.tiller: h.tiller.rotation.y = tiller0 + 0.6 * sin(k * DT * 0.4)
			crew._process(DT)
			for i: int in crew.sailors.size():
				var m: Dictionary = crew.sailors[i]
				m.work_t = minf(float(m.work_t), 12.0)
				var p: Vector2 = m.bp
				if d.at(p) == 0 and p.distance_to(d.nearest(p)) > 0.3: off += 1
				if at.has(i) and (at[i][0] as Vector2).distance_to(p) > 0.12: jumps += 1
				if at.has(i) and at[i][1] == "walk" and m.mode == "work": done += 1
				at[i] = [p, m.mode]
				longest = maxf(longest, m.get("held", 0.0))
				if absf(m.node.position.y - d.height(p, crew.deck_height(p.y))) > 0.01: off += 1
			if k < 60: continue
			var o: Vector2 = BS.overlaps(crew._bodies.filter(func(b: Dictionary) -> bool: return float(b.bw) > 0.0 or is_same(b, crew.captain)))
			for m: Dictionary in crew.sailors:
				for r: Dictionary in crew.rowers:
					if not r.get("ghost", false):
						var deep := float(m.br) + float(r.br) - (m.bp as Vector2).distance_to(r.bp)
						if deep > 0.15 and not only.is_empty() and k % 30 == 0: print("   ", k, " ", m.mode, " ", m.job, " at ", m.bp, " bench ", r.bp, " goal ", m.get("goal"), " held ", m.get("held"))
						o.y = maxf(o.y, deep)
			if o.y > 0.1: bad += 1
			if o.y > 0.15 and not only.is_empty() and k % 15 == 0:
				for a: Dictionary in crew._bodies:
					for b: Dictionary in crew.sailors:
						if not is_same(a, b) and float(a.br) + float(b.br) - (a.bp as Vector2).distance_to(b.bp) > 0.15:
							print("   ", k, " ", b.mode, " ", b.job, " at ", b.bp, " by ", a.get("job", "helm"), " ", a.get("mode", ""), " ", a.bp, " goal ", b.get("goal"), " held ", b.get("held"))
			worst = maxf(worst, o.y)
		var us := float(Time.get_ticks_usec() - t0) / n
		print("%-16s %2d hands  %4d tasks, %3d swaps, touching %.2f%% of the time (deepest %.2f m), off the deck %d, jumps %d, held up %.1f s, %d us" % [id, crew.sailors.size(), done, crew.swaps, 100.0 * bad / n, worst, off, jumps, longest, us])
		_check(off == 0, id + ": off the deck")
		_check(jumps == 0, id + ": jumped")
		_check(bad < n * 0.01 and worst < 0.3, id + ": stood in one another")
		if crew.sailors.size() > 1:
			# (a mast in the gangway between the oarsmen can keep everyone at his own end; then they stay there)
			var a: Dictionary = crew.sailors[0]
			if crew.stations.any(func(st: Dictionary) -> bool: return not is_same(st, a.station) and not crew._way(a, st.a).is_empty()):
				_check(done >= crew.sailors.size() * 3, id + ": the work is not getting done")
		model.free()
	print("BUMP TEST ", "PASSED" if fails == 0 else "FAILED (%d)" % fails)
	quit(1 if fails else 0)
