extends SceneTree
## Stage 2.34: Lagos, the second town that can be walked in, and what having two of them means.
##   the first errand passes through it without taking its taverns for the one in Lisbon; its houses have their own names, its keepers
##   their own words, and each of two taverns its own keeper, board and beds; the people of a town are the same whenever one comes, and
##   not those of the other; and going to and fro between the two keeps nothing it needn't.
##   godot --headless --path . -s tests/lagos_test.gd
var bad := 0
var Q; var G; var W; var M; var L

func ok(c: bool, what: String, more := "") -> void:
	print(("ok    " if c else "FAIL  ") + what + ("  --  " + more if more != "" else ""))
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func frames(n: int) -> void: for i in n: await process_frame

func town(port: String, arrival := "in_town") -> Node:
	G.port_id = port
	G.arrival = arrival
	change_scene_to_file("res://scenes/town.tscn")
	await frames(2)
	while not current_scene or not current_scene.get("ready_to_play"): await process_frame
	await frames(3)
	return current_scene

## Before the counter of the keeper of this house.
func to_keeper(t: Node, post: String) -> bool:
	t.hud.hide_dialog()
	for p in t.folk.people:
		if p.role != "keeper" or p.post != post: continue
		for r in [1.6, 2.0, 2.5, 3.0]:
			for i in 16:
				var q: Vector3 = p.node.global_position + Vector3(cos(i * TAU / 16), 0, sin(i * TAU / 16)) * float(r)
				if t.town.room_at(q).is_empty(): continue
				t.player.global_position = q + Vector3(0, 0.05, 0)
				await frames(2)
				if t._near_is_keeper and t._near.post == post: return true
	return false

func who(t: Node) -> String:
	var l := PackedStringArray()
	for p in t.folk.people: l.append("%s %s %s" % [p.role, p.title, p.place])
	return "|".join(l)

func mb() -> float: return Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0

