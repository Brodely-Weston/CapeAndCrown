extends SceneTree
## Stage 2.68: the guard of a town (PORT=lagos,...): posts that can be stood on, a shelter, men by day and by night with beds of their own, rounds that take them about the town, and in a walled
## town somebody up on the wall.
var bad := 0
func ok(yes: bool, what: String, more: Variant = "") -> void:
	if not yes: bad += 1
	print("%s  %s  --  %s" % ["ok  " if yes else "FAIL", what, str(more).left(260)])


func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	if OS.get_environment("PICS") != "": RenderingServer.render_loop_enabled = false
	var G := root.get_node("Game")
	var pics := OS.get_environment("PICS")
	for pid in (OS.get_environment("PORT") if OS.has_environment("PORT") else "lagos,setubal").split(","):
		G.arrival = "in_town"; G.port_id = pid; G.minutes = float(OS.get_environment("AT")) if OS.has_environment("AT") else 660.0; G.ship_type = "barca"; G.gold = 5000; G.crew_mix = {}; G.lodging = {}
		change_scene_to_file("res://scenes/town.tscn")
		await process_frame
		await process_frame
		var s: Node = current_scene
		while not s.ready_to_play: await process_frame
		var F: Node = s.folk
		var g: Dictionary = F.walk.guard
		var men: Array = F.people.filter(func(p: Dictionary) -> bool: return p.role == "guard")
		var size_: String = F.walk.plan.layout.spec.get("size", "port")
		print("---- %s (%s)  %d people, %d of the guard, %d posts, %d beats, wall walks %s" % [pid, size_, F.people.size(), men.size(), g.posts.size(), g.beats.size(), g.tracks.map(func(t: Dictionary) -> int: return int(t.long))])
		ok(men.size() >= 2, "it has a guard", men.map(func(p: Dictionary) -> String: return p.shift))
		ok(g.posts.size() >= 1, "with posts to stand at", g.posts.size())
		ok(F.walk.get_children().any(func(n: Node) -> bool: return String(n.name).begins_with("GuardPost")), "and a shelter by one")
		ok(men.all(func(p: Dictionary) -> bool: return not (p.bed as Dictionary).is_empty()), "each has a bed", men.map(func(p: Dictionary) -> String: return p.home))
		for h: float in [660.0, 1380.0]: ok(men.any(func(p: Dictionary) -> bool: return F._activity(p, h) == "guard"), "somebody is on guard at %d o'clock" % (h / 60.0))
		if not g.tracks.is_empty() and size_ != "village": ok(men.any(func(p: Dictionary) -> bool: return p.aloft), "one is up on the wall", men.filter(func(p: Dictionary) -> bool: return p.aloft).size())
		var been := {}
		for k in (40 if pics == "" else 6):
			for i in 60: await process_frame
			for p: Dictionary in men: if p.act == "guard": been.get_or_add(p.id, []).append(p.node.global_position)
		var gone: Array = been.values().map(func(w: Array) -> float: return w.map(func(v: Vector3) -> float: return v.distance_to(w[0])).max())
		ok(gone.any(func(d: float) -> bool: return d > 12.0), "they go their rounds", gone.map(func(d: float) -> int: return int(d)))
		if pics != "":
			var cam := Camera3D.new()
			root.add_child(cam)
			cam.fov = 55
			var shots: Array = []
			for n: Node in F.walk.get_children(): if String(n.name).begins_with("GuardPost") and shots.size() < 2: shots.append([n.global_position, n.global_transform.basis.z * -1.0, 5.5, 2.2])
			for p: Dictionary in men: if p.aloft and shots.size() < 3: shots.append([p.node.global_position, (Vector3(F.walk.plan.shore.x, 0, F.walk.plan.shore.y) - p.node.global_position).normalized() * Vector3(1, 0, 1), 11.0, -3.0])
			for p: Dictionary in men: if p.act == "guard" and not p.aloft and shots.size() < 5: shots.append([p.node.global_position, p.node.global_transform.basis.z * -1.0 + p.node.global_transform.basis.x * 0.5, 3.2, 1.8])
			for i in shots.size():
				var a: Array = shots[i]
				s.player.global_position = a[0] + a[1] * 3.0 + Vector3(0, 0.2, 0) if a[3] > 0.0 else F.walk.plan.shore.x * Vector3.RIGHT
				for k in 30: await process_frame
				if i >= 3: var q = men.filter(func(p: Dictionary) -> bool: return p.act == "guard" and not p.aloft)[i - 3]; a[0] = q.node.global_position; a[1] = q.node.global_transform.basis.z * -1.0 + q.node.global_transform.basis.x * 0.5
				cam.global_position = a[0] + a[1] * a[2] + Vector3(0.8, a[3], 0)
				cam.look_at(a[0] + Vector3(0, 1.0, 0))
				cam.make_current()
				RenderingServer.render_loop_enabled = true
				for k in 3: await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/guard_%s_%d.jpg" % [pics, pid, i])
				RenderingServer.render_loop_enabled = false
			cam.queue_free()
	print("GUARD TEST: %s" % ("PASS" if bad == 0 else "%d FAILED" % bad))
	quit(bad)
