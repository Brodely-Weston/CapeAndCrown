extends SceneTree
## Stage 1.78: the walkable Lisbon. It is the open world's Lisbon, building for building; every building's rooms, on
## every storey, are reached on foot from the quay; every bed, seat and workplace can be got to; nobody walks out of the
## town or falls off it; the captain can climb the stairs himself; and the townsfolk go about a day without getting stuck.

var bad := 0
var way: Callable


func _initialize() -> void:
	_run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var port := OS.get_environment("PORT") if OS.has_environment("PORT") else "lisbon"          # (Stage 2.34: PORT=lagos)
	var lisbon := port == "lisbon"
	G.port_id = port
	G.arrival = "in_town"
	G.minutes = 600.0
	G.time_scale = 0.0
	var t0 := Time.get_ticks_msec()
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame
	await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	print("      built in %d ms: %s, navigation %d ms" % [Time.get_ticks_msec() - t0, s.town.ms, s.town.nav_ms])
	var plan = s.town.plan
	var Props = load("res://scripts/props.gd")
	var kinds_here: Dictionary = plan.meta().buildings
	for i in 5: await physics_frame

	if lisbon: _as_at_sea(s, plan, kinds_here, Props)

	# ---- every room and place is reached
	way = load("res://scripts/town_walk.gd").way
	var map: RID = s.get_world_3d().navigation_map
	var from: Vector3 = s.town.ship_at.spawn
	while way.call(map, from, from + Vector3(-3, 0, -3)).is_empty(): await physics_frame
	var missed: Array = []
	var rooms := 0
	for b in plan.buildings:
		for k in b.meta.levels.size():
			var tos: Array = []
			for v in b.fit.spots + b.fit.work + ([b.fit.keeper] if not b.fit.keeper.is_empty() else []) + b.fit.seats:
				if absf(v.pos.y - b.meta.levels[k]) < 0.1: tos.append(b.at * v.pos)
			for x: float in [0.0, -1.5, 1.5]: tos.append(b.at * Vector3(x, b.meta.levels[k], 0.3))
			if b.role in ["Fountain", "Rack"]: continue
			rooms += 1
			var got := false
			for to: Vector3 in tos:
				var path: PackedVector3Array = way.call(map, from, to)
				if not path.is_empty() and path[-1].distance_to(to) <= 1.0: got = true; break
			if not got: missed.append("%s L%d (%s)" % [b.key, k, b.type])
	ok("every storey of every building is reached from the quay", missed.is_empty(), "%d rooms; missed %s" % [rooms, missed.slice(0, 12)])
	missed = []
	var n := 0
	var D: Dictionary = s.town.folk_data
	var all: Array = D.shop + D.dock + D.serve + D.play + D.keepers.values() + D.places.values()
	for h in D.homes.values(): all += h.beds + h.spots
	for v in all:
		n += 1
		var path: PackedVector3Array = way.call(map, from, v.pos)
		var gap: float = INF if path.is_empty() else Vector2(path[-1].x - v.pos.x, path[-1].z - v.pos.z).length()
		if gap > (1.9 if v.pose in ["sleep", "sit"] else 1.3) or (gap < INF and absf(path[-1].y - v.pos.y) > 1.0): missed.append("%s %.1v gap %.1f" % [v.pose, v.pos, gap])
	ok("every bed, seat, shop and post is reached", missed.size() == 0, "%d places, %d missed %s" % [n, missed.size(), missed.slice(0, 30)])
	var empty: Array = []
	for b in plan.buildings: if not b.role in ["Fountain", "Rack"] and b.fit.items.size() < (3 if b.meta.has("sign") else 4) * b.meta.levels.size(): empty.append(b.key)
	ok("the houses keep their standing places", n > (800 if lisbon else plan.buildings.size() * 2), str(n))
	ok("no building stands empty", empty.is_empty(), str(empty))

	# ---- the captain's own legs: up to the top of one building of each kind
	s.set_process(false)
	var player: CharacterBody3D = s.player
	player.collision_mask &= ~8          # (TownWalk.DOOR_LAYER. Stage 2.79: with the scene held still nobody opens him the doors: here they stand open)
	var kinds := {}
	for b in plan.buildings: if not kinds.has(b.type): kinds[b.type] = b
	for t in kinds:
		if OS.has_environment("SAY") and not OS.get_environment("SAY") in t: continue
		var b: Dictionary = kinds[t]
		var top: int = b.meta.levels.size() - 1
		var to: Vector3 = b.at * Vector3(0, b.meta.levels[top], 0.3)
		for v in b.fit.spots + b.fit.work: if absf(v.pos.y - b.meta.levels[top]) < 0.1: to = b.at * v.pos
		var start: Vector2 = b.step + b.az * 3.0
		for d: float in [3.0, 2.4, 1.8, 1.2, 0.6]:          # (Stage 2.51: before his door, not under the house on the other side of a narrow lane)
			start = b.step + b.az * d
			if plan.building_at(start) < 0 and plan.walkable(start) and s.town.free_at(start): break
		s.town.tend(Vector3(start.x, 0, start.y), true)
		await physics_frame
		player.global_position = Vector3(start.x, s.town.ground_y(start) + 0.2, start.y)
		player.velocity = Vector3.ZERO
		for k in top:                        # by each flight's foot and head, as one does
			var st: Array = b.meta.stairs[k]
			var mid := -(float(st[1]) + float(st[3])) * 0.5
			var up := float(st[4]) > 0.0
			await _walk(player, map, b.at * Vector3(float(st[0]) - 0.55 if up else float(st[2]) + 0.55, b.meta.levels[k], mid))
			if OS.has_environment("SAY"): print("      foot of %s: %.2v, stair %s inner %s" % [t, b.inv * player.global_position, st, b.meta.inner])
			await _walk(player, map, b.at * Vector3(float(st[2]) + 0.45 if up else float(st[0]) - 0.45, b.meta.levels[k + 1], mid), true)
		await _walk(player, map, to)
		ok("the captain walks into %s and up to its top floor" % t, player.global_position.distance_to(to) < 1.3, "%.1f m short, at %.1v, in the house's measure %.2v" % [player.global_position.distance_to(to), player.global_position, b.inv * player.global_position])
	player.auto_move = Vector2.ZERO

	if OS.has_environment("QUICK"): quit(); return
	# ---- no way out: a crowd of captains running every way from all over town
	var runners: Array = []
	var starts: Array = [Vector2(from.x, from.z)]
	for i in 12:
		var v: Dictionary = all[(i * 97) % all.size()]
		var b: Dictionary = plan.buildings[(i * 9) % plan.buildings.size()]
		starts.append(b.step + b.az * 1.5)
	for jt in plan.jetties: starts.append((jt[0][-1] as Vector2) - (jt[1][-1] as Vector2) * 5.0)
	for q: Vector2 in starts:
		for k in 8:
			var c := CharacterBody3D.new()
			c.set_script(load("res://scripts/player.gd"))
			s.add_child(c)
			c.collision_layer = 0
			c.global_position = Vector3(q.x, s.town.ground_y(q) + 0.4, q.y)
			c.auto_move = Vector2.from_angle(k * TAU / 8.0 + 0.2)
			runners.append(c)
	Input.action_press("run")
	var lost := {}
	for f in 60 * 45:
		await physics_frame
		if f % 30 != 0: continue
		if f % 600 == 0: for c in runners: c.camera_yaw += 0.6
		for i in runners.size():
			var p: Vector3 = runners[i].global_position
			var q := Vector2(p.x, p.z)
			var near := false
			for d: Vector2 in [Vector2.ZERO, Vector2(1.3, 0), Vector2(-1.3, 0), Vector2(0, 1.3), Vector2(0, -1.3)]: near = near or plan.walkable(q + d)
			if not near or p.y < 0.6: lost[i] = "%.1v" % p
	Input.action_release("run")
	ok("nobody gets out of the town or into the water", lost.is_empty(), "%d runners; out: %s" % [runners.size(), lost.values().slice(0, 8)])
	for c in runners: c.queue_free()
	player.global_position = from + Vector3(0, 0.2, 0)

	# ---- a day in the town
	s.set_process(true)
	var F = s.folk
	var kids := 0
	for p in F.people: if p.role == "child": kids += 1
	ok("the town is peopled", F.people.size() >= (140 if lisbon else 20), "%d people, %d of them children" % [F.people.size(), kids])
	var titles := {}
	for p in F.people: titles[p.title] = titles.get(p.title, 0) + 1
	print("      ", titles)
	F.speed_mul = 6.0
	G.time_scale = 6.0
	var worst := 0.0
	var gave := {}
	var sum := 0.0
	var frames := 0
	var most := 0
	var away := 0
	while G.minutes < 600.0 + 1440.0 and frames < 60 * 260:
		var u := Time.get_ticks_usec()
		F.update(0.0, G.minutes, player.global_position)
		var ms := (Time.get_ticks_usec() - u) / 1000.0
		sum += ms
		worst = maxf(worst, ms)
		frames += 1
		most = maxi(most, F.drawn)
		if frames % 300 == 0:
			for p in F.people:
				var at: Vector3 = p.node.global_position
				if int(p.get("deck", -1)) >= 0: continue                    # (Stage 2.62: aboard one of the ships)
				if at.y < 0.8 or not plan.ground_rect().has_point(Vector2(at.x, at.z)): away += 1
		if frames % 3600 == 0: print("      %s: %d drawn, %d trips, %d stuck" % [G.clock_text(), F.drawn, F.trips, F.teleports])
		await process_frame
	ok("nobody is stuck in a day", F.teleports <= 2, "%d trips, %d gave up" % [F.trips, F.teleports])
	ok("everyone keeps to the ground", away == 0, str(away))
	print("      townsfolk: %.2f ms a frame (worst %.1f), at most %d drawn" % [sum / frames, worst, most])
	print("WALK TOWN TEST ", "PASSED" if bad == 0 else "FAILED (%d)" % bad)
	quit(1 if bad else 0)


