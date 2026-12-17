extends SceneTree
## Stage 1.65: the World Map. Opens on the ship; zoomed all the way out the whole world is in view; all the way in
## it is at the minimap's scale and goes no closer; the wheel zooms about the pointer; dragging moves it; east and
## west wrap; M and Esc close it, and the helm is left alone while it is open.
##   godot --headless -s tests/world_map_test.gd
func _initialize() -> void:
	await process_frame
	var G = root.get_node("Game")
	var W = root.get_node("World")
	G.arrival = "from_town"
	G.port_id = "lisbon"
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10: await process_frame
	var m = current_scene
	m.port_screen.close()
	m._on_set_sail()
	for i in 5: await process_frame
	var problems: Array = []
	var wm = m.world_map
	var ev := InputEventAction.new()
	ev.action = "map"
	ev.pressed = true
	Input.parse_input_event(ev)
	for i in 6: await process_frame
	var sp := Vector2(m.ship.position.x, m.ship.position.z)
	var sq: Vector2 = wm.to_screen(sp)
	print("MAP open %s, map size %s, centre %s, ship %s at %s on the map, scale %.1f m/px" % [wm.visible, wm._map.size, wm.center_now(), sp, sq, wm.scale_now()])
	if not wm.visible: problems.append("M did not open the map")
	if not Rect2(Vector2.ZERO, wm._map.size).grow(-20.0).has_point(sq): problems.append("the ship is not in view on opening")
	# (centred on her, unless the chart's north or south edge stops it)
	var half_h: float = wm._map.size.y * 0.5 * wm.scale_now()
	var want_z: float = clampf(sp.y, W.z0 + half_h, W.z0 + wm._full_h - half_h) if half_h * 2.0 < wm._full_h else W.z0 + wm._full_h * 0.5
	if absf(wm.center_now().x - sp.x) > 1.0 or absf(wm.center_now().y - want_z) > 1.0: problems.append("not centred on the ship")
	# all the way out
	for i in 40: wm.zoom(1.25, wm._map.size * 0.5)
	var vis_w: float = wm._map.size.x * wm.scale_now()
	var vis_h: float = wm._map.size.y * wm.scale_now()
	print("MAP out: scale %.1f m/px shows %.0f x %.0f km of a %.0f x %.0f km world" % [wm.scale_now(), vis_w / 1000.0, vis_h / 1000.0, wm._full_w / 1000.0, wm._full_h / 1000.0])
	if vis_w < W.wrap_w - 1.0 or vis_h < wm._full_h - 1.0: problems.append("zoomed out, the whole world isn't in view")
	if vis_w > W.wrap_w * 1.01 and vis_h > wm._full_h * 1.01: problems.append("zoomed out further than the world")
	# all the way in, about a point: that point stays under the pointer
	var at := Vector2(wm._map.size.x * 0.3, wm._map.size.y * 0.6)
	for i in 12: wm.zoom(0.8, at)
	var before: Vector2 = wm.to_world(at)
	wm.zoom(0.8, at)
	var drift: float = before.distance_to(wm.to_world(at))
	for i in 40: wm.zoom(0.8, at)
	var mini: float = m.hud.MINIMAP_SPAN / m.hud.MINIMAP_PX
	print("MAP in: scale %.2f m/px (minimap %.2f m/px); the point under the pointer moved %.1f m on a zoom step" % [wm.scale_now(), mini, drift])
	if absf(wm.scale_now() - mini) > 0.01: problems.append("closest zoom is not the minimap's scale")
	if drift > wm.scale_now() * 3.0 + 1.0: problems.append("wheel zoom doesn't hold the pointer's spot")
	# drag: the map follows the mouse
	var c0: Vector2 = wm.center_now()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	wm._on_map_input(press)
	var mv := InputEventMouseMotion.new()
	mv.relative = Vector2(-200, 120)
	mv.position = Vector2(300, 300)
	wm._on_map_input(mv)
	press.pressed = false
	wm._on_map_input(press)
	var moved: Vector2 = wm.center_now() - c0
	print("MAP drag (-200, +120) px -> centre moved %s m (expect %s)" % [moved, Vector2(200, -120) * wm.scale_now()])
	if moved.distance_to(Vector2(200, -120) * wm.scale_now()) > 1.0: problems.append("drag did not move the map")
	# east-west wrap: dragging far east comes round to the same place
	var cw: Vector2 = wm.center_now()
	wm._center.x += W.wrap_w
	wm._clamp()
	print("MAP wrap: centre after a full turn east %.0f (was %.0f)" % [wm.center_now().x, cw.x])
	if absf(wm.center_now().x - cw.x) > 1.0: problems.append("no east-west wrap")
	# helm amidships while it is open; M closes
	Input.action_press("turn_left")
	await process_frame
	await process_frame
	print("MAP helm while open: %.2f" % m.ship.turn_input)
	if absf(m.ship.turn_input) > 0.001: problems.append("helm answers while the map is open")
	Input.action_release("turn_left")
	Input.parse_input_event(ev)
	for i in 3: await process_frame
	print("MAP closed by M: %s" % [not wm.visible])
	if wm.visible: problems.append("M did not close the map")
	Input.parse_input_event(ev)
	for i in 3: await process_frame
	print("MAP reopened by M: %s" % wm.visible)
	if not wm.visible: problems.append("M did not reopen the map")
	var esc := InputEventAction.new()
	esc.action = "pause"
	esc.pressed = true
	Input.parse_input_event(esc)
	for i in 3: await process_frame
	print("MAP closed by Esc: %s, pause menu open %s" % [not wm.visible, m.pause.is_open()])
	if wm.visible: problems.append("Esc did not close the map")
	if m.pause.is_open(): problems.append("Esc opened the pause menu too")
	print("WORLD MAP PROBLEMS %s" % [problems])
	quit()
