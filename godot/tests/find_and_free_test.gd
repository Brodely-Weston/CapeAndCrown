extends SceneTree
## Stage 2.76: somebody looked for from the social tab shows on the minimap with the way to him; and whoever is stuck gets free: in a town back to the quay, at sea into open water.
var bad := 0
func ok(yes: bool, what: String, more: Variant = "") -> void:
	if not yes: bad += 1
	print("%s  %s  --  %s" % ["ok  " if yes else "FAIL", what, str(more).left(200)])


func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	var G := root.get_node("Game")
	var F := root.get_node("Friends")
	G.arrival = "in_town"; G.port_id = "lagos"; G.minutes = 660.0; G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame
	await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	for i in 30: await physics_frame
	var p: Dictionary = s.folk.people.filter(func(q: Dictionary) -> bool: return q.role == "keeper")[0]
	var key := "%s:%d" % [G.port_id, int(p.id)]
	F.known[key] = {"name": p.name, "title": p.title, "port": G.port_id}
	F.sought = key
	for i in 20: await physics_frame
	var m: Node = s.hud.minimap
	ok(m.sought != Vector2.INF and m.sought_text.contains(p.name), "the one looked for is on the minimap", m.sought_text)
	ok(m.sought.distance_to(Vector2(p.node.global_position.x, p.node.global_position.z)) < 3.0, "where he is", m.sought)
	F.sought = ""
	for i in 20: await physics_frame
	ok(m.sought == Vector2.INF, "and gone when nobody is looked for")
	var b: Dictionary = s.town.plan.buildings[10]
	s.player.global_position = b.at * Vector3(float(b.meta.size[0]) * 0.5, 1.0, 0.0)
	s.unstick()
	for i in 10: await physics_frame
	ok(s.player.global_position.distance_to(s.town.ship_at.spawn) < 2.0, "Unstuck in a town: back on the quay", s.player.global_position)
	G.arrival = ""
	change_scene_to_file("res://scenes/main.tscn")
	for i in 8: await process_frame
	var g: Node = current_scene
	while g.get("ship") == null: await process_frame
	for i in 30: await physics_frame
	var W := root.get_node("World")
	var at: Vector3 = g.ship.position
	var best := 0.0
	for r in range(10, 4000, 10):
		for k in 32:
			var q := Vector2(at.x, at.z) + Vector2.from_angle(k * TAU / 32.0) * r
			if best < 1.0 and W.height_at(q.x, q.y) > 1.0:
				best = W.height_at(q.x, q.y)
				g.ship.position = Vector3(q.x, 0, q.y)
	var dry: float = W.height_at(g.ship.position.x, g.ship.position.z)
	g.unstick()
	ok(dry > 0.0 and W.height_at(g.ship.position.x, g.ship.position.z) < -3.0, "Unstuck at sea: open water under her", "%.1f, then %.1f" % [dry, W.height_at(g.ship.position.x, g.ship.position.z)])
	print("FIND AND FREE ", "ALL OK" if bad == 0 else "%d BAD" % bad)
	quit(bad)
