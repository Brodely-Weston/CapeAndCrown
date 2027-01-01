extends SceneTree
## Stage 1.94: the guns that stand on a detailed ship's deck are the ones in her cannon slots; nothing passes through anything; the crew walk round them; her muzzles; her wounds.
##   godot --headless --path godot -s tests/ship_guns_test.gd
var bad := 0


func _initialize() -> void: _run.call_deferred()
func ok(c: bool, what: String) -> void:
	if not c: bad += 1
	print("ok   " if c else "BAD  ", what)


func _run() -> void:
	await process_frame
	var SG = load("res://scripts/ship_guns.gd")
	var GU = load("res://scripts/guns.gd")
	var DS = load("res://scripts/deck_space.gd")
	var SH = load("res://scripts/ship.gd")
	var CR = load("res://scripts/crew.gd")
	var only := OS.get_cmdline_user_args()
	for id: String in root.get_node("World").ships:
		if not only.is_empty() and not id in only: continue
		var m := (load(SH.model_path(id)) as PackedScene).instantiate() as Node3D
		root.add_child(m)
		if SG.has_mounts(m):
			load("res://scripts/toon_materials.gd").apply(m)
			await _ship(id, m, SG, GU, DS, CR)
		m.queue_free()
		await process_frame
		DS._kept.clear(); load("res://scripts/toon_materials.gd")._cache.clear()          # (45 ships one after another: nothing of theirs is kept)
	print("ALL OK" if bad == 0 else "%d BAD" % bad)
	quit(1 if bad else 0)


