extends SceneTree
## Stage 2.41: whoever works at something has it in his hands; no two loads lie in one place on the quay, and none hangs in the air; a town changes from blocks to houses all at once;
## those who may be hired always look the same.
##   godot --headless --path godot --fixed-fps 30 -s tests/in_hand_test.gd

var bad := 0


func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var W: Node = root.get_node("World")
	var K: Node = root.get_node("Captains")
	var CR = load("res://scripts/character_rig.gd")
	var TP = load("res://scripts/town_poses.gd")
	var S = load("res://scripts/sitters.gd")
	var O = load("res://scripts/officers.gd")
	# ---- hands
	var p: Dictionary = CR.spawn(load("res://scripts/clothing.gd").look("iberia", "man", "", RandomNumberGenerator.new()))
	p.id = 1
	p.sex = "M"
	root.add_child(p.node)
	var none: Array = []
	for what: String in ["hammer", "mallet", "low", "saw", "knead", "throw_pot", "weave", "twist", "sew", "mend", "write", "wipe", "wares", "sweep", "draw", "dip", "scrub", "fish", "guard", "toss"]:
		TP.act(p, what, 1.0)
		TP.put_away(p)
		if not p.has("in_hand") or not p.in_hand.values().any(func(n: Node3D) -> bool: return n.visible and n.mesh.get_surface_count() > 0): none.append(what)
	ok("whoever works at something has it in his hands", none.is_empty(), str(none))
	TP.act(p, "hips", 1.0)
	TP.put_away(p)
	ok("and puts it away after", not p.in_hand.values().any(func(n: Node3D) -> bool: return n.visible))
	p.node.free()
	# ---- who may be hired
	var odd: Array = []
	for port: Dictionary in W.ports:
		for c: Dictionary in K.market(port, 0) + O.market(port, 0):
			var l: Dictionary = S.of(c)[0]
			if var_to_str(l) != var_to_str(S.of(c.duplicate())[0]) or (l.kind == "woman") != (c.get("sex", "m") == "f") or l.wear.is_empty() or c.region == "": odd.append(c.name)
	ok("each captain and officer has looks of his own, always the same", odd.is_empty(), str(odd.slice(0, 5)))
	# ---- the quay
	G.arrival = "in_town"
	G.port_id = "lagos"
	G.minutes = 600.0
	G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame
	await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	for i in 10: await physics_frame
	var F: Node3D = s.folk
	s.player.global_position = F.berths[F.berths.size() / 2].place.pos + Vector3(1.4, 0.2, 0)
	var men: Array = F.people.filter(func(q: Dictionary) -> bool: return q.role == "dock")
	var wrong := {}
	var talked := 0
	for i in 30 * 100:
		await process_frame
		for m: Dictionary in men:
			if m.haul == "lift" and float(m.haul_t) > 0.55 and m.talk_t <= 0.0 and talked < 6:
				F.talk(m, "Mind your back, Captain")
				talked += 1
		if i == 1500: for m: Dictionary in men: F._set_activity(m, "work", true)             # (as after hours that were passed at once)
		if i % 5 != 0: continue
		for x: int in F.loads.size():
			var A: Dictionary = F.loads[x]
			var held := men.filter(func(m: Dictionary) -> bool: return is_same(m.load, A)).size()
			var laid: int = F.berths.filter(func(b: Dictionary) -> bool: return is_same(b.load, A)).size()
			var lifting := men.any(func(m: Dictionary) -> bool: return m.haul == "lift" and is_same(m.berth.load, A))
			if held + laid != 1: wrong["held or laid %d times" % (held + laid)] = A.kind
			if laid == 1 and not lifting:
				var b: Dictionary = F.berths.filter(func(q: Dictionary) -> bool: return is_same(q.load, A))[0]
				if A.node.global_position.distance_to(b.ground.origin) > 0.05: wrong["not on the ground"] = A.kind
			for y in x:
				var B: Dictionary = F.loads[y]
				if not lifting and laid == 1 and F.berths.any(func(q: Dictionary) -> bool: return is_same(q.load, B)) and A.node.global_position.distance_to(B.node.global_position) < 1.0: wrong["two in one place"] = A.kind
	ok("every load lies in a place of its own or is in somebody's hands", wrong.is_empty() and F.hauled > 3, "%s, %d set down, %d spoken to in the middle of it" % [wrong, F.hauled, talked])
	# ---- a town from afar
	var L = load("res://scripts/town_lod.gd")
	var h := Node3D.new()
	var near := Node3D.new()
	var far := Node3D.new()
	h.add_child(near)
	h.add_child(far)
	h.set_meta("lod", [[near], far, Vector3.ZERO])
	L._show(h, false)
	var both := false
	var swaps := 0
	var was := false
	for d: float in range(1300, 800, -7) + range(990, 1035, 3) + range(1035, 990, -3):
		L.swap(h, Vector3(d, 0, 0))
		if near.visible == far.visible: both = true
		if near.visible != was: swaps += 1
		was = near.visible
	ok("a town is blocks or houses, never both, and does not waver at the edge", not both and swaps == 1 and near.visible, "%d changes" % swaps)
	h.free()
	print("IN HAND: %s" % ("all good" if bad == 0 else "%d wrong" % bad))
	quit(bad)
