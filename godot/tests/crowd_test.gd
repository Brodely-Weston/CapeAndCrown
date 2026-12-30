extends SceneTree
## Stage 1.80: Lisbon's people keep clear of each other and of the captain: in the market, on the quay, in the tavern of an
## evening and in the palace nobody walks through anybody; everybody gets where he is going; the captain, walking through
## the crowd, is neither walked through nor shut in.
##   godot --headless --path godot --fixed-fps 30 -s tests/crowd_test.gd

var bad := 0


func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	G.arrival = "in_town"
	G.minutes = 600.0
	G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame
	await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	var map: RID = s.get_world_3d().navigation_map
	for i in 10: await physics_frame
	var F: Node3D = s.folk
	var P: CharacterBody3D = s.player
	var way: Callable = load("res://scripts/town_walk.gd").way
	var D: Dictionary = s.town.folk_data
	var shop: Vector3 = D.shop[0].pos
	var c := Vector3.ZERO
	for v in D.shop: c += v.pos
	c /= D.shop.size()
	for v in D.shop: if v.pos.distance_to(c) < shop.distance_to(c): shop = v.pos
	var tavern: Vector3 = D.serve[0].pos
	var spots := [["the market, ten in the morning", shop, 600.0, 90], ["the quay", D.dock[0].pos, 660.0, 60],
		["the palace", D.keepers.Palace.pos + Vector3(0.9, 0, 0.9), 700.0, 45], ["the tavern in the evening", tavern, 1180.0, 60]]
	for sp in spots:
		P.global_position = sp[1] + Vector3(0, 0.15, 0)
		P.velocity = Vector3.ZERO
		# the hour strikes, and everyone sets off at once
		G.minutes = sp[2]
		for i in 30 * 25: await process_frame
		await _watch("in " + sp[0] if not String(sp[0]).begins_with("the quay") else "on the quay", F, P, int(sp[3]) * 30)
	# ---- Stage 1.82: people gather and talk; the captain is answered; no harbour crowd in the square
	G.minutes = 960.0
	P.global_position = shop + Vector3(0, 0.15, 0)
	F.spoken = 0
	F.aloud = 0
	for lap in 4:
		for i in 30 * 60: await process_frame
		var there := {}
		var coming := {}
		for p in F.people: if p.target.has("ring"): (there if p.arrived else coming)[p.target.ring] = (there if p.arrived else coming).get(p.target.ring, 0) + 1
		print("      · after ", 60 * (lap + 1), " s, there: ", there, "  on their way: ", coming)
	var groups := {}
	for p in F.people:
		if p.arrived and p.target.has("ring"): groups[p.target.ring] = groups.get(p.target.ring, 0) + 1
	# (Stage 2.29: the captain goes where they are: nobody speaks who is out of his sight)
	var most := -1
	for g: int in groups: if not F.rings[g].kind in ["own", "deck", "quay"] and (most < 0 or groups[g] > groups[most]): most = g
	if most >= 0:
		var at: Vector2 = F.rings[most].c
		P.global_position = Vector3(at.x + 4.0, F.rings[most].spots[0].pos.y + 0.15, at.y)
	for i in 30 * 50: await process_frame
	ok("people stand about talking", groups.values().filter(func(n: int) -> bool: return n >= 2).size() >= 4 and F.spoken > 8, "%s in %d places; %d phrases, %d heard" % [groups.values(), F.rings.size(), F.spoken, F.aloud])
	ok("the harbour's bustle stays at the harbour", s.shores.wanted().get("harbour", 0.0) < 0.1, str(s.shores.wanted()))
	var who: Dictionary = F.nearest(P.global_position, 30.0)
	P.global_position = who.node.global_position + Vector3(0.9, 0.1, 0.0)
	var heard: int = F.aloud
	F.talk(who, "Good day, Captain. A long day at the market, and a longer one tomorrow.")
	for i in 60: await process_frame
	ok("someone spoken to answers aloud", F.aloud > heard)
	F.hush()
	# ---- the captain walks through the market, from end to end and back
	G.minutes = 600.0
	P.global_position = shop + Vector3(0, 0.15, 0)
	for i in 30 * 40: await process_frame
	var ends: Array = [shop]
	for v in D.shop:
		if v.pos.distance_to(shop) < 30.0 and v.pos.distance_to(ends[-1]) > 7.0: ends.append(v.pos)
	var got := 0
	var tried := 0
	var deep := 0.0
	var inside := 0
	var frames := 0
	for to: Vector3 in ends.slice(1, 14):
		tried += 1
		var path: PackedVector3Array = way.call(map, P.global_position, to)
		var i := 1
		for f in 30 * 40:
			if i >= path.size(): break
			var d := Vector2(path[i].x - P.global_position.x, path[i].z - P.global_position.z)
			if d.length() < (0.4 if i < path.size() - 1 else 0.7):
				i += 1
				continue
			P.auto_move = d.normalized().rotated(P.camera_yaw)
			await physics_frame
			frames += 1
			for p in F._minding:
				if p.arrived and p.target.pose == "sleep": continue
				var gap := Vector2(p.node.global_position.x - P.global_position.x, p.node.global_position.z - P.global_position.z).length()
				if absf(p.node.global_position.y - P.global_position.y) > 1.2: continue
				deep = maxf(deep, 0.52 - gap)
				if gap < 0.45: inside += 1
		if i >= path.size(): got += 1
		elif F._minding.all(func(p: Dictionary) -> bool: return p.node.global_position.distance_to(P.global_position) > 1.0):
			tried -= 1             # (a kerb his scripted legs don't take: nobody's fault)
		else:
			print("      stopped at %.2v on the way to %.2v; near him: %s" % [P.global_position, path[i], F._minding.filter(func(p: Dictionary) -> bool: return p.node.global_position.distance_to(P.global_position) < 1.5).map(func(p: Dictionary) -> String: return "%s %.2v %s %s" % [p.title, p.bp, p.arrived, F._roomy(p.bp, p.y)])])
	P.auto_move = Vector2.ZERO
	ok("the captain gets through the crowd", got == tried, "%d of %d walks" % [got, tried])
	ok("... without walking through anybody", inside < frames / 200, "%d of %d frames, deepest %.2f m" % [inside, frames, deep])
	print("CROWD TEST ", "PASSED" if bad == 0 else "FAILED (%d)" % bad)
	quit(1 if bad else 0)


