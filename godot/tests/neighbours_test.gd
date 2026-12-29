extends SceneTree
## Stage 2.55: doors that open to a hand, and are locked at night; knocking; friends, presents, what a friend's door and a friend's shop are good for; and all of it kept in a save.
##   godot --headless --path godot --fixed-fps 30 -s tests/neighbours_test.gd      (PORT=lagos)
var bad := 0

func _initialize() -> void: _run.call_deferred()

func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])

func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var FR: Node = root.get_node("Friends")
	var IV: Node = root.get_node("Inventory")
	G.new_game()
	G.port_id = OS.get_environment("PORT") if OS.has_environment("PORT") else "lagos"
	G.arrival = "in_town"; G.minutes = 700.0; G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame; await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	var F = s.folk
	var T = s.town
	var V = s.visits
	var P: CharacterBody3D = s.player
	var before := func(b: Dictionary, off: float) -> void:
		var q: Vector2 = b.sill + b.az * off
		P.global_position = Vector3(q.x, T.ground_y(q) + (0.25 if off > 0.0 else 0.35), q.y)
		P.velocity = Vector3.ZERO
		P.face(atan2(b.az.x, b.az.y))
	# ---- every door
	var homes: Array = T.plan.buildings.filter(func(b): return b.role == "" and b.trade == "" and not b.leaves.is_empty() and not F.homes.get(b.key, {}).get("residents", []).filter(func(p): return p.role != "child").is_empty())
	var kinds := {}
	for b in T.plan.buildings: if not b.leaves.is_empty(): kinds[b.type] = b
	ok("houses with doors", homes.size() > 10, "%d homes, %d kinds of building" % [homes.size(), kinds.size()])
	var stops: Array = []
	var opens: Array = []
	for type: String in kinds:
		var b: Dictionary = kinds[type]
		before.call(b, 1.0)
		for i in 5: await physics_frame
		s.cam_rig.yaw = atan2(b.az.x, b.az.y)
		var inward: float = (Vector2(P.global_position.x, P.global_position.z) - b.sill).dot(b.az)
		for i in 45:                                  # he walks at it: shut
			P.velocity = Vector3(-b.az.x, 0, -b.az.y) * 2.4 + Vector3(0, -0.5, 0)
			P.move_and_slide()
			P._step_up(Vector3(-b.az.x, 0, -b.az.y))
			await physics_frame
		inward = (Vector2(P.global_position.x, P.global_position.z) - b.sill).dot(b.az)
		if inward < -0.4: stops.append("%s %.2f" % [type, inward])
		before.call(b, 0.8)
		await process_frame; await process_frame
		var d: Dictionary = T.door_before(P.global_position, atan2(b.az.x, b.az.y))
		if d.is_empty() or d.key != b.key: opens.append("%s not before him" % type); continue
		b.ajar = true
		for i in 25: await process_frame
		if b.open < 0.99 or not b.shutter.disabled: opens.append("%s %.2f" % [type, b.open])
		b.ajar = false
		for i in 25: await process_frame
		if b.open > 0.6: opens.append("%s stays open" % type)
	ok("a shut door keeps him out", stops.is_empty(), str(stops))
	ok("and opens to his hand, and shuts", opens.is_empty(), str(opens))
	# ---- by day a home is not locked, at night it is; the tavern never
	var home: Dictionary = homes[0]
	before.call(home, 0.9)
	await process_frame
	ok("by day the door is not locked", V.prompt(home).contains("Open"), V.prompt(home))
	G.minutes = 1430.0
	for p in F.people: F._set_activity(p, F._activity(p, G.minutes), true)
	for i in 3: await process_frame
	ok("at night it is", V.locked(home), V.prompt(home))
	var no: Array = T.plan.buildings.filter(func(b): return b.role in ["Tavern", "Inn"] and V.locked(b))
	ok("the tavern and the inn are open", no.is_empty())
	var shut: Array = T.plan.buildings.filter(func(b): return not b.leaves.is_empty() and V.locked(b))
	ok("the town is locked up", shut.size() > homes.size() * 0.8, "%d of %d doors" % [shut.size(), T.plan.buildings.size()])
	# ---- a knock
	V.use(home)
	var who: Dictionary = V.waiting.get("p", {})
	ok("somebody gets up for it", not who.is_empty(), "%s, %s" % [who.get("name", ""), who.get("nature", "")])
	var t := 0
	while not s.hud.dialog_open() and t < 30 * 40:
		await process_frame
		t += 1
	ok("comes to the door, and speaks", s.hud.dialog_open(), "after %.1f s: %s" % [t / 30.0, s.hud._d_text.text])
	ok("a stranger isn't asked in", not s.hud._opts.any(func(o): return String(o[0]).contains("I'll come in")))
	ok("he stands in the open doorway", home.open > 0.9 and Vector2(who.node.global_position.x, who.node.global_position.z).distance_to(home.sill) < 1.8)
	# ---- a present he likes
	var taste: Dictionary = FR.tastes(who)
	var best := ""
	for id: String in IV.D.items: if IV.item(id).get("gift", []).any(func(g): return g in taste.love) and FR.refuses(who, id) == "": best = id
	IV.add(best, 5)
	var was: float = FR.points(who)
	V._present(who, home)
	ok("the things to give are shown", s.gifts.visible and s.gifts._grid.get_child_count() > 0, "%d" % s.gifts._grid.get_child_count())
	s.gifts._done(best)
	ok("what he is fond of counts for a good deal", FR.points(who) - was >= 12.0, "%s (%s): +%.0f: %s" % [best, taste.love, FR.points(who) - was, s.hud._d_text.text.replace("\n", " ")])
	ok("but not twice in a day", not FR.give(who, best).done and IV.count(best) == 4)
	FR.add(who, 40.0)
	s._good_day()
	for i in 30 * 9: await process_frame
	ok("he goes back to bed", who.act != "door", who.act)
	var n := 0
	while not (who.arrived and who.act == "sleep") and n < 30 * 60:
		await process_frame
		n += 1
	home.want = 0.0; home.ajar = false
	for i in 40: await process_frame
	before.call(home, 0.9)
	await process_frame
	V.use(home)
	t = 0
	while not s.hud.dialog_open() and t < 30 * 40:
		await process_frame
		t += 1
	var opts: Array = s.hud._opts
	ok("a friend is asked in", opts.size() > 1 and String(opts[0][0]).contains("come in"), str(opts.map(func(o): return o[0])))
	var things: int = IV.stacks.reduce(func(a, o): return a + int(o.n), 0)
	s.hud.choose(0)
	ok("and given something", IV.stacks.reduce(func(a, o): return a + int(o.n), 0) == things + 1, s.hud._d_text.text.replace("\n", " "))
	s._good_day()
	ok("and the door is open to him for the night", not V.locked(home))
	# ---- a shopkeeper who likes him
	var k: Dictionary = {}
	for p in F.people: if p.role == "keeper" and s.shop_kind(p) != "": k = p; break
	if not k.is_empty():
		ok("a stranger buys nothing at night", V.after_hours(k).is_empty())
		var full: int = IV.price("silver_ring")
		FR.add(k, 50.0)
		ok("a friend does", not V.after_hours(k).is_empty(), k.title)
		s._shop(k, s.shop_kind(k))
		ok("and pays a little less", IV.price("silver_ring") < full and IV.price("silver_ring") > full * 0.85, "%d for %d" % [IV.price("silver_ring"), full])
		s.shop.close()
		ok("others pay the whole price", IV.price("silver_ring") == full)
	# ---- the page of people
	s.inventory.open()
	s.inventory.turn_to(true)
	for i in 3: await process_frame
	ok("they are in his book", s.inventory._people._list.get_child_count() == FR.known.size() and s.inventory._people._text.text.length() > 40, s.inventory._people._text.text.replace("\n", " / "))
	s.inventory.close()
	# ---- out of the hold
	G.cargo["pepper"] = 3.0
	ok("a lot of the cargo opened", FR.open_lot("pepper") and IV.count("good:pepper") == FR.LOT and G.cargo.pepper == 2.0 and IV.item("good:pepper").name != "", IV.item("good:pepper").name)
	# ---- kept
	var d: Dictionary = JSON.parse_string(JSON.stringify({"f": FR.save_state(), "i": IV.save_state()}))
	var pts: float = FR.points(who)
	FR.new_game(); IV.new_game()
	ok("a new game knows nobody", FR.points(who) == 0.0)
	FR.load_state(d.f); IV.load_state(d.i)
	ok("and a saved one does", absf(FR.points(who) - pts) < 0.01 and IV.count("good:pepper") == FR.LOT, "%f %f, %d" % [pts, FR.points(who), IV.count("good:pepper")])
	# ---- everybody is glad of something, and there is something for everybody
	var left: Array = []
	for p in F.people:
		if not IV.D.items.keys().any(func(id): return FR.worth(p, id)[0] == "love" and FR.refuses(p, id) == ""): left.append("%s %s" % [p.title, FR.tastes(p).love])
	ok("there is a present for everybody", left.is_empty(), str(left.slice(0, 5)))
	var lost: Array = IV.D.items.keys().filter(func(id): return IV.icon(id) == null)
	ok("every thing has its picture", lost.is_empty(), str(lost))
	print("NEIGHBOURS TEST: " + ("ALL OK" if bad == 0 else "%d FAILED" % bad))
	quit()
