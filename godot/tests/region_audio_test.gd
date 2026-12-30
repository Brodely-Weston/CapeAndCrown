extends SceneTree
## Stage 1.72: every people's coast has its music and its sounds, every file is there and used, and the right things are
## heard in the right places. (godot --headless -s tests/region_audio_test.gd)
var bad := 0
var world
var music
var game

func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void:
	_run.call_deferred()

func at(lon: float, lat: float) -> Vector2:
	return Vector2((lon + 20.0) * 1500.0, -(lat - 36.0) * 1500.0)

func _run() -> void:
	await process_frame
	world = root.get_node("World"); music = root.get_node("Music"); game = root.get_node("Game")
	var R = load("res://scripts/regions.gd")
	var RA = load("res://scripts/region_audio.gd")
	# 1. every nation is in one region, once; every region has tunes
	var seen := {}
	var missing: Array = []
	for r in R.NATIONS:
		if not R.TUNES.has(r): missing.append(r)
		for n in R.NATIONS[r]:
			if seen.has(n): missing.append("twice: " + n)
			seen[n] = r
	for p in world.ports:
		if R.of_port(p) == "": missing.append(p.nation)
		elif R.of_port(p) != "" and not R.TUNES.has(R.of_port(p)): missing.append(p.id)
	ok(missing.is_empty(), "%d ports of %d nations, each in a region with tunes %s" % [world.ports.size(), seen.size(), missing])
	# 2. files: all there, all used
	var used := {}
	for r in R.TUNES:
		for t in R.TUNES[r]: used["music/" + t] = true
	for t in R.CREW: used["music/" + t] = true
	used["music/" + music.THEME] = true
	for d in R.SEAS.values() + [R.NIGHT_SEA]:                    # (Stage 2.56)
		for t in d: used["music/" + t] = true
	for c in load("res://scripts/wildlife.gd").CALLS.values(): for t in c: used["region/" + t] = true
	for t in ["splash_0", "splash_1", "splash_big"]: used["region/" + t] = true
	for r in R.SHORE: used["region/shore_" + R.SHORE[r]] = true
	for c in R.CALLS:
		for s in c.s: used["region/" + s] = true
	for b in ["woods_day", "woods_night", "jungle_day", "jungle_night", "palm_shore", "dry_wind", "ice_wind", "harbour", "tavern"]: used["region/" + b] = true
	var TF = load("res://scripts/townsfolk.gd")
	for v: String in ["m", "w", "b", "g"]:                      # (Stage 2.53)
		for n in 4:
			for i in 6: used["region/say_%s_%d_%d" % [v, n, i]] = true
	for v: String in ["shoe", "bare"]:
		for on: String in ["stone", "earth", "wood", "leaf"]:
			for how: String in ["walk", "run"]:
				for i in 4: used["region/step_%s_%s_%s_%d" % [v, on, how, i]] = true
	for v: String in ["open", "shut", "locked", "knock"]: used["region/door_" + v] = true
	var CA = load("res://scripts/crew_audio.gd")          # (Stage 1.90: life aboard, and more waves)
	for d in [CA.SHIP, CA.CREW]:
		for k in d:
			for i in int(d[k]): used["region/" + ("%s_%d" % [k, i] if int(d[k]) > 1 else k)] = true
	for i in 4: used["region/swell_%d" % i] = true
	for i in 10: used["region/seabird_%d" % i] = true          # (Stage 2.59)
	for i in 3: used["region/hull_lap_%d" % i] = true       # (Stage 2.21: the sea's own)
	var lost: Array = []
	for u in used:
		if not ResourceLoader.exists("res://assets/audio/%s.ogg" % u): lost.append(u)
	var idle: Array = []
	for d in ["music", "region"]:
		for f in DirAccess.get_files_at("res://assets/audio/" + d):
			if f.ends_with(".ogg") and not used.has(d + "/" + f.get_basename()): idle.append(f)
	ok(lost.is_empty() and idle.is_empty(), "%d sound files, none missing %s, none unused %s" % [used.size(), lost, idle])
	# 3. the right region for a place
	for e in [["lisbon", "iberia"], ["venice", "italy"], ["london", "north"], ["bergen", "baltic"], ["kholmogory", "russia"], ["constantinople", "levant"],
			["calicut", "india"], ["sakai", "japan"], ["guangzhou", "china"], ["demak", "java"], ["ternate", "spice"], ["kilwa", "swahili"], ["elmina", "guinea"],
			["santo_domingo", "antilles"], ["cempoala", "mexico"], ["chanchan", "andes"], ["ushuaia", "south"], ["waikiki", "polynesia"], ["skidegate", "northwest"], ["naha", "ryukyu"]]:
		var p: Dictionary = world.port_by_id(e[0])
		var got: String = "no such port" if p.is_empty() else R.at_place(Vector2(p.dock[0], p.dock[1]))
		if got != e[1]: ok(false, "%s is in %s (%s)" % [e[0], e[1], got])
	ok(true, "twenty ports looked up")
	ok(R.at_place(at(-40, 32)) == "ocean", "mid-Atlantic: " + R.at_place(at(-40, 32)))
	ok(R.at_place(at(-25, 2)) == "calms", "the doldrums: " + R.at_place(at(-25, 2)))
	ok(R.at_place(at(0, 82)) == "ice" and R.at_place(at(-40, -68)) == "ice", "the pack ice, north and south")
	var a: Dictionary = R.nearest_port(at(179.9, -18))[0]
	var b: Dictionary = R.nearest_port(at(-179.9, -18))[0]
	ok(a.nation == "Fiji" and b.nation == "Fiji", "over the date line: %s, %s" % [a.id, b.id])
	# 4. the picker: never the same twice running, mostly the region's own, nothing foreign
	for r in R.TUNES:
		for night in [false, true]:
			var own := 0; var last := ""; var foreign := 0; var rep := 0
			for i in 400:
				var t: String = music.pick(r, night)
				if t == last: rep += 1
				if R.TUNES[r].has(t): own += 1
				elif not R.CREW.has(t): foreign += 1
				last = t
				music._last = t
			if rep > 0 or foreign > 0 or own < 180: ok(false, "%s %s: own %d/400, foreign %d, repeats %d" % [r, "night" if night else "day", own, foreign, rep])
	ok(true, "400 picks for each region by day and by night")
	# 5. the sounds of a shore
	var ra: Node3D = RA.new()
	var cam := Camera3D.new()
	root.add_child(cam)
	ra.camera = cam
	root.add_child(ra)
	ra.set_process(false)
	var heard := func(id: String, minutes: float, off := 0.0) -> Array:
		var p: Dictionary = world.port_by_id(id)
		cam.global_position = Vector3(p.dock[0], 5, p.dock[1]) + Vector3(off, 0, 0)
		game.minutes = minutes
		ra.look()
		var s: Array = []
		for c in ra.calls_here(): s.append_array(c.s)
		return [ra.wanted().keys(), s, ra.land]
	world.storm = 0.0
	var h: Array
	h = heard.call("lisbon", 720.0); print("      Lisbon noon ", h)
	ok("woods_day" in h[0] and "harbour" in h[0] and "church_bell" in h[1] and "gull_0" in h[1], "Lisbon at noon: harbour, bells, gulls")
	h = heard.call("lisbon", 60.0); print("      Lisbon night ", h)
	ok("woods_night" in h[0] and not ("harbour" in h[0]) and not ("gull_0" in h[1]) and "owl" in h[1], "Lisbon by night: crickets, no harbour, no gulls")
	h = heard.call("malacca", 720.0); print("      Malacca ", h)
	ok("jungle_day" in h[0] and "gibbon" in h[1] and not ("church_bell" in h[1]) and not ("howler" in h[1]), "Malacca: jungle, gibbons, no church bell")
	h = heard.call("hormuz", 720.0); print("      Hormuz ", h)
	ok("dry_wind" in h[0] and "coppersmith" in h[1] and not ("church_bell" in h[1]), "Hormuz: desert wind, the coppersmiths")
	h = heard.call("cempoala", 6.0 * 60.0); print("      Cempoala dawn ", h)
	ok(not ("cock" in h[1]) and "howler" in h[1], "Cempoala at dawn: howlers, and no cock crows in Mexico in 1502")
	h = heard.call("waikiki", 720.0); print("      Waikiki ", h)
	ok("palm_shore" in h[0] and not ("parrot_0" in h[1]), "Waikiki: palms")
	h = heard.call("ushuaia", 720.0); print("      Ushuaia ", h)
	ok("penguin_0" in h[1] and "seal_0" in h[1], "Ushuaia: penguins and seals")
	cam.global_position = Vector3(at(-40, -45).x, 5, at(-40, -45).y); ra.look()
	var sea: Array = []
	for c in ra.calls_here(): sea.append_array(c.s)
	ok(ra.wanted().is_empty() and "albatross" in sea and not ("gull_0" in sea), "the South Atlantic: an albatross, whales, no land %s %s" % [ra.wanted(), sea])
	cam.global_position = Vector3(at(0, 82).x, 5, at(0, 82).y); ra.look()
	ok("ice_wind" in ra.wanted() and "ice_crack_0" in str(ra.calls_here()), "the pack ice: wind and cracking")
	# no place without beds near land; how often each habitat comes up
	var count := {}
	for p in world.ports:
		cam.global_position = Vector3(p.dock[0], 5, p.dock[1]); game.minutes = 720.0; ra.look()
		count[ra.land] = count.get(ra.land, 0) + 1
		if ra.wanted().is_empty() or ra.calls_here().is_empty(): ok(false, "%s is silent (coast %d m)" % [p.id, world.coast_distance(p.dock[0], p.dock[1])])
		if ra.land == "ice": print("      ice at ", p.id)
	ok(true, "all %d ports have sound: %s" % [world.ports.size(), count])
	# 6. it runs: beds fade in and out, calls come and go, the shore plays and holds the music back
	heard.call("lisbon", 720.0)
	ra.set_process(true)
	ra._call = 0.0; ra._music = 0.0
	music._wait = 1.0
	var t := 0.0
	var most := 0
	while t < 12.0:
		await process_frame
		t += root.get_process_delta_time()
		if ra._call > 2.0: ra._call = 0.5
		most = maxi(most, ra.get_child_count())
	ok(ra._beds.has("woods_day") and ra._beds.woods_day.volume_db > -12.0 and ra._beds.woods_day.playing, "the beds are up: %s" % [ra._beds.keys()])
	ok(ra._beds.woods_day.stream.loop, "and loop")
	ok(is_instance_valid(ra._shore) and ra._shore.playing and music._wait > 20.0, "music from the shore, the next tune held %d s" % music._wait)
	ok(most > 3, "%d sounds at once" % most)
	cam.global_position = Vector3(at(-40, 30).x, 5, at(-40, 30).y)
	t = 0.0
	while t < 8.0:
		await process_frame
		t += root.get_process_delta_time()
	ok(ra._beds.is_empty(), "out at sea the land falls silent %s" % [ra._beds.keys()])
	ra.queue_free(); cam.queue_free()
	await process_frame
	print("REGION AUDIO: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