func _run() -> void:
	await process_frame
	Q = root.get_node("Quests"); G = root.get_node("Game"); W = root.get_node("World"); M = root.get_node("Merchants"); L = root.get_node_or_null("Loading")
	G.new_game()
	Q.new_game()
	G.time_scale = 0.0
	G.minutes = 11.0 * 60.0 + 55.0
	Q.start_story("first_errand")
	var e: Dictionary = Q.active[0]
	for i in e.steps.size(): if e.steps[i].get("who", "") == "Store": e.at = i
	G.cargo = {"salt": 9.0, "wine": 5.0}
	var t: Node = await town("lagos")
	# ---- the errand
	ok(t.town.pid == "lagos" and G.port_id == "lagos", "ashore in Lagos")
	ok(Q.town_place() == "Ship", "a measure of salt short: back to the ship and the market", Q.town_place())
	ok(Q.awaited() == "Store" and Q.scene_with("Tavern").is_empty(), "nobody in Lagos is waiting up for him")
	var at: int = e.at
	Q.note("enter", {"place": "Tavern"}); Q.note("talk", {"who": "Tavern"}); Q.note("agree", {"who": "Tavern"}); Q.note("leave", {"place": "Home"})
	ok(e.at == at, "and nothing done in its tavern counts for the one in Lisbon")
	# (Stage 2.35: the goods are for the factor of the salt-house, into his own hands)
	var store: Dictionary = t.town.plan.buildings.filter(func(b): return b.key == "Store")[0]
	ok(await to_keeper(t, "Store"), "the factor is in his salt-house")
	t._interact()
	ok(t.hud.dialog_open() and t.hud._opts.size() == 1, "he asks for what he was promised", t.hud._d_text.text.left(70))
	t.hud.choose(0)
	ok(e.at == at and not Q.has_item("letter_lagos") and t.hud.dialog_open(), "nine measures of salt won't do", t.hud._d_text.text.left(70))
	t.hud.choose(0)
	G.cargo["salt"] = 10.0
	await frames(3)
	ok(Q.town_place() == "Store" and t._mark.visible == (t._inside != "Store"), "now the way is to him")
	t.player.global_position = Vector3(store.step.x + store.az.x * 4.0, store.y + 0.3, store.step.y + store.az.y * 4.0)
	await frames(4)
	ok(t._mark.visible and Vector2(t._mark.global_position.x, t._mark.global_position.z).distance_to(store.step) < 1.5, "the gold mark is over his door")
	ok(await to_keeper(t, "Store"), "to him again")
	var purse: int = G.gold
	t._interact()
	ok(t.hud._opts.size() == 2 and e.at == at, "he can have them, or not yet")
	t.hud.choose(0)
	ok(Q.has_item("letter_lagos") and e.at == at + 1 and G.gold > purse and not G.cargo.has("salt") and int(G.cargo.wine) == 1, "ten of salt and four of wine are his, for %d ducats and the letter" % (G.gold - purse), t.hud._d_text.text.left(70))
	t.hud.hide_dialog()
	t.player.global_position = Vector3(store.step.x + store.az.x * 4.0, store.y + 0.3, store.step.y + store.az.y * 4.0)
	ok(Q.town_place() == "Ship", "the letter is for Lisbon: back aboard", Q.town_place())
	await frames(3)
	ok(t._mark.visible and Vector2(t._mark.global_position.x, t._mark.global_position.z).distance_to(Vector2(t.exit_zone.global_position.x, t.exit_zone.global_position.z)) < 2.0, "and the gold mark is over the ship")
	# ---- its houses
	var names := {}
	var twice: Array = []
	for b in t.town.plan.buildings:
		if b.role == "" or b.role in ["Guard", "Timber"]: continue
		var n: String = t.about(b.key, b.role).get("name", "")
		if n == "" or names.has(n): twice.append(b.key)
		names[n] = b.key
	ok(twice.is_empty() and names.size() >= 16, "every special house has a name of its own", str(names.keys()))
	for p in t.folk.people.filter(func(x): return x.role == "keeper"):
		if String(t.about(p.post, p.key).get("line", "")) == "": ok(false, "nothing to say: " + p.post)
	ok(t._boards.size() == 2, "a board in each tavern", str(t._boards))
	for post: String in ["Tavern", "Tavern2", "Inn", "Inn2"]:
		ok(await to_keeper(t, post), "to the counter of " + post)
		t._interact()
		var said: String = t.hud._d_text.text
		ok(t.hud.dialog_open() and t.hud._opts.size() >= 2 and said != "", "he has his own words and his trade", said.left(60))
	t.hud.hide_dialog()
	var keepers: Array = t.folk.people.filter(func(p): return p.role == "keeper")
	ok(keepers.all(func(p): return t.folk.keeper_present(p.key, p.post)), "towards noon every keeper is at his place", str(keepers.filter(func(p): return not t.folk.keeper_present(p.key, p.post)).map(func(p): return p.post)))
	var lagos := who(t)
	var count: int = t.folk.people.size()
	# ---- to and fro
	var lisbon := ""
	var seen: Array = []
	for k in 4:
		var t0 := Time.get_ticks_msec()
		t = await town("lisbon")
		var a := Time.get_ticks_msec() - t0
		if k == 0: lisbon = who(t)
		else: ok(who(t) == lisbon, "Lisbon's people are who they were")
		t0 = Time.get_ticks_msec()
		t = await town("lagos")
		ok(who(t) == lagos, "and those of Lagos")
		await frames(20)
		seen.append(mb())
		print("      Lisbon in %.1f s, Lagos in %.1f s: %.0f MB, %d objects, %d nodes, %d orphans" % [a / 1000.0, (Time.get_ticks_msec() - t0) / 1000.0, mb(), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	ok(lagos != lisbon and count >= 100, "two towns of different people", "%d in Lagos" % count)
	ok(seen[3] - seen[1] < 12.0, "going to and fro keeps nothing", str(seen.map(func(m): return int(m))))
	print("LAGOS TEST ", "ALL OK" if bad == 0 else "PROBLEMS %d" % bad)
	quit(1 if bad else 0)
