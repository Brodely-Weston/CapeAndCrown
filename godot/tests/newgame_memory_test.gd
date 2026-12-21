extends SceneTree
## Stage 1.69: starting a new game over and over must not keep adding memory. Starts London, then games in four other
## seas, then London twice more (NEWGAME_IDS=a,b,... for another list; NEWGAME_N=8 for London that many times), and
## reports the engine's memory and object counts after each. London's last start must cost no more than its first
## (within 40 MB: the routing grids are built on the first long search, wherever that is), and the last two starts
## no more than 5 MB between them. (Each new game used to add the harbours' obstacles once more, and the material
## cache kept every texture of every ship and town ever seen: some 40-140 MB a new sea.)
##   godot --headless -s tests/newgame_memory_test.gd
func _mon() -> Dictionary:
	return {"static": Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6,
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))}


func _initialize() -> void:
	await process_frame
	var G = root.get_node("Game")
	var M = root.get_node("Merchants")
	while not M.ready_done: await process_frame
	var ids: Array = []
	if OS.get_environment("NEWGAME_IDS") != "":
		ids = Array(OS.get_environment("NEWGAME_IDS").split(","))
		ids.append(ids[0])
	elif OS.get_environment("NEWGAME_N") != "":
		for i in int(OS.get_environment("NEWGAME_N")):
			ids.append("london")
	else:
		ids = ["london", "seville", "genoa", "constantinople", "kilwa", "london", "london"]
	var rows: Array = []
	for i in ids.size():
		G.start_scenario(String(ids[i]))
		await create_timer(0.2).timeout
		while G._travelling: await process_frame
		for k in 30: await process_frame
		var m := _mon()
		rows.append(m)
		print("NEWGAME %2d %-10s static %7.1f MB  objects %7d  nodes %6d  orphans %5d  resources %6d" % [i + 1, ids[i],
			m.static, m.objects, m.nodes, m.orphans, m.resources])
	var first: float = float(rows[0].static)
	var last: float = float(rows[-1].static)
	var prev: float = float(rows[-2].static)
	print("NEWGAME first %s %.1f MB, last %.1f MB (%+.1f); the last two starts %+.1f MB" % [ids[0], first, last, last - first, last - prev])
	print("NEWGAME %s" % ("ok" if last - first < 40.0 and absf(last - prev) < 5.0 else "LEAK"))
	quit()