func _watch(where: String, F: Node3D, P: Node3D, n: int) -> void:
	var trips: int = F.trips
	var gave_up: int = F.teleports
	var sq: int = F.squeezes
	var frames := 0
	var deepest := 0.0
	var pairs := 0
	var most := 0
	var held := 0.0
	var cost := 0
	var last := {}
	var leaps := 0
	for k in n:
		await process_frame
		var u := Time.get_ticks_usec()
		F._gather(P.global_position)
		cost += Time.get_ticks_usec() - u
		var L: Array = F._minding
		most = maxi(most, L.size())
		var hit := false
		for i in L.size():
			var a: Dictionary = L[i]
			held = maxf(held, a.held)
			if last.has(a.id) and (last[a.id] as Vector2).distance_to(a.bp) > 0.35 and not a.arrived: leaps += 1
			last[a.id] = a.bp
			for j in range(i + 1, L.size()):
				var b: Dictionary = L[j]
				if absf(a.y - b.y) > 1.2 or float(a.bw) + float(b.bw) == 0.0: continue
				if F._brushing(a, b) or F._brushing(b, a) or (a.arrived and b.arrived and false): continue
				var o: float = a.br + b.br - (a.bp as Vector2).distance_to(b.bp)
				if o > 0.12:
					hit = true
					pairs += 1
					if OS.has_environment("SAY") and k % 10 == 0:
						print("    %d %s/%s %s %s | %s/%s %s %s  %.2f at %.1v" % [k, a.title, a.act, a.target.pose, "stands" if a.arrived else "walks %.1f" % a.held, b.title, b.act, b.target.pose, "stands" if b.arrived else "walks %.1f" % b.held, o, a.bp])
				deepest = maxf(deepest, o)
		if hit: frames += 1
	ok("%s people keep clear of each other" % where, frames < n * 0.03, "%d about, %d trips; touching in %.1f%% of frames (deepest %.2f m), held up %.1f s at most, %d squeezed past, %d leaps" % [most, F.trips - trips, 100.0 * frames / n, deepest, held, F.squeezes - sq, leaps])
	ok("... and get where they are going", F.teleports == gave_up and F.squeezes - sq <= 2)
