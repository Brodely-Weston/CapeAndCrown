extends SceneTree
## Stage 1.93: guns. Every kind makes sense; sets, slots and the most guns a ship may carry; founders sell what they should; other ships are armed within their limits; without guns, or
## without shot, nothing is fired; each set loads at its own pace; the odds shown are the odds met; each kind of shot does its own harm; the battle view and the sign of a fight.
##   godot --headless --fixed-fps 30 -s tests/guns_test.gd
var bad := 0

func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var G = root.get_node("Game"); var C = root.get_node("Combat"); var W = root.get_node("World"); var M = root.get_node("Merchants"); var L = root.get_node_or_null("Loading"); var F = root.get_node("Fleet")
	var GU = load("res://scripts/guns.gd"); var SF = load("res://scripts/ship_fittings.gd")
	var D: Dictionary = GU.data()
	var odd: Array = []
	for k: String in D.guns:
		var g: Dictionary = D.guns[k]
		if GU.icon("gun_" + k) == null or int(g.sizes[0]) < 2 or int(g.sizes[1]) > 16 or int(g.sizes[0]) % 2 or int(g.sizes[1]) % 2 or g.takes.is_empty(): odd.append(k)
		for s in g.takes: if not D.shot.has(s) or GU.icon("shot_" + s) == null: odd.append([k, s])
		if not g.takes[0] in ["stone", "iron", "lead"]: odd.append([k, "no ball of its own"])
		if W.ports.filter(func(p): return k in GU.sold_at(p) or k in GU.later_at(p)).is_empty(): odd.append([k, "sold nowhere"])
	ok(odd.is_empty() and D.guns.size() >= 16 and D.shot.size() == 6, "%d guns and %d kinds of shot, pictured, in sets of 2 to 16, all of them for sale somewhere %s" % [D.guns.size(), D.shot.size(), odd])
	ok(GU.sold_at(W.port_by_id("lisbon")).has("culverin") and not GU.sold_at(W.port_by_id("lisbon")).has("general") and GU.sold_at(W.port_by_id("elmina")).size() > 0, "Lisbon sells: %s" % [GU.sold_at(W.port_by_id("lisbon"))])
	var none: Array = W.ports.filter(func(p): return GU.sold_at(p).is_empty())
	print("      ports without a founder: %d of %d" % [none.size(), W.ports.size()])
	# ---- every hull armed within her limits
	odd = []
	for id in W.ships:
		if not (W.ships[id] is Dictionary): continue
		for u in 12:
			var s := {"type": id, "uid": u}
			var f: Dictionary = GU.fit_out(s)
			var n: int = GU.count(f)
			if n > GU.room(id) or (GU.room(id) > 0 and n < GU.room(id) * 0.6) or (GU.room(id) == 0 and n > 0): odd.append([id, n, GU.room(id), f.cannon])
			for c in f.cannon: if c != "" and (GU.parts(c)[1] < 2 or GU.parts(c)[1] > 16): odd.append([id, c])
	ok(odd.is_empty(), "other ships carry what they may and no more %s" % [odd.slice(0, 6)])
	# ---- at sea
	G.new_game()
	G.arrival = "from_town"
	change_scene_to_file("res://scenes/main.tscn")
	while not (M.ready_done and current_scene and (L == null or not L.active)): await process_frame
	for i in 10: await process_frame
	var m = current_scene
	var ps = m.port_screen
	ok(GU.count(SF.of(-1)) == 4 and C.player_batteries().port[0].n == 2, "the barca begins with four swivels, two a side")
	G.gold = 100000
	ps._port = W.port_by_id("lisbon")
	ps._select("nau")
	ok(GU.count(SF.of(-1)) == 0 and C.player_batteries().is_empty(), "a hull from the yard has empty slots")
	ok(ps.buy_guns("saker", 4) and ps.buy_guns("falconet", 4) and GU.count(SF.of(-1)) == 8, "guns bought go into her empty slots: %s" % [SF.of(-1).cannon])
	SF.store("gun:falcon:8")
	ok(SF.guns_over(-1, 2, "gun:falcon:8") == 6 and not SF.fit(-1, "cannon", 2, "gun:falcon:8") and int(G.components["gun:falcon:8"]) == 1, "eight more would be six too many for a nau's ten: refused")
	SF.store("gun:falcon:2")
	ok(SF.fit(-1, "cannon", 2, "gun:falcon:2") and GU.count(SF.of(-1)) == 10, "two more fill her")
	ok(not SF.fit(-1, "cannon", 0, "gun:falcon:8") and SF.fit(-1, "cannon", 0, "gun:falcon:2") == false, "nor in the place of four")
	var gold: int = G.gold
	ok(ps.sell_guns("gun:falcon:8") and G.gold == gold + GU.price("gun:falcon:8") / 2, "the founder gives half for them")
	G.shot = {}
	ok(ps.buy_shot("iron", 100) and ps.buy_shot("lead", 100) and ps.buy_shot("bar", 40) and ps.buy_shot("hail", 40) and ps.buy_shot("fire", 40) and G.shot.iron == 100, "shot %s" % [G.shot])
	ps.close()
	m._on_set_sail()
	for i in 5: await process_frame
	M.fleets.clear()
	var ship = m.ship
	# ---- firing: the slots, the magazine, the loading
	C.shot_kind = "iron"
	ok(C.player_fire("port") == "fired" and G.shot.iron == 95 and G.shot.lead == 100, "the port side fires 5 balls of iron %s" % [G.shot])
	ok(C.player_fire("port") == "loading" and C.player_fire("starboard") == "fired", "one side loads, the other fires")
	for i in 8 * 30 + 20: await process_frame
	var pv: Dictionary = C.preview("port", C.battery_dir("port", ship.heading))
	ok(pv.pieces.any(func(p): return p.left <= 0.0) and pv.pieces.any(func(p): return p.left > 0.0), "each set loads at its own pace %s" % [pv.pieces.map(func(p): return [p.kind, snappedf(p.left, 0.1)])])
	var keep: Dictionary = G.shot.duplicate()
	G.shot = {}
	ok(C.player_fire("port") in ["no shot"], "an empty magazine fires nothing")
	G.shot = keep
	# ---- the odds
	var out: Array = []
	for d in [40.0, 90.0, 150.0, 210.0]: out.append(snappedf(C.chance("saker", "iron", d), 0.01))
	ok(out[0] > out[1] and out[1] > out[2] and out[2] > out[3] and out[3] > 0.15 and out[0] < 0.96 and C.chance("saker", "iron", 230.0) == 0.0, "a saker's odds fall with the distance, at 40, 90, 150 and 210 m: %s" % [out])
	var foe: Dictionary = M.debug_pirates_at("skiff", Vector2(ship.position.x, ship.position.z), 0.0, false)
	for i in range(foe.ships.size() - 1, 0, -1): foe.ships.remove_at(i)
	var s: Dictionary = foe.ships[0]
	s.max_hp = 100000.0
	var place := func(d: float) -> void:
		s.hp = s.max_hp
		s.speed = 0.0
		ship.speed = 0.0
		s.held = true
		s.pos = Vector2(ship.position.x, ship.position.z) + C.battery_dir("port", ship.heading) * d
	for d in [50.0, 120.0]:
		var told := 0.0
		var hits := 0
		var spread: Array = []
		for r in 240:
			C.player_reload.clear(); C.shots.clear()
			G.shot = {"iron": 100, "lead": 100}
			place.call(d)
			pv = C.preview("port", C.battery_dir("port", ship.heading))
			told += pv.hits
			C.player_fire("port", C.battery_dir("port", ship.heading))
			var now: int = C.shots.filter(func(x): return x.hit).size()
			hits += now
			spread.append(now)
		ok(absf(hits - told) < told * 0.10 and spread.max() - spread.min() <= 3, "at %d m he is told %.2f of 5 balls will strike, and %.2f do; never fewer than %d nor more than %d" % [int(d), told / 240.0, hits / 240.0, spread.min(), spread.max()])
	C.shots.clear()
	# ---- what each shot does
	s.max_hp = 60.0
	var hurt := {}
	for kind: String in ["iron", "bar", "hail", "fire"]:
		for k in ["rig", "burn", "mix"]: s.erase(k)
		s.crew = 40
		s.mix = {"experienced": 40}
		C.shot_kind = kind
		var sum := [0.0, 0.0, 0.0, 0.0]          # the mean of eight broadsides: one alone is five balls, and a matter of luck
		for n in 8:
			for k in ["rig", "burn", "mix"]: s.erase(k)
			s.crew = 40
			s.mix = {"experienced": 40}
			C.player_reload.clear(); C.shots.clear(); C._burning.clear()
			G.shot = {"iron": 100, "lead": 100, "bar": 100, "hail": 100, "fire": 100}
			place.call(35.0)
			C.player_fire("port", C.battery_dir("port", ship.heading))
			for i in 25:
				await process_frame
				s.pos = Vector2(ship.position.x, ship.position.z) + C.battery_dir("port", ship.heading) * 35.0
			var got := [60.0 - float(s.hp), 1.0 - float(s.get("rig", 1.0)), 40.0 - float(s.crew), maxf(0.0, s.get("burn", 0.0))]
			for k in 4: sum[k] += got[k] / 8.0
		hurt[kind] = sum.map(func(x: float) -> float: return snappedf(x, 0.01))
	print("      hull, sails, hands, fire: ", hurt)
	ok(hurt.iron[0] > hurt.bar[0] and hurt.iron[0] > hurt.hail[0] and hurt.bar[1] > hurt.iron[1] * 2.0 and hurt.hail[2] > hurt.iron[2] and hurt.fire[3] > 5.0 and hurt.iron[3] == 0.0, "iron for the hull, bar for the rigging, hail for the men, wildfire burns")
	# ---- a fight, seen
	var B = m.battle
	foe.foes = {"player": 60.0}
	for i in 30: await process_frame
	ok(C.in_fight and B._show > 0.5, "blades are out while a foe is near")
	B.main.rig.yaw = PI * 0.5
	Input.action_press("aim")
	for i in 40: await process_frame
	ok(B.aiming and B._panel.visible and B._fan.visible and B.side in ["port", "starboard"], "Shift: the %s battery, %s | %s | %s" % [B.side, B._title.text, B._target.text, B._odds.text])
	var was: String = B.side
	B.main.rig.yaw = -PI * 0.5
	for i in 10: await process_frame
	ok(B.side != was and B.side in ["port", "starboard"], "look the other way: %s" % B.side)
	C.player_reload.clear()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	var before: int = C.log_counts.fired
	m._unhandled_input(ev)
	ok(C.log_counts.fired == before + 5, "the left button fires")
	ev = ev.duplicate(); ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
	var had: String = C.shot_kind
	m._unhandled_input(ev)
	ok(C.shot_kind != had, "the wheel changes the shot: %s to %s" % [had, C.shot_kind])
	Input.action_release("aim")
	for i in 3: await process_frame
	ev = ev.duplicate(); ev.button_index = MOUSE_BUTTON_LEFT
	C.player_reload.clear()
	before = C.log_counts.fired
	m._unhandled_input(ev)
	ok(not B.aiming and not B._fan.visible and C.log_counts.fired == before, "without Shift a click fires nothing")
	M.fleets.clear()
	for i in 30 * 9: await process_frame
	ok(not C.in_fight and B._show == 0.0, "and the blades are put up when it is over")
	# ---- a corsair shoots at us, and we at her, with her own guns
	for i in 30:                                            # (some corsairs sail a hull of the country, with no place for a gun)
		M.fleets.clear()
		foe = M.debug_pirates_at("skiff", Vector2(ship.position.x + 90.0, ship.position.z), ship.heading, true)
		if GU.room(foe.ships[0].type) > 0: break
	foe.foes = {"player": 60.0}
	var hp: float = ship.hp
	for i in 30 * 60:
		await process_frame
		if ship.hp < hp - 0.5: break
		foe.ships[0].pos = Vector2(ship.position.x, ship.position.z) + C.battery_dir("port", ship.heading) * 50.0            # (a skiff would run from a nau; a roqueira carries no further than this)
		foe.ships[0].heading = ship.heading
	ok(ship.hp < hp, "corsairs' guns: %s; our hull %.0f of %.0f" % [foe.ships.map(func(x): return x.get("fittings", {}).get("cannon", [])), ship.hp, ship.max_hp])
	# ---- a galley
	M.fleets.clear()
	ship.docked = true
	ps._port = W.port_by_id("lisbon")
	ps._select("fusta")
	ps.buy_guns("falconet", 6)
	ship.docked = false
	ok(C.player_batteries().keys() == ["bow"] and C.player_batteries().bow[0].n == 6 and C.side_toward(Vector2(1, 0)) == "bow", "a fusta has all six in the bow")
	# ---- saved and brought back
	var SG = load("res://scripts/save_game.gd")
	var keep_file := FileAccess.get_file_as_string(SG.path(5)) if SG.exists(5) else ""
	SG.write(5, m.save_state(), "test")
	var was_ := JSON.stringify([G.shot, G.fittings.cannon, C.shot_kind])
	var d5: Dictionary = SG.peek(5)
	ok(JSON.stringify(d5.game.shot).length() > 4 and d5.game.fittings.cannon[0] == "gun:falconet:6" and d5.game.shot_kind == C.shot_kind, "saved: %s" % was_)
	if keep_file == "": SG.delete(5)
	else: FileAccess.open(SG.path(5), FileAccess.WRITE).store_string(keep_file)
	print("GUNS ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)
