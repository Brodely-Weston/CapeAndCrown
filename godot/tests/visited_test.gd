extends SceneTree
## Stage 1.88: only ports the captain has been in are on his charts: his home at the start, a new one once he docks there (and he is
## told so, once), a scenario's own port and not Lisbon, and all of it kept in a save. Shots of the map if there is a screen.
##   godot --headless -s tests/visited_test.gd
var bad := 0
func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func shot(n: String) -> void:
	for i in 4: await process_frame
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v_%s.png" % n)

func _run() -> void:
	await process_frame
	var G = root.get_node("Game"); var W = root.get_node("World"); var L = root.get_node("Loading"); var Q = root.get_node("Quests")
	var S = load("res://scripts/save_game.gd")
	G.new_game()
	ok(G.visited.keys() == ["lisbon"], "a new game: %s" % [G.visited.keys()])
	G.arrival = "from_town"
	change_scene_to_file("res://scenes/main.tscn")
	for i in 20: await process_frame
	while L.active: await process_frame
	var m = current_scene
	m.port_screen.close()
	m._on_set_sail()
	m.world_map.open()
	await shot("one")
	m.world_map.close()
	var said: Array = []
	var n0: int = m.hud._log.get_child_count()
	m._enter_port(W.port_by_id("sines"))
	ok(G.visited.has("sines") and G.visited.size() == 2, "docked at Sines: %s" % [G.visited.keys()])
	var log_text := func() -> int: return m.hud._log.find_children("*", "Label", true, false).filter(func(l): return "marked on your chart" in l.text).size()
	ok(log_text.call() == 1, "he is told so")
	m._enter_port(W.port_by_id("sines"))
	ok(log_text.call() == 1, "once only")
	m.port_screen.close(); m._on_set_sail()
	Q.start_story("first_errand"); Q.active[0].at = 5
	ok(Q.places().size() == 1 and not G.visited.has("lagos"), "an errand's own mark is still shown where he is sent")
	m.world_map.open()
	await shot("two")
	m.world_map.set_zoom(1000.0)
	await shot("world")
	m.world_map.close()
	S.write(5, m.save_state(), "test")
	var d: Dictionary = S.peek(5)
	S.delete(5)
	ok(d.game.visited == ["lisbon", "sines"], "saved: %s" % [d.game.visited])
	var f := FileAccess.open(S.path(5), FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()
	G.new_game()
	ok(S.load_slot(5) and G.visited.keys() == ["lisbon", "sines"], "and loaded")
	S.delete(5)
	for i in 20: await process_frame
	while L.active: await process_frame
	G.start_scenario("london")
	ok(G.visited.keys() == ["london"], "a test start knows its own port: %s" % [G.visited.keys()])
	print("VISITED ", "ALL OK" if bad == 0 else "PROBLEMS %d" % bad)
	quit()
