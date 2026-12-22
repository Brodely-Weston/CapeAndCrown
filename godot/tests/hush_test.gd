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
		if L.active:
			if not paused and sc.has_node("RegionAudio"):
				if sc.scene_file_path.ends_with("main.tscn"): live += 1
				else: town_live += 1
				if loud > 0.0: heard += 1
			continue
		if sc.scene_file_path.ends_with("town.tscn"):
			for i in 60: await process_frame
			ok(L.world_sound == 1.0 and not AudioServer.is_bus_mute(world), "ashore in Lisbon the harbour is heard")
			break
		var p = sc.prologue
		if p == null or p._i < 0 or p._i >= p._shots.size() or p._done: continue
		var r: Array = by_shot.get(p._i, [9.0, 0.0])
		by_shot[p._i] = [minf(r[0], loud), maxf(r[1], loud)]
		if p._i == 3 and p._t > 4.0 and not skipped:
			skipped = true
			p._skip()
	print("      behind the screen: sea %d frames, town %d; by shot %s" % [live, town_live, by_shot])
	ok(live > 10 and heard == 0, "the sea runs %d frames behind the loading screen, none heard" % live)
	ok(by_shot.has(1) and by_shot[0][1] == 0.0 and by_shot[1][1] == 0.0, "silence under the title and the chart")
	ok(by_shot.has(2) and by_shot[2][1] == 1.0, "the India fleet: the sea is heard")
	ok(by_shot.has(3) and by_shot[3][0] == 1.0, "and stays from one sea shot to the next")
	ok(L.film_sound == 1.0, "the film's hush is lifted")
	print("HUSH: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
