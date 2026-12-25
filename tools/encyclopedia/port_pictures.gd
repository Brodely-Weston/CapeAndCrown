extends SceneTree
# a view of every port from the water: PORTS=a,b or FROM=n STEP=m
var OUT := "res://../tools/encyclopedia/new/"
func _initialize() -> void: _r.call_deferred()
func _r() -> void:
	await process_frame
	var G = root.get_node("Game"); var M = root.get_node("Merchants"); var L = root.get_node_or_null("Loading"); var W = root.get_node("World")
	G.new_game(); G.ship_type = "barca"; G.arrival = "from_town"
	root.disable_3d = true
	change_scene_to_file("res://scenes/main.tscn")
	while not (M.ready_done and current_scene and (L == null or not L.active)): await process_frame
	var m = current_scene
	m.port_screen.close(); m._on_set_sail()
	for i in 5: await process_frame
	M.fleets.clear(); M.set_process(false)
	m.set_process(false); m.rig.set_process(false); m.ship.set_process(false); m.ship.set_physics_process(false); m.ship.visible = false
	for q in root.find_children("*", "CanvasLayer", true, false): q.visible = false
	var we = m.get("weather")
	print("weather ", we, " cam far ", m.rig.cam.far)
	var list: Array = []
	if OS.get_environment("PORTS") != "": list = Array(OS.get_environment("PORTS").split(","))
	else: for p in W.ports: if not FileAccess.file_exists(OUT + "port_" + p.id + ".webp"): list.append(p.id)
	if OS.get_environment("MAX") != "": list = list.slice(0, int(OS.get_environment("MAX")))
	m.terrain.view_radius = 2600.0
	m.towns.set_process(false)
	for id in list:
		var t0 := Time.get_ticks_msec()
		var p = W.port_by_id(id)
		var town := Vector2(p.town[0], p.town[1]); var dock := Vector2(p.dock[0], p.dock[1])
		var d := (dock - town).normalized()
		var size := town.distance_to(dock)
		var at := dock + d * (52.0 + size * 0.25) + d.orthogonal() * 30.0
		m.ship.position = Vector3(at.x, 0, at.y)
		G.minutes = 600.0
		m.terrain.update_around(m.ship.position, true)
		m.towns.ensure_town(id)
		var cam: Camera3D = m.rig.cam
		cam.fov = 44.0
		var gy: float = maxf(0.0, W.height_at(town.x, town.y))
		var h := 26.0 + minf(gy, 60.0) * 0.55
		cam.global_position = Vector3(at.x, h, at.y)
		cam.look_at(Vector3(town.x, gy * 0.8 + 3.0, town.y))
		m.ocean.position.x = at.x if m.ocean is Node3D else 0.0
		m.ocean.position.z = at.y
		for i in 3: await process_frame
		root.disable_3d = false
		for i in 2: await process_frame
		await RenderingServer.frame_post_draw
		var im: Image = root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(480, 270, Image.INTERPOLATE_LANCZOS); im.save_webp(OUT + "port_" + id + ".webp", true, 0.95)
		root.disable_3d = true
		m.towns._towns[id].node.queue_free(); m.towns._towns[id].node = null
		print(id, " ", Time.get_ticks_msec() - t0, " ms")
	print("DONE"); quit()
