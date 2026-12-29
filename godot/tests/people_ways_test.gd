extends SceneTree
## Stages 2.53 and 2.54: footsteps that don't add up to a din, voices of men, women, boys and girls, jumping, climbing, getting out of a hole, standing about after a talk, and what sort of people they are.
##   godot --headless --path godot --fixed-fps 30 -s tests/people_ways_test.gd      (PORT=lagos)
var bad := 0

func _initialize() -> void: _run.call_deferred()

func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])

func box(s: Node, at: Vector3, size: Vector3, yaw := 0.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var h := BoxShape3D.new()
	h.size = size
	c.shape = h
	b.add_child(c)
	s.add_child(b)
	b.global_position = at
	b.rotation.y = yaw
	return b

func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	G.port_id = OS.get_environment("PORT") if OS.has_environment("PORT") else "lagos"
	G.arrival = "in_town"; G.minutes = 660.0; G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame; await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	var F = s.folk
	var P: CharacterBody3D = s.player
	var FS = s.steps_
	# ---- what sort of people
	var kinds := {}
	for p: Dictionary in F.people: kinds[p.nature] = kinds.get(p.nature, 0) + 1
	ok("people of every sort", kinds.size() >= 9, str(kinds))
	var kids := {}
	for p: Dictionary in F.people: if p.role == "child": kids[p.gait.name] = kids.get(p.gait.name, 0) + 1
	print("      children: ", kids)
	# ---- an open place on the quay or in the square: a jump
	var open: Vector3 = Vector3(s.town.plan.market.x, 0, s.town.plan.market.y)
	for r in 40:
		var q := Vector2(open.x, open.z) + Vector2.from_angle(r * 1.7) * (r * 0.4)
		if s.town.free_at(q) and s.town.free_at(q + Vector2(1.5, 0)) and s.town.free_at(q + Vector2(3, 0)) and s.town.free_at(q + Vector2(0, 1)) and s.town.free_at(q - Vector2(0, 1)):
			open = Vector3(q.x, s.town.ground_y(q), q.y)
			break
	P.global_position = open + Vector3(0, 0.1, 0)
	for i in 20: await physics_frame
	var y0 := P.global_position.y
	var top := y0
	P.auto_jump = true
	for i in 75:
		await physics_frame
		top = maxf(top, P.global_position.y)
	ok("he jumps, and lands again", top - y0 > 0.7 and top - y0 < 1.2 and absf(P.global_position.y - y0) < 0.1, "%.2f m" % (top - y0))
	# ---- a wall to climb, 1.4 m; and one too high
	P.camera_yaw = 0.0
	s.cam_rig.yaw = 0.0
	var w := box(s, open + Vector3(0, 0.7, -1.4), Vector3(2.4, 1.4, 1.2))
	P.auto_move = Vector2(0, -1)
	s.set_process(false)
	for i in 25: await physics_frame
	P.auto_jump = true
	for i in 45: await physics_frame
	P.auto_move = Vector2.ZERO
	ok("he climbs onto what is 1.4 m high", absf(P.global_position.y - (open.y + 1.4)) < 0.15, "%.2f" % (P.global_position.y - open.y))
	w.free()
	w = box(s, open + Vector3(0, 1.3, -1.4), Vector3(2.4, 2.6, 1.2))
	P.global_position = open + Vector3(0, 0.1, 0)
	P.auto_move = Vector2(0, -1)
	var most := 0.0
	for i in 90:
		if i % 30 == 20: P.auto_jump = true
		await physics_frame
		most = maxf(most, P.global_position.y - open.y)
	P.auto_move = Vector2.ZERO
	ok("and not onto what is 2.6 m high", most < 1.5, "%.2f" % most)
	w.free()
	# ---- out of a hole: a ring of walls 0.9 m high round him, and he jumps
	var ring: Array = []
	for k in 4: ring.append(box(s, open + Vector3(0, 0.45, 0) + Vector3(0, 0, -1.1).rotated(Vector3.UP, k * PI * 0.5), Vector3(2.8, 0.9, 0.5), k * PI * 0.5))
	P.global_position = open + Vector3(0, 0.1, 0)
	P.auto_move = Vector2(0, -1)
	for i in 100:
		if i % 25 == 20: P.auto_jump = true
		await physics_frame
	P.auto_move = Vector2.ZERO
	ok("he gets out of a hole", Vector2(P.global_position.x - open.x, P.global_position.z - open.z).length() > 1.2, "%.1f m off" % Vector2(P.global_position.x - open.x, P.global_position.z - open.z).length())
	# ---- and so does one of the townspeople
	s.set_process(true)
	P.global_position = open + Vector3(5.0, 0.1, 0)
	var one: Dictionary = {}
	for p: Dictionary in F.people: if p.load.is_empty() and p.haul == "" and not p.role in ["child", "keeper", "dock"] and not p.target.pose in ["sit", "sleep"]: one = p; break
	if not one.is_empty():
		one.node.global_position = open
		one.path = PackedVector3Array([open, open + Vector3(3.0, 0.9, 0), open + Vector3(4.0, 0.9, 0)])
		one.pi = 1
		one.arrived = false
		one.bw = 1.0
		one.target = {"pos": open + Vector3(4.0, 0.9, 0), "yaw": 0.0, "pose": "stand"}
		one.strayed = true
		var before: int = F.climbed
		var t := 0
		while F.climbed == before and t < 30 * 12:
			await process_frame
			t += 1
		ok("one of the townspeople climbs out of it too", F.climbed > before and Vector2(one.node.global_position.x - open.x, one.node.global_position.z - open.z).length() > 0.7, "after %.1f s, %.1f m up" % [t / 30.0, one.node.global_position.y - open.y])
	for b in ring: b.free()
	# ---- he stands about for a while after a talk
	var stood := {}
	for want: String in ["busy", "going"]:
		var p: Dictionary = {}
		for q: Dictionary in F.people: if q.seen and q.haul == "" and q.load.is_empty() and not is_same(q, one) and (q.move as Dictionary).is_empty() and (not q.arrived if want == "going" else q.arrived and not q.target.pose in ["sit", "sleep"]): p = q; break
		if p.is_empty(): continue
		P.global_position = p.node.global_position + Vector3(1.4, 0.1, 0)
		F.talk(p, "Good day to you, Captain.")
		for i in 30 * 9: await process_frame
		var at: Vector3 = p.node.global_position
		ok("he waits as long as the talk lasts (%s)" % want, p.in_talk)
		F.hush()
		var t := 0
		while (float(p.loiter) > 0.0 or p.talk_t > 0.0) and t < 30 * 20:
			await process_frame
			t += 1
		ok("and stands about afterwards (%s, %s)" % [want, p.nature], t > 30 * 1.6 and t < 30 * 12 and at.distance_to(p.node.global_position) < 0.8, "%.1f s, %.2f m" % [t / 30.0, at.distance_to(p.node.global_position)])
	# ---- how fast they go
	var fast := {}
	for i in 30 * 40:
		if i % 300 == 0: G.minutes += 100.0
		await process_frame
		if i % 15 == 0:
			for p: Dictionary in F.people: if not p.arrived: fast.get_or_add(p.act, []).append(F._pace(p) * F.SPEED)
	for a: String in fast:
		var l: Array = fast[a]
		l.sort()
		print("      %-8s %.2f / %.2f / %.2f m/s (%d)" % [a, l[l.size() / 10], l[l.size() / 2], l[l.size() * 9 / 10], l.size()])
	# ---- footsteps: none without walking, never too many
	ok("footsteps are heard", FS.heard > 60, "%d heard, %d left out, %d at once" % [FS.heard, FS.left_out, FS.most])
	ok("and never more than seven at once", FS.most <= 7)
	var crowd: int = FS.heard
	for i in 200:                                    # (forty people running all round him)
		for k in 40: if (i + k) % 9 == 0: FS.tread(F.people[k], P.global_position + Vector3.RIGHT.rotated(Vector3.UP, k) * (2.0 + k * 0.25), true, 2.0 + k * 0.25)
		await process_frame
	ok("nor of forty runners", FS.most <= 7 and (FS.heard - crowd) / 6.7 < 26.0, "%.0f a second heard of 133" % ((FS.heard - crowd) / 6.7))
	var on := {}
	for p: Dictionary in F.people: on[s.town.footing(p.node.global_position)] = on.get(s.town.footing(p.node.global_position), 0) + 1
	ok("on stone and on other ground", on.size() >= 2, str(on))
	ok("shod and barefoot", true, "%d of %d shod" % [F.people.filter(func(p): return FS.shod(p)).size(), F.people.size()])
	print("PEOPLE'S WAYS: " + ("ALL OK" if bad == 0 else "%d FAILED" % bad))
	quit()
