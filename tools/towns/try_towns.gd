extends SceneTree
## Stage 2.34: tries on foot the towns that are not open yet: each is built from its finished plan as if data/town_layouts.json had it, and it is
## reported what would have to be put right before it is opened. Nothing is kept.
##   godot --headless --path godot -s ../tools/towns/try_towns.gd -- <culture> [ports...]
## One line for each port: houses, storeys, people; what doesn't fit (houses in one another, things left out); storeys that cannot be reached from the
## quay; how long it took. Only cultures with a town kit of their own in data/kits/ (so far iberia).

func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var a := OS.get_cmdline_user_args()
	var plans: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_plans/%s.json" % a[0]))
	var Layout: GDScript = load("res://scripts/town_layout.gd")
	var way: Callable = load("res://scripts/town_walk.gd").way
	Layout.has("lisbon")
	for pid: String in (a.slice(1) if a.size() > 1 else plans.keys()):
		if not (Layout._all.has(pid) and Layout._all[pid].has("plan")): Layout._all[pid] = {"plan": a[0]}
		G.port_id = pid
		G.arrival = "in_town"
		G.minutes = 660.0
		G.time_scale = 0.0
		var t0 := Time.get_ticks_msec()
		change_scene_to_file("res://scenes/town.tscn")
		await process_frame
		await process_frame
		var s: Node = current_scene
		var limit := Time.get_ticks_msec() + 90000
		while not s.get("ready_to_play") and Time.get_ticks_msec() < limit: await process_frame
		if not s.get("ready_to_play"): print("TRY %-16s FAILED to load" % pid); continue
		var ms := Time.get_ticks_msec() - t0
		var plan = s.town.plan
		for i in 5: await physics_frame
		var map: RID = s.get_world_3d().navigation_map
		var from: Vector3 = s.town.ship_at.spawn
		for i in 200:
			if not way.call(map, from, from + Vector3(-3, 0, -3)).is_empty(): break
			await physics_frame
		var rooms := 0
		var missed: Array = []
		for b in plan.buildings:
			if b.role in ["Fountain", "Rack", "Stepwell", "Granary"] + load("res://scripts/town_layout.gd").GO_ROUND: continue          # (Stage 2.64: nobody goes into those)
			for k in b.meta.levels.size():
				var tos: Array = (b.fit.spots + b.fit.work + ([b.fit.keeper] if not b.fit.keeper.is_empty() else [])).filter(func(v): return absf(v.pos.y - b.meta.levels[k]) < 0.1).map(func(v): return b.at * v.pos)
				for v: Dictionary in b.fit.beds: if v.pos.y > b.meta.levels[k] and v.pos.y < b.meta.levels[k] + 1.0: tos.append(b.at * (Vector3(v.pos.x, b.meta.levels[k], v.pos.z) + Vector3(sin(v.yaw), 0, cos(v.yaw)) * 0.4))          # (Stage 2.64: or to the foot of a bed)
				for x: float in [0.0, -1.5, 1.5]: tos.append(b.at * Vector3(x, b.meta.levels[k], 0.3))
				if b.meta.get("group", "") == "worship": tos.append(b.at * Vector3(0.0, b.meta.levels[k], 1.9))          # (Stage 2.72: before the shrine that fills the middle of a candi)
				rooms += 1
				if not tos.any(func(to: Vector3) -> bool:
					var p: PackedVector3Array = way.call(map, from, to)
					return not p.is_empty() and p[-1].distance_to(to) <= 1.0): missed.append("%s L%d (%s) %.0f %.0f" % [b.key, k, b.type, plan.layout.tu(b.c).x, plan.layout.tu(b.c).y])
		var log_: Array = plan.layout.log_
		print("TRY %-16s %3d houses %3d storeys %3d people | %2d in one another, %2d left out, %2d not reached | keepers %d | %.1f s %s %s" % [pid, plan.buildings.size(), rooms, s.folk.people.size(),
			log_.filter(func(l: String) -> bool: return l.contains("stands in")).size(), log_.filter(func(l: String) -> bool: return not l.contains("stands in")).size(), missed.size(),
			s.folk.keeper_places.size(), ms / 1000.0, missed.slice(0, 12) if missed else "", "NO SHIP'S PLACE" if from == Vector3.ZERO else ""])
		for l: String in log_: print("TRY      ", l)
	quit()
