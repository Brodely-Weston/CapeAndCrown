extends SceneTree
## Stage 2.68: a ship goes down: her people take to the water, there is only ever one of her, and she lies awash where she foundered and can be raised there.
##   godot --headless --path godot --fixed-fps 30 -s tests/sinking_test.gd          (--pics=/tmp/dir with a screen: pictures)

var bad := 0
var pics := ""
var n := 0


func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


func _shot(at: Vector3, side := Vector3(24, 9, 20)) -> void:
	if pics == "": return
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.far = 3000.0
	cam.global_position = at + side
	cam.look_at(at + Vector3(0, 1.0, 0))
	cam.make_current()
	for c: Node in root.find_children("*", "CanvasLayer", true, false): c.set("visible", false)
	paused = true
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	root.get_texture().get_image().save_jpg("%s/sink_%02d.jpg" % [pics, n])
	n += 1
	paused = false
	RenderingServer.render_loop_enabled = false
	cam.queue_free()


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var W: Node = root.get_node("World")
	var M: Node = root.get_node("Merchants")
	for a in OS.get_cmdline_user_args(): if a.begins_with("--pics="): pics = a.substr(7)
	if pics != "": RenderingServer.render_loop_enabled = false
	G.new_game()
	G.ship_type = "nau"
	G.ship_hp = -1.0
	G.crew_mix = {}
	G.port_id = "lisbon"
	G.wrecks = []
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await physics_frame
	var m: Node = current_scene
	var s: Node3D = m.ship
	m.port_screen.close()
	m._on_set_sail()
	var c := Vector2(s.position.x, s.position.z)
	var at := Vector2.INF                              # deep water, well off the harbour
	for r: float in [700.0, 1000.0, 1400.0, 2000.0, 3000.0, 4500.0, 7000.0, 10000.0]:
		for k in 24:
			var q := c + Vector2.from_angle(k * TAU / 24.0) * r
			if at == Vector2.INF and W.height_at(q.x, q.y) < -13.0 and W.height_at(q.x + 150, q.y) < -10 and W.height_at(q.x - 150, q.y) < -10 and W.height_at(q.x, q.y + 150) < -10 and W.height_at(q.x, q.y - 150) < -10: at = q
	ok("there is deep water off Lisbon", at != Vector2.INF, str(at))
	if at == Vector2.INF: print(c, " ", range(1, 12).map(func(k: int) -> String: return "%.0f:%s" % [k * 600.0, str(range(8).map(func(a: int) -> int: return int(W.height_at(c.x + cos(a * PI / 4) * k * 600.0, c.y + sin(a * PI / 4) * k * 600.0))))])); quit(1)
	if at == Vector2.INF: return
	s.position = Vector3(at.x, 0, at.y)
	s.speed = 0.0
	s.sail = 0
	for i in 20: await physics_frame
	var f: Dictionary = M.debug_pirates_at("fusta", at + Vector2(45, 0), 0.4, false)
	var her: Dictionary = f.ships[0]
	for i in 120:
		her.speed = 0.0
		await physics_frame
	var v: Dictionary = m.npcs.visual(int(her.uid))
	ok("she is drawn, and manned", not v.is_empty() and v.get("crew") != null, "%s, %d hands" % [her.type, int(her.crew)])
	M.damage_ship(her, 99999.0, "gunfire")
	for i in 4: await physics_frame
	ok("there is no second one of her while she goes down", G.wrecks.is_empty() and m.wrecks._nodes.is_empty())
	var A: Node = v.get("fled")
	ok("her people run for her side", A != null and A.people.size() >= 2, "%d" % (A.people.size() if A else 0))
	var most := 0
	for i in 60 * 34:
		await physics_frame
		if A and is_instance_valid(A): most = maxi(most, A.people.filter(func(p: Dictionary) -> bool: return p.state == "swim").size())
		if i in [330] and A: for p: Dictionary in A.people: if p.state == "leap" and p.has("m"): await _shot(p.pos, Vector3(5, 2, 4))
		if i in [260, 400, 600, 840, 1200, 1800]: await _shot(v.node.position, Vector3(16, 6, 15) if i < 300 else Vector3(26, 12, 26))
	if A and pics != "": for i: int in [0, 1, A.people.size() - 1]: await _shot(A.people[i].pos, Vector3(2.6, 1.5, 2.2))
	ok("and are all in the water before she is under", is_instance_valid(A) and most == A.people.size(), "%d of %d" % [most, A.people.size()])
	var y0: float = v.node.position.y
	var last: Transform3D = v.node.global_transform
	var jump := 0.0
	for i in 90:
		await physics_frame
		jump = maxf(jump, last.origin.distance_to(v.node.global_position) + rad_to_deg(last.basis.get_rotation_quaternion().angle_to(v.node.global_basis.get_rotation_quaternion())) * 0.05)
		last = v.node.global_transform
	ok("she is a wreck now, and the same that went down", G.wrecks.size() == 1 and m.wrecks._nodes.size() == 1 and is_same(m.wrecks._nodes[G.wrecks[0].id], v.node), "%d wrecks" % G.wrecks.size())
	ok("without a jump", jump < 0.12, "%.3f a frame at most" % jump)
	ok("her people swim on", is_instance_valid(A) and A.people.size() == most and A.crew.is_inside_tree())
	await _shot(v.node.position, Vector3(26, 12, 26))
	var lies: Vector3 = v.node.global_position
	for i in 60 * 60: await physics_frame
	ok("she lies where she foundered, awash", Vector2(lies.x - v.node.global_position.x, lies.z - v.node.global_position.z).length() < 0.05 and v.node.global_position.y > -5.5, "y %.1f, was %.1f" % [v.node.global_position.y, y0])
	await _shot(v.node.position, Vector3(26, 12, 26))
	G.fittings = {"special": ["eq_salvage"]}
	s.position = v.node.global_position + Vector3(16, 0, 0)
	s.position.y = 0.0
	s.speed = 0.0
	for i in 30: await physics_frame
	ok("and can be raised from there", m.wrecks.prompt().begins_with("F  —  Raise"), m.wrecks.prompt())
	# ---- and the captain's own
	m.wrecks.raising = {}
	s.position = Vector3(at.x - 60, 0, at.y - 60)
	for i in 10: await physics_frame
	s.apply_damage(1.0e6)
	for i in 60 * 14:
		await physics_frame
		if i in [200, 600]: await _shot(s.position, Vector3(20, 9, 18))
	ok("the captain's own people take to the water too", m._fled != null and m._fled.people.filter(func(p: Dictionary) -> bool: return p.state == "swim").size() > 1)
	m._rescue()
	for i in 900: await physics_frame
	ok("and he is put ashore with a rowboat and somebody in it", G.ship_type == "rowboat" and s.crew != null and is_instance_valid(s.crew) and ([s.crew.captain] + s.crew.rowers + s.crew.sailors).any(func(q: Dictionary) -> bool: return q.node.is_visible_in_tree()), "%s, visible %s, paused %s" % [G.ship_type, ([s.crew.captain] + s.crew.rowers).map(func(q: Dictionary) -> bool: return q.node.visible), paused])
	print("SINKING TEST: %s" % ("PASS" if bad == 0 else "%d FAILED" % bad))
	quit(bad)