func _walk(p: CharacterBody3D, map: RID, to: Vector3, straight := false) -> void:
	var path: PackedVector3Array = PackedVector3Array([p.global_position, to]) if straight else way.call(map, p.global_position, to)
	var i := 1
	for f in 60 * 40:
		if i >= path.size(): break
		var d := Vector2(path[i].x - p.global_position.x, path[i].z - p.global_position.z)
		if d.length() < (0.35 if i < path.size() - 1 else 0.15):
			i += 1
			continue
		p.camera_yaw = 0.0
		p.auto_move = d.normalized() * minf(1.0, 0.3 + d.length())
		await physics_frame
	if p.global_position.distance_to(to) > 1.3: print("      stopped at %d of %s" % [i, path])
	p.auto_move = Vector2.ZERO
	for f in 10: await physics_frame


## Lisbon only: its walls, towers and palace are the open world's.
func _as_at_sea(s: Node, plan, kinds_here: Dictionary, Props) -> void:
	# ---- the same town as the sea's
	var T: Node3D = load("res://scripts/towns.gd").new()
	root.add_child(T)
	T.set_process(false)
	T.build()
	Props.record = []
	T.ensure_town("lisbon")
	var rec: Array = Props.record
	Props.record = null
	var sea: Array = []
	var here: Array = []
	for r in rec:
		if not kinds_here.has(r[0]): continue
		for x: Transform3D in r[1]: sea.append("%s %.1f %.1f" % [r[0], x.origin.x - plan.origin.x, x.origin.z - plan.origin.y])
	var its_own := func(type: String) -> bool: return plan.layout == null or type in ["Palace", "Tower", "Tower_Square", "Castle_Keep"]          # (Stage 2.26: the houses are laid out by streets)
	sea = sea.filter(func(e: String) -> bool: return its_own.call(e.get_slice(" ", 0)))
	for b in plan.buildings: if its_own.call(b.type): here.append("%s %.1f %.1f" % [b.type, b.xf.origin.x, b.xf.origin.z])
	sea.sort()
	here.sort()
	ok("walls, towers and palace stand where the open world has them", sea == here and here.size() >= (12 if plan.layout else 80), "%d here, %d at sea" % [here.size(), sea.size()])
	T.queue_free()

	# ---- the King's palace (Stage 1.79): one, by the Terreiro, its chamberlain in the great hall
	var pal: Array = plan.buildings.filter(func(b): return b.type == "Palace")
	ok("the palace stands by the square, in use", pal.size() == 1 and pal[0].role == "Palace" and pal[0].c.distance_to(plan.layout.squares[0].c if plan.layout else plan.loc(plan.g.terreiro[0])) < 40.0)
	if pal.size() == 1:
		var kp: Vector3 = s.town.folk_data.keepers.Palace.pos
		var r: Dictionary = s.town.room_at(kp)
		ok("its chamberlain receives upstairs", not r.is_empty() and r.b.key == "Palace" and r.level == 1, str(kp))
		var under: Vector3 = pal[0].at * Vector3(0, 0.2, 5.0)
		ok("its loggia is out of doors, its hall is not", s.town.room_at(under).is_empty() and s.town.in_loggia(pal[0], under) and not s.town.room_at(pal[0].at * Vector3(0, 0.2, 0)).is_empty())
		for b in plan.buildings:
			if b != pal[0] and b.c.distance_to(pal[0].c) < 14.0: ok("nothing stands in the palace", false, b.key)
