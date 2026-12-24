extends SceneTree
## Stage 1.92: in Lisbon itself, on its slopes and stairs: how far the soles of the captain and of the townsfolk are from the ground right under them, standing, walking and running.
##   godot --headless --fixed-fps 60 -s tests/feet_town_test.gd
func _initialize() -> void: _r.call_deferred()

## The lower foot's height over what is under it (cm), or INF.
func _gap(m: Dictionary, sp: PhysicsDirectSpaceState3D) -> float:
	var best := INF
	for s in ["L", "R"]:
		var x: Transform3D = (m.node as Node3D).global_transform * (m.parts.Hips as Node3D).transform * (m.parts["Leg" + s] as Node3D).transform * (m.parts["Shin" + s] as Node3D).transform * (m.parts["Foot" + s] as Node3D).transform
		var f: Vector3 = m.foot
		for z: float in [f.y, -f.z]:
			var at := x * Vector3(0, -f.x, z)
			var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.5, 0), at - Vector3(0, 0.8, 0), 1)
			var hit := sp.intersect_ray(q)
			if hit: best = minf(best, (at.y - hit.position.y) * 100.0)
	return best

func _r() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	G.arrival = "in_town"; G.minutes = 660.0; G.time_scale = 0.0
	root.disable_3d = true
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame; await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	for i in 60: await physics_frame
	var F: Node3D = s.folk
	var sp: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	var CR = load("res://scripts/character_rig.gd")
	var st := {}
	var put := func(k: String, g: float) -> void:
		if g == INF: return
		if not st.has(k): st[k] = []
		st[k].append(g)
	for p in F.people: p.idle_t = 0.0                    # (time for a stroll)
	for i in 90: await physics_frame
	var walkers: Array = F.people.filter(func(p): return not p.arrived and not p.path.is_empty())
	for w in 12:
		if walkers.is_empty(): break
		var p: Dictionary = walkers[(w * 7) % walkers.size()]
		s.player.global_position = p.node.global_position + Vector3(2.5, 0.4, 0)
		for f in 60:
			await physics_frame
			if f < 20 or f % 4: continue
			for q in F.people:
				if q.seen and not q.is_far and q.d < 16.0 and not (q.arrived and q.target.pose in ["sit", "sleep"]): put.call("townsfolk " + ("standing" if q.arrived else "walking"), _gap(q, sp))
	var ways := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	var spots: Array = F.shop_points.duplicate()
	for i in 10:
		var pt = spots[(i * 5) % spots.size()]
		s.player.global_position = (pt.pos if pt is Dictionary else pt) + Vector3(0, 0.3, 0)
		s.player.auto_move = Vector2.ZERO
		for f in 30: await physics_frame
		put.call("captain standing", _gap(s.player.rig, sp))
		for mode in ["walking", "running"]:
			s.player.auto_move = ways[i % 4]
			if mode == "running": Input.action_press("run")
			for f in 70:
				await physics_frame
				if f > 15 and f % 3 == 0 and s.player.is_on_floor() and s.player._speed > 1.5: put.call("captain " + mode, _gap(s.player.rig, sp))
			Input.action_release("run")
	var bad := 0
	for k: String in st:
		var a: Array = st[k]
		a.sort()
		var n := a.size()
		var ok: bool = absf(a[n / 2]) < 1.0 and a[int(n * 0.9)] < (6.5 if "running" in k else 2.5) and a[int(n * 0.05)] > -3.0
		if not ok: bad += 1
		print("%s  %-20s %4d looks: the lower foot over the ground, cm: middle %.1f, nine in ten under %.1f, one in twenty deeper than %.1f" % ["ok  " if ok else "FAIL", k, n, a[n / 2], a[int(n * 0.9)], a[int(n * 0.05)]])
	print("ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
