extends SceneTree
## Stage 1.35: each test scenario starts docked in its capital with its ship, a full crew, 150,000 ducats and the port
## screen open, and that port's shipyard offers only its own hulls.
##   godot --headless -s tests/scenario_test.gd
## (Stage 1.68: SCEN_PART=p/n runs every n-th scenario from the p-th, as one process starting all of them in turn
## outgrew the test machine's memory)
func _initialize() -> void:
	await process_frame
	var G = root.get_node("Game")
	var W = root.get_node("World")
	var bad := 0
	var part: PackedStringArray = OS.get_environment("SCEN_PART").split("/")
	var p := int(part[0]) if part.size() == 2 else 0
	var n := maxi(1, int(part[1])) if part.size() == 2 else 1
	var idx := -1
	for sc in G.SCENARIOS:
		if sc[0] == "story": continue
		idx += 1
		if idx % n != p: continue
		G.start_scenario(sc[0])
		await create_timer(0.2).timeout
		while G._travelling: await process_frame
		for i in 10: await process_frame
		var m = current_scene
		var ok: bool = m != null and m.has_method("_start_at_sea") and m.port_screen.visible and m.ship.type_id == sc[3] \
			and G.port_id == sc[2] and G.gold == 150000 and m.ship.crew_count == int(W.ships[sc[3]].crew_max)
		var offered: Array = []
		for b in m.port_screen._ship_buttons: offered.append(b.get_meta("id"))
		var yard: Array = W.port_by_id(sc[2]).ships
		for id in offered:
			if not (id in yard) and not String(id).begins_with("used:") and not id in ["tubeboat", "rowboat"]: ok = false
		print("SCENARIO %-15s %s  port %s ship %s crew %d gold %d  yard offered %s" % [sc[0], "ok " if ok else "BAD", G.port_id, m.ship.type_id, m.ship.crew_count, G.gold, offered])
		if not ok: bad += 1
	print("SCENARIOS bad: %d" % bad)
	quit()
