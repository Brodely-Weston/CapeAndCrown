extends SceneTree
## Stage 2.25: what a playtest found.
##  - every gun stands in the middle of its port, on every ship; and fired, run back, loaded and run out she is where she was, to the hair, having gone straight back and straight out
##  - Lisbon stands there whole from the first frame: no house with a distance at which it changes; the map shows the part of a house that is on it
##  - one is in a building when one has come into the room, not when one brushes past its open door or its apse
##  - whatever comes up at sea while Shift is held, the mouse is given back
##  - the crew is ready for a fight before it comes: nothing is made, dressed or worked out as it begins; a strange ship's people come aboard one a frame
##   godot --headless --fixed-fps 30 --path godot -s tests/playtest3_test.gd

var bad := 0
func ok(what: String, yes: bool, more = "") -> void:
	if not yes: bad += 1
	print("  ", "ok   " if yes else "FAIL ", what, "" if yes else "   %s" % str(more))


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	for n in ["Merchants"]:
		while not root.get_node(n).ready_done: await process_frame
	_ports()
	_recoil()
	await _town()
	await _sea()
	print("PLAYTEST 3: ALL OK" if bad == 0 else "PLAYTEST 3: %d FAILED" % bad)
	quit(0 if bad == 0 else 1)


func _ports() -> void:
	print("--- guns and their ports")
	var W = root.get_node("World")
	var SG = load("res://scripts/ship_guns.gd")
	var off: Array = []
	var n := 0
	for id: String in W.ships:
		var m: Node3D = load(load("res://scripts/ship.gd").model_path(id)).instantiate()
		root.add_child(m)
		if SG.has_mounts(m):
			var g = SG.new()
			g._model = m
			m.add_child(g)
			g._read()
			for side: String in g._mounts:
				for k: Dictionary in g._mounts[side]:
					if k.port == null: continue
					n += 1
					var inv: Transform3D = g._in_model(k.at).affine_inverse() * g._in_model(k.port)
					var lo := Vector3.INF
					var hi := -Vector3.INF
					for s in k.port.mesh.get_surface_count():
						for v: Vector3 in k.port.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
							lo = lo.min(inv * v)
							hi = hi.max(inv * v)
					if absf(lo.x + hi.x) * 0.5 > 0.06 or lo.y > 0.45 or (k.open != null and hi.y < 0.95): off.append("%s %s%d %.2v..%.2v" % [id, side, k.n, lo, hi])
		m.free()
	ok("each of %d gun places is behind the middle of its port, at its height" % n, off.is_empty() and n > 450, off)


func _recoil() -> void:
	print("--- fired and run out again")
	var SG = load("res://scripts/ship_guns.gd")
	var m: Node3D = load(load("res://scripts/ship.gd").model_path("santisimaTrinidad")).instantiate()
	root.add_child(m)
	var g = SG.arm(m, {"cannon": ["gun:culverin:12", "gun:basilisk:8", "gun:culverin:12", "gun:demiculverin:12", "gun:culverin:12", "gun:basilisk:8", "gun:culverin:12", "gun:demiculverin:12", "gun:saker:16", "gun:culverin:12", "gun:courser:4", ""]})
	var side := 0.0
	var back := 0.0
	var in_place := true
	for round_ in 3:
		for s in 12:
			g.kick("port", s, 2.0 + s * 0.13)
			g.kick("starboard", s, 2.6)
		for i in 60:
			g._process([0.05, 0.31, 0.016][i % 3])
			for q: Dictionary in g._guns:
				if q.swivel: continue
				var d: Vector3 = (q.rest as Transform3D).affine_inverse() * (q.now as Transform3D).origin
				side = maxf(side, maxf(absf(d.x), absf(d.y)))
				back = maxf(back, d.z)
		for q: Dictionary in g._guns: in_place = in_place and (q.now as Transform3D) == (q.rest as Transform3D) and float(q.off) == 0.0 and float(q.T) == 0.0
	ok("%d guns run straight back (%.2f m) and not to the side" % [g.count(), back], side < 0.001 and back > 0.9 and back < 1.4, [side, back])
	ok("three broadsides later each is where she was fitted", in_place)
	m.free()


