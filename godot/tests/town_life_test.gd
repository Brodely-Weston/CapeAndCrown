extends SceneTree
## Stage 2.36: do the stevedores really carry what they carry, do people use what stands about, and can one walk close by everything? In the port PORT (lagos).
##   godot --headless --path godot --fixed-fps 30 -s tests/town_life_test.gd
var bad := 0

func _initialize() -> void: _run.call_deferred()

func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])

func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var TP = load("res://scripts/town_poses.gd")
	G.port_id = OS.get_environment("PORT") if OS.has_environment("PORT") else "lagos"
	G.arrival = "in_town"; G.minutes = 560.0; G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame; await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	var F = s.folk
	var T = s.town
	var P: Node3D = s.player
	var ms := 0
	var most := 0
	ok("there are loads on the quay", F.loads.size() >= 2, "%d loads, %d places" % [F.loads.size(), F.berths.size()])
	# ---- the loads
	var dock: Vector3 = F.berths[F.berths.size() / 2].place.pos
	P.global_position = dock + Vector3(0, 0.2, 0)
	var floating := 0
	var off := 0.0
	var seen := {}
	var acts := {}
	var worst := ""
	for i in 30 * 150:
		if i % 60 == 0:                                          # keep by one of them
			var d: Array = F.people.filter(func(p): return p.role == "dock")
			P.global_position = d[(i / 600) % d.size()].node.global_position + Vector3(1.6, 0.2, 1.6)
			P.velocity = Vector3.ZERO
		await process_frame
		for p: Dictionary in F.people:
			if p.seen and p.arrived: seen[p.doing] = seen.get(p.doing, 0) + 1
			if p.role != "dock" or p.load.is_empty() or not p.seen or p.is_far or p.haul != "": continue
			var x: Transform3D = p.load.node.global_transform
			var kind: String = p.load.kind
			var size: Vector3 = TP.LOADS[kind]
			for e: Array in [["R", Vector3(0.10, 0.10, -0.33)]] if kind == "sack" else [["L", Vector3(-size.x * 0.5, 0.1, 0)], ["R", Vector3(size.x * 0.5, 0.1, 0)]]:
				var h: Vector3 = (p.parts["Fore" + e[0]] as Node3D).global_transform * Vector3(0, -float(p.fore) * 0.86, 0)
				var g := h.distance_to(x * (e[1] as Vector3))
				if g > off: off = g; worst = "%s, %s %s %.1f" % [kind, e[0], p.key_was, p.talk_t]
				if g > 0.2: floating += 1
	ok("what a man carries is in his hands", floating == 0, "%d frames not; at most %.2f m from them (%s)" % [floating, off, worst])
	ok("the loads get about", F.hauled >= 4, "%d set down in two and a half minutes by %d men" % [F.hauled, F.people.filter(func(p): return p.role == "dock").size()])
	for l: Dictionary in F.loads:
		var by: Array = F.people.filter(func(p): return is_same(p.load, l))
		var on: Array = F.berths.filter(func(b): return is_same(b.load, l))
		if by.size() + on.size() != 1: ok("every load is in one place", false, "%d men, %d places" % [by.size(), on.size()])
	# ---- the day round
	var where := {}
	for h: float in [7.2, 8.2, 10.0, 11.0, 15.0, 16.5, 19.5]:
		G.minutes = h * 60.0
		for i in 30 * 60:
			await process_frame
			if i % 90 == 0:
				for p: Dictionary in F.people: if p.arrived and p.target.has("craft"): where[p.target.craft] = where.get(p.target.craft, 0) + 1
		for p: Dictionary in F.people:
			if p.arrived: acts[p.doing] = acts.get(p.doing, 0) + 1
	ok("people use what stands about", where.size() >= mini(3, F.handy.size()), "%s of %s" % [where, F.handy.keys()])
	ok("and find plenty to do", acts.size() >= 12, str(acts))
	ok("nobody has lost his way", F.teleports <= 3, "%d of %d trips" % [F.teleports, F.trips])
	# ---- walls that are not there
	var plan = T.plan
	var held := 0
	var tight := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.26; cap.height = 1.5
	tight.shape = cap; tight.collision_mask = 1 | 8 | T.EDGE_LAYER
	var sp: PhysicsDirectSpaceState3D = T.get_world_3d().direct_space_state
	var list := []
	for e: Array in T.pieces:
		var solid: String = e[0] if ":" in e[0] else "kit_%s:%s" % [plan.layout.spec.kit, e[0]]
		if not load("res://scripts/town_solids.gd").has(solid): continue
		var mesh: AABB = (e[1] as MeshInstance3D).mesh.get_aabb()
		var x: Transform3D = e[1].transform
		var free := 0
		for k in 16:                                               # a step from its leaves, its ropes, its staves: a man can stand there, unless something else does
			var u := Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0))
			var c := mesh.get_center()
			var r := minf(mesh.size.x * 0.5 / maxf(0.001, absf(u.x)), mesh.size.z * 0.5 / maxf(0.001, absf(u.z))) + 0.34 / maxf(absf(u.x), absf(u.z))
			var q := x * Vector3(c.x + u.x * r, 0, c.z + u.z * r)
			tight.transform = Transform3D(Basis.IDENTITY, Vector3(q.x, T.ground_y(Vector2(q.x, q.z)) + 1.0, q.z))
			if sp.intersect_shape(tight, 1).is_empty(): free += 1
		if free < 5: held += 1; list.append([e[0], free])
	ok("one can stand close beside nearly everything", held <= T.pieces.size() / 12, "%d of %d hemmed in %s" % [held, T.pieces.size(), str(list).left(300)])
	var strips := 0
	for i in range(2, plan.quay.size() - 2, 2):                 # from the quay straight inland: no gap in the ground one may walk on
		var n: Vector2 = plan.quay[i][1]
		var gone := false
		for d in range(1, 26):
			var q: Vector2 = plan.quay[i][0] - n * d
			var w: bool = plan.walkable(q) or plan.building_at(q) >= 0
			if gone and w and plan.inside_outline(q): strips += 1; break
			if not w and plan.height(q) > 0.4: gone = true
	ok("no strip between the quay and the streets is shut off", strips == 0, "%d places" % strips)
	var green := 0
	for n: MultiMeshInstance3D in T.find_children("Green_*", "MultiMeshInstance3D", false, false): green += n.multimesh.instance_count
	ok("it is green", green > 1500, "%d patches and bushes" % green)
	print("TOWN LIFE TEST ", "PASSED" if bad == 0 else "FAILED (%d)" % bad)
	quit(bad)
