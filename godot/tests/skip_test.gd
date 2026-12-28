extends SceneTree
## Stage 2.45: every film and scene is skipped with Space, by a real key, and what follows is as if it had been watched: the prologue, the first morning, the corsair's entrance, the closing film.
##   godot --headless --path godot -s tests/skip_test.gd
var bad := 0
var G; var Q; var M; var L

func ok(c: bool, what: String, more := "") -> void:
	print(("ok    " if c else "FAIL  ") + what + ("  --  " + more if more != "" else ""))
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func until(f: Callable, secs := 240.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if f.call(): return true
		await process_frame
	return false

func space() -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_SPACE; e.keycode = KEY_SPACE; e.pressed = on
		Input.parse_input_event(e)
		Input.flush_buffered_events()

func scene(name: String) -> bool: return current_scene != null and current_scene.scene_file_path.ends_with(name) and not L.active

func _run() -> void:
	await process_frame
	G = root.get_node("Game"); Q = root.get_node("Quests"); M = root.get_node("Merchants"); L = root.get_node("Loading")
	# ---- the prologue
	G.new_game()
	G.arrival = "prologue"
	G.travel("res://scenes/main.tscn", "")
	await until(func(): return scene("main.tscn") and current_scene.prologue != null and current_scene.prologue._i >= 0)
	var film = current_scene.prologue
	for i in 10: await process_frame
	ok(film._hint.visible, "the prologue says how to skip it")
	paused = true
	space()
	await process_frame
	ok(film._i < film._shots.size(), "not behind the pause menu")
	paused = false
	space(); space()
	# ---- the first morning
	await until(func(): return scene("town.tscn") and current_scene.ready_to_play and current_scene.prologue != null)
	var t := current_scene
	ok(t != null and t.prologue.get_script().resource_path.ends_with("waking.gd") and Q.active.size() == 1, "Space: ashore in Lisbon, and the first errand begun")
	await until(func(): return t.prologue._r != {}, 30.0)
	for i in 20: await process_frame
	var t0 := Time.get_ticks_msec()
	space()
	await until(func(): return t.prologue == null, 30.0)
	for i in 3: await process_frame
	ok(t.hud.visible and t.player.is_physics_processing() and t.cam_rig.is_processing() and not t.player.rig.has("cover") and absf(t.player.rig.node.rotation.x) < 0.01 and not t._room.is_empty() and t._room.b.role == "Captain", "Space: up, and the player's, in his own room", "%.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	ok(t.player.input_enabled and not t.hud.dialog_open(), "he can walk")
	# ---- the corsair
	G.arrival = "from_town"
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await until(func(): return M.ready_done and scene("main.tscn") and current_scene.get("ambush") != null)
	for i in 10: await process_frame
	var m := current_scene
	m.port_screen.close()
	m.ship.docked = false
	m.ambush._enter(Vector2(m.ship.position.x + 300, m.ship.position.z))
	for i in 5: await process_frame
	t0 = Time.get_ticks_msec()
	space()
	await until(func(): return m.ambush._asking, 20.0)
	ok(m.ambush._asking and paused and m.ambush.film._black.modulate.a == 0.0 and Time.get_ticks_msec() - t0 < 3000, "Space: the corsair's challenge at once, and it still waits for an answer")
	space()
	await process_frame
	ok(m.ambush._asking, "which Space does not give")
	m.ambush.choose(false)
	for i in 5: await process_frame
	ok(m.prologue == null and m.hud.visible, "and on with the fight")
	# ---- the closing film
	G.film_back = {}
	G.arrival = "epilogue"
	G.travel("res://scenes/main.tscn", "")
	await process_frame
	await until(func(): return scene("main.tscn") and current_scene.prologue != null and current_scene.prologue._i >= 0)
	ok(current_scene.prologue.which == "free", "the closing film")
	space()
	await until(func(): return scene("town.tscn") and current_scene.ready_to_play)
	for i in 5: await process_frame
	ok(current_scene.prologue == null and current_scene.player.input_enabled, "Space: back in the town")
	print("SKIP TEST: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