func _town() -> void:
	print("--- Lisbon")
	var G = root.get_node("Game")
	G.new_game()
	G.arrival = "from_sea"
	var t = load("res://scenes/town.tscn").instantiate()
	root.add_child(t)
	current_scene = t
	for i in 3: await process_frame
	var T = t.town
	var P = t.player
	var ranged: Array = []
	var gone: Array = []
	for b: Dictionary in T.plan.buildings:
		for n: GeometryInstance3D in b.levels + ([b.roof] if b.roof else []) + [b.whole] + b.leaves.map(func(l): return l[0]):
			if n.visibility_range_end > 0.0 or n.visibility_range_begin > 0.0: ranged.append(b.key)
		if (b.whole as Node3D).visible == (b.levels[0] as Node3D).visible: gone.append(b.key)
		var a: AABB = b.whole.mesh.get_aabb()
		var c: AABB = b.levels[0].mesh.get_aabb()
		for l in b.levels: c = c.merge(l.mesh.get_aabb())
		if b.roof: c = c.merge(b.roof.mesh.get_aabb())
		if not a.grow(0.02).encloses(c): gone.append(b.key + " whole")
	ok("every building of %d is drawn from the first, near or far, and always the same" % T.plan.buildings.size(), ranged.is_empty() and gone.is_empty(), [ranged, gone])
	var MM = t.hud.minimap.get_script()
	var sq := PackedVector2Array([Vector2(-5, -5), Vector2(5, -5), Vector2(5, 5), Vector2(-5, 5)])
	var size := Vector2(270, 175)
	var part: Array = MM.shown(sq, Transform2D(0.0, Vector2(-3, 80)), size)
	ok("a house at the edge of the map is shown as far as it is on it", part.size() == 1 and Geometry2D.is_point_in_polygon(Vector2(1, 80), part[0]) and Array(part[0]).all(func(v): return v.x >= -0.01 and v.x <= 2.01) and MM.shown(sq, Transform2D(0.0, Vector2(-9, 80)), size).is_empty() and MM.shown(sq, Transform2D(0.0, Vector2(90, 80)), size) == [Transform2D(0.0, Vector2(90, 80)) * sq], part)
	t.hud.hide_dialog()
	var slipped: Array = []
	var entered: Array = []
	for b: Dictionary in T.plan.buildings:
		if b.role == "Home" and b.n % 20 or b.meta.type == "tower": continue
		# along the front, past the open door, shoulder to the wall
		var hw: float = b.meta.door[1] * 0.5
		for dir: float in [1.0, -1.0]:
			var at: Vector2 = b.sill + b.az * 0.75 - b.ax * dir * (hw + 1.2)
			if b.meta.has("porch"): continue
			P.global_position = Vector3(at.x, b.y + 0.25, at.y)
			P.velocity = Vector3.ZERO
			for f in 45:
				P.camera_yaw = 0.0
				t.cam_rig.yaw = 0.0
				P.auto_move = (b.ax * dir - b.az * 0.25).normalized()
				await physics_frame
				if t._inside == b.key:
					slipped.append("%s %.2v" % [b.key, b.inv * P.global_position])
					break
		# and in at it
		P.global_position = Vector3(b.sill.x + b.az.x * 1.2, b.y + 0.3, b.sill.y + b.az.y * 1.2)
		P.velocity = Vector3.ZERO
		var went := false
		for f in 60:
			t.cam_rig.yaw = 0.0
			P.auto_move = -b.az
			await physics_frame
			if t._inside == b.key:
				went = true
				break
		if not went: entered.append(b.key)
		P.auto_move = Vector2.ZERO
	ok("brushing along the front past an open door is not going in", slipped.is_empty(), slipped)
	ok("walking in at the door is", entered.is_empty(), entered)
	for b: Dictionary in T.plan.buildings:
		if b.meta.type == "church":
			var side_: Vector3 = b.at * Vector3(-3.57, 0.0, -15.56)
			var in_: Vector3 = b.at * Vector3(0.0, 0.2, -14.0)
			ok("beside the apse is outside the church, in it is inside", T.room_at(side_).is_empty() and not T.room_at(in_).is_empty())
	t.queue_free()
	await process_frame
	await process_frame


