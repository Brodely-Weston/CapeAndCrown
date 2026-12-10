extends SceneTree
## Stage 1.24b: swap from the barca to each other hull at the port screen, cast off and sail before the wind for a
## minute: every hull must gather way, and her crew must be her own full complement.
##   godot --headless -s tests/swap_test.gd
func _initialize() -> void:
	await process_frame
	var G = root.get_node("Game")
	var W = root.get_node("World")
	G.arrival = "from_town"
	G.port_id = "london"
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10: await process_frame
	var m = current_scene
	var open_sea := Vector2(17250.0, -14250.0)       # the open North Sea
	for id in W.ships:
		if id.begins_with("_"): continue
		m.port_screen._select(id)
		var s = m.ship
		var crew_ok: bool = s.crew_count == int(W.ships[id].crew_max) and not s.undermanned
		m.port_screen.close()
		m._on_set_sail()
		s.position = Vector3(open_sea.x, 0.0, open_sea.y)
		s.heading = PI / 2.0                          # heading west, up-river... any open course will do
		s.speed = 0.0
		W.wind_base = s.heading                       # wind blowing the way she heads: dead astern
		s.sail = 3
		if float(W.ships[id].speed) <= 0.0:
			s.toggle_oars()                           # the rowboat has no sail: row
		root.get_node("Combat").player_fire("port")    # (an unarmed boat must not choke on the order)
		var t := 0.0
		while t < 60.0:
			s._physics_process(0.1)
			t += 0.1
		print("SWAP %-10s crew %3d/%3d %s  undermanned %s  speed after 60 s %.1f kn (target %.1f kn%s)  sail set %.2f  eff %.2f  wrecked %s" % [id, s.crew_count,
			int(W.ships[id].crew_max), "ok" if crew_ok else "WRONG", s.undermanned, s.speed * 0.5, maxf(float(W.ships[id].speed), float(W.ships[id].oar_speed)) * 0.5, ", rowing" if s.rowing else "", s.sail_set, s.efficiency, s.wrecked])
		s.position = Vector3(open_sea.x, 0.0, open_sea.y)
		m._enter_port(m._current_port)
	quit()
