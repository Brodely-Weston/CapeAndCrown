extends SceneTree
## Stage 1.75: a new game in Lisbon: not a wave or a gull behind the loading screen, nor under the prologue's title and
## chart; the sea is heard once the film shows it, falls silent as the film ends, and the harbour is heard in the town.
##   godot --headless --fixed-fps 30 -s tests/hush_test.gd
var bad := 0

func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var L = root.get_node("Loading"); var G = root.get_node("Game")
	var world := AudioServer.get_bus_index("World")
	ok(world > 0 and AudioServer.get_bus_send(AudioServer.get_bus_index("Ambience")) == "World" and AudioServer.get_bus_send(AudioServer.get_bus_index("SFX")) == "World"
		and AudioServer.get_bus_send(AudioServer.get_bus_index("Music")) == "Master", "sea and guns go through the World bus, music does not")
	var MU = root.get_node("Music")
	MU.enabled = true                    # (off when headless)
	MU._play("lantern_watch")            # the menu's tune
	var theme_from := -1                 # the shot the theme was first heard in
	var early := 0
	var theme_ashore := false
	G.new_game()
	G.arrival = "prologue"
	G.travel("res://scenes/main.tscn", "Test")
	var live := 0            # frames the sea ran behind the screen, and how many of them could be heard
	var heard := 0
	var by_shot := {}        # shot -> [quietest, loudest]
	var skipped := false
	var town_live := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400000:
		await process_frame
		var sc := current_scene
		if sc == null: continue
		var loud := 0.0 if AudioServer.is_bus_mute(world) else db_to_linear(AudioServer.get_bus_volume_db(world))
		if L.active and theme_from < 0 and sc.scene_file_path.ends_with("main.tscn") and MU._last == MU.THEME: early += 1
		if L.active:
			if not paused and sc.has_node("RegionAudio"):
				if sc.scene_file_path.ends_with("main.tscn"): live += 1
				else: town_live += 1
				if loud > 0.0: heard += 1
			continue
		if sc.scene_file_path.ends_with("town.tscn"):
			var t1 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t1 < 2500: await process_frame       # (it comes up over a second and more)
			theme_ashore = MU.playing() and MU._last == MU.THEME
			ok(L.world_sound == 1.0 and not AudioServer.is_bus_mute(world), "ashore in Lisbon the harbour is heard")
			break
		var p = sc.prologue
		if p == null or p._i < 0 or p._i >= p._shots.size() or p._done: continue
		if theme_from < 0 and MU.playing() and MU._last == MU.THEME: theme_from = p._i
		var r: Array = by_shot.get(p._i, [9.0, 0.0])
		by_shot[p._i] = [minf(r[0], loud), maxf(r[1], loud)]
		if p._i == 3 and p._t > 4.0 and not skipped:
			skipped = true
			# no key or click hurries it on
			var was := [p._i, p._t]
			for what in [KEY_SPACE, KEY_ENTER, KEY_M, KEY_F5, KEY_F9, MOUSE_BUTTON_LEFT]:
				var ev: InputEvent
				if what == MOUSE_BUTTON_LEFT:
					ev = InputEventMouseButton.new()
					ev.button_index = what
				else:
					ev = InputEventKey.new()
					ev.keycode = what
					ev.physical_keycode = what
				ev.pressed = true
				Input.parse_input_event(ev)
				await process_frame
			ok(p._i == was[0] and p._t - was[1] < 0.5 and not sc.world_map.visible and not paused and not L.active, "Space, Enter, a click, the map and the quick keys do nothing")
			# Esc holds film and music together
			var esc := InputEventKey.new()
			esc.keycode = KEY_ESCAPE
			esc.physical_keycode = KEY_ESCAPE
			esc.pressed = true
			Input.parse_input_event(esc)
			for i in 3: await process_frame
			var t_was: float = p._t
			for i in 60: await process_frame
			ok(paused and sc.pause.is_open() and p._t == t_was and MU._player.stream_paused and sc.pause._save.disabled, "Esc: the pause menu, film and music both held, no saving")
			sc.pause.close()
			for i in 10: await process_frame
			ok(p._i == was[0] and p._t > t_was and MU.playing(), "and both go on from there")
			p._skip()                    # (the tests' way to the end)
	print("      behind the screen: sea %d frames, town %d; by shot %s" % [live, town_live, by_shot])
	ok(live > 10 and heard == 0, "the sea runs %d frames behind the loading screen, none heard" % live)
	ok(by_shot.has(1) and by_shot[0][1] == 0.0 and by_shot[1][1] == 0.0, "silence under the title and the chart")
	ok(by_shot.has(2) and by_shot[2][1] == 1.0, "the India fleet: the sea is heard")
	ok(by_shot.has(3) and by_shot[3][0] == 1.0, "and stays from one sea shot to the next")
	ok(theme_from == 0 and early < 6, "the main theme opens with the title, as the screen lifts (shot %d, %d frames before)" % [theme_from, early])
	ok(theme_ashore, "the film cut short, it plays on ashore")
	ok(L.film_sound == 1.0, "the film's hush is lifted")
	print("HUSH: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