func _sea() -> void:
	print("--- at sea")
	var G = root.get_node("Game")
	var C = root.get_node("Combat")
	var M = root.get_node("Merchants")
	G.new_game()
	G.ship_type = "santisimaTrinidad"
	G.arrival = "from_town"
	change_scene_to_file("res://scenes/main.tscn")
	for i in 4: await process_frame
	var m = current_scene
	var ship = m.ship
	m.port_screen.close()
	m._on_set_sail()
	ship.set_crew_count(int(ship.stats.crew_max))
	ship.position += Vector3(-2600, 0, 1500)
	M.fleets.clear()
	for i in 700:
		if ship.crew.stood_by: break
		await process_frame
	ok("in quiet weather everything is got ready for a fight", ship.crew.stood_by and ship.crew.spare.size() >= 10 and ship.crew.spare.all(func(q): return not q[1].node.visible), [ship.crew.stood_by, ship.crew.spare.size()])
	var there: int = ship.crew.sailors.size()
	# ---- the mouse
	var v = m.battle_view if "battle_view" in m else null
	if v == null:
		for n in m.get_children(): if n.get_script() and n.get_script().resource_path.ends_with("battle_view.gd"): v = n
	Input.action_press("aim")
	for i in 3: await process_frame
	ok("Shift held: he lays the guns", v.aiming and m.rig.aiming)
	paused = true
	for i in 2: await process_frame
	ok("the game stands still: the mouse is his again", not v.aiming and not m.rig.aiming)
	paused = false
	for i in 3: await process_frame
	ok("on it goes, Shift still held: to the guns again", v.aiming)
	var amb = null
	for n in m.get_children(): if n.get_script() and n.get_script().resource_path.ends_with("ambush.gd"): amb = n
	amb._ask(Vector2(ship.position.x + 300, ship.position.z))
	for i in 2: await process_frame
	ok("the corsair's challenge can be answered with the mouse", amb.visible and not v.aiming and v.get_child_count() > 0)
	amb._asking = false
	amb.visible = false
	paused = false
	for p in [m.journal, m.inventory, m.fleet_panel, m.fittings_panel, m.wardrobe, m.world_map]:
		for i in 2: await process_frame
		var was: bool = v.aiming
		p.open()
		for i in 2: await process_frame
		if not (was and p.visible and not v.aiming): ok("the mouse is given back to %s" % p.get_script().resource_path.get_file(), false, [was, p.visible, v.aiming])
		p.close()
	ok("and so with every other screen", true)
	Input.action_release("aim")
	for i in 3: await process_frame
	# ---- to quarters
	var spare: Array = ship.crew.spare.map(func(q): return q[1])
	var MU = ship.crew.muster
	var kept: String = MU._kept_for
	var baked: int = MU._figures.size()
	C.set_process(false)
	C.set_physics_process(false)
	C.in_fight = true
	var longest := 0
	var a := Time.get_ticks_usec()
	for i in 240:
		await process_frame
		var b := Time.get_ticks_usec()
		longest = maxi(longest, b - a)
		a = b
		if MU._want > 0 and MU._coming.is_empty() and MU._still: break
	print("  (longest frame as they come up: %d ms)" % (longest / 1000))
	ok("the drum beats: those who come up were dressed before", ship.crew.extra.size() >= 10 and ship.crew.extra.all(func(q): return spare.any(func(o): return is_same(o, q))), [ship.crew.extra.size(), spare.size()])
	ok("and their places were known", MU._kept_for == kept and MU.men.size() + ship.crew.extra.size() > 40 and MU._figures.size() == baked, [kept, MU._kept_for])
	ok("no one of the hands is lost", ship.crew.sailors.size() == there + ship.crew.extra.size())
	ok("no frame of it is long", longest < 140000, longest)
	C.in_fight = false
	for i in 1500:
		await process_frame
		if ship.crew.extra.is_empty() and ship.crew.stood_by: break
	ok("over: they go below, and others stand ready again", ship.crew.extra.is_empty() and ship.crew.stood_by and ship.crew.spare.size() >= 10, [ship.crew.extra.size(), ship.crew.stood_by, ship.crew.spare.size()])
	# ---- a stranger's people
	m.npcs.try_gently = true
	var f = M.debug_pirates_at("pair", Vector2(ship.position.x + 120, ship.position.z), 0.0)
	var uid: int = f.ships[0].uid
	var frames := 0
	for i in 200:
		await process_frame
		if m.npcs._ships.has(uid) and m.npcs._ships[uid].get("manning", false): frames += 1
		if m.npcs._ships.has(uid) and m.npcs._ships[uid].get("crew"): break
	var cr = m.npcs._ships[uid].get("crew") if m.npcs._ships.has(uid) else null
	ok("a stranger's people come aboard one a frame", cr != null and cr.visible and cr.sailors.size() > 1 and frames >= cr.sailors.size(), [cr, frames])