func _ship(id: String, m: Node3D, SG, GU, DS, CR) -> void:
	var room: int = GU.room(id)
	var places := m.find_children("GunMount_*", "", true, false).size()
	ok(places >= room, "%s: %d places for the %d guns she may carry" % [id, places, room])
	var g = SG.arm(m, {"cannon": [""]})
	ok(g.count() == 0 and m.find_children("GunPort_*", "", true, false).all(func(p: Node3D) -> bool: return p.visible), "no guns fitted: none to be seen, every port shut")
	var crew = CR.new()
	m.add_child(crew)
	crew.set_process(false)
	crew._read_deck_profile(m)
	var stations: Array = crew._read_stations(m)
	var plain = DS.of(id)
	var hulls := StaticBody3D.new()                    # everything of hers a gun might foul
	root.add_child(hulls)
	var hs := m.to_local((m.find_child("HelmStand", true, false) as Node3D).global_position)
	var helm := Vector2(hs.x, hs.z)
	var seats := m.find_children("Rower_*", "", true, false).map(func(r: Node3D) -> AABB:
		var p := m.to_local(r.global_position)
		return AABB(p + Vector3(-0.27, 0.0, -0.22), Vector3(0.54, 1.3, 0.72)))            # (a rower on his bench, his feet aft)
	var ports := {}
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var nm := String(mi.name)
		if not (nm in ["Hull", "Props", "Rigging"] or nm.begins_with("Whole") or nm.begins_with("Shrouds") or nm.begins_with("OarMesh") or nm.begins_with("Rudder") or nm.begins_with("Tiller") or nm.begins_with("GunPort")): continue
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(mi.global_transform * mi.mesh.get_faces())
		var cs := CollisionShape3D.new()
		cs.shape = sh
		cs.set_meta("of", nm)
		hulls.add_child(cs)
		if nm.begins_with("GunPort"): ports[mi] = cs
	for kind: String in GU.data().guns:
		if GU.unfit(id, kind) != "": continue          # (too heavy for her, or of another day)
		var n := mini(room, int(GU.gun(kind).sizes[1]))
		var fit := {"cannon": [GU.set_id(kind, n)]}
		g = SG.arm(m, fit)
		var good: bool = g.count() == n
		for p: Node3D in ports: (ports[p] as CollisionShape3D).disabled = not p.visible
		await physics_frame
		await physics_frame
		var sp := root.get_world_3d().direct_space_state
		var hits := 0
		var where := {}
		for e: Dictionary in g._guns:
			good = good and e.kind == kind and e.mesh == SG._gun(kind).mesh
			var f: PackedVector3Array = e.mesh.get_faces()
			var t: Transform3D = m.global_transform * (e.rest as Transform3D)
			for i in range(0, f.size(), 3):
				for q in 3:
					var a := f[i + q]
					var b := f[i + (q + 1) % 3]
					if (minf(a.y, b.y) < 0.045) or a.distance_to(b) < 0.01: continue        # (wheels and tails rest on the deck, a swivel's pin goes into its socket)
					var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(t * a, t * b))
					if hit:
						hits += 1
						where["%s%d %s %s" % [e.side, e.k, hulls.shape_owner_get_owner(hulls.shape_find_owner(hit.shape)).get_meta("of"), (hit.position as Vector3).snapped(Vector3.ONE * 0.05)]] = true
		ok(good, "%s: %d of them, the right model" % [kind, n])
		ok(hits == 0, "%s: clear of the ship%s" % [kind, "" if hits == 0 else " -- %d edges pass through her: %s" % [hits, where.keys().slice(0, 4)]])
		# the guns clear of each other
		var foot: Array = g._guns.map(func(e: Dictionary) -> AABB: return ((e.rest as Transform3D) * (e.mesh as Mesh).get_aabb()).grow(-0.02))
		var foul := false
		for i in foot.size():
			for j in range(i + 1, foot.size()): foul = foul or (foot[i] as AABB).intersects(foot[j])
		ok(not foul, "%s: clear of each other" % kind)
		if not seats.is_empty(): ok(not seats.any(func(r: AABB) -> bool: return foot.any(func(a: AABB) -> bool: return a.intersects(r))), "%s: clear of the rowers" % kind)
		# the crew
		var sp2 = DS.of(id, g)
		var lost := stations.filter(func(s: Dictionary) -> bool: return (sp2.nearest(s.a, 2) as Vector2).distance_to(s.a) > 0.9)
		var ends: bool = not sp2.way(stations[0].a, stations[1].a).is_empty() and not sp2.way(stations[0].a, helm).is_empty()
		ok(lost.is_empty() and ends and sp2.area < plain.area + 0.01, "%s: the crew get to their work round them (%.1f of %.1f m2 of deck left)" % [kind, sp2.area, plain.area])
		if GU.is_galley(id):                                   # a galley's fire ahead, over her bow
			var far := true
			for k in n: far = far and g.muzzle("bow", 0, k).z < -float(root.get_node("World").ships[id].length) * (0.45 if k < 14 else 0.39)      # (the third battery stands behind the others)
			ok(far, "%s: %d muzzles over her bow (%.2f)" % [kind, n, g.muzzle("bow", 0, 0).z])
			continue
		var mz: Vector3 = g.muzzle("starboard", 0, 0)
		var mp: Vector3 = g.muzzle("port", 0, 0)
		ok(mz.x > 1.6 and mp.x < -1.6 and mz.y > 1.0, "%s: muzzles overboard (%.2f and %.2f)" % [kind, mz.x, mp.x])
		if GU.bow_guns(id) > 0:                                # (a galleass: some ahead, some on her sides)
			var by := {}
			for e: Dictionary in g._guns: by[e.side] = int(by.get(e.side, 0)) + 1
			var B: Dictionary = GU.batteries(id, fit)
			ok(int(by.get("B", 0)) == (int(B.bow[0].n) if B.has("bow") else 0) and by.P == B.port[0].n and by.S == by.P and int(by.get("B", 0)) + by.P * 2 == n and (not B.has("bow") or g.muzzle("bow", 0, 0).z < -float(root.get_node("World").ships[id].length) * 0.45), "%s: %s of %d as the batteries have them" % [kind, by, n])
	SG.arm(m, {"cannon": [""]})
	ok(g.count() == 0, "taken out again: gone")
	if m.has_node("barca/Whole_1") or m.find_child("Whole_1", true, false):
		var see := func() -> Array: return ["Whole_1", "Broken_1", "Whole_2", "Broken_2"].map(func(n: String) -> bool: return (m.find_child(n, true, false) as Node3D).visible)
		ok(see.call() == [true, false, true, false], "sound: nothing broken")
		SG.wear(m, 0.6, 0.8)
		ok(see.call() == [false, true, true, false], "60% of her hull left: the first damage")
		SG.wear(m, 0.2, 0.5)
		ok(see.call() == [false, true, false, true], "20%: all of it")
		SG.wear(m, 1.0, 1.0)
		ok(see.call() == [true, false, true, false], "mended")
	hulls.queue_free()
