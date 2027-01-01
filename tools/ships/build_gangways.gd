extends SceneTree
## Stage 2.62: where people can come aboard each ship from a quay, measured from her model, for scripts/dock_life.gd.
##   godot --headless --path godot -s ../tools/ships/build_gangways.gd         writes godot/data/gangways.json
## Along each side a line is felt from the deck outwards, over the bulwark: how high she is there, how far out her side stands, and where one has clear deck within. Best places first:
## low in the side, near the middle, no shrouds in the way. (And data/stems.json: {ship: [z of her stem at the water, 0.1 m up, 0.2 m up, ...]}.)
## {ship: {"L": [[z, deck x, deck y, rail x, rail y, outer x], ...], "R": ...}}
## Stage 2.68: and last, how high her side stands under a plank laid there, every 10 cm from the head of it (0.12 m within the rail) outwards: the plank is laid clear over all of it.
## Run it again whenever a ship's model changes (after build_decks.gd).

const STEP := 0.05


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var W: Node = root.get_node("World")
	var DS: GDScript = load("res://scripts/deck_space.gd")
	var out := {}
	var stems := {}
	for id: String in W.ships:
		var model: Node3D = load(load("res://scripts/ship.gd").model_path(id)).instantiate()
		root.add_child(model)
		var crew: Node3D = load("res://scripts/crew.gd").new()
		model.add_child(crew)
		crew.set_process(false)
		crew._read_deck_profile(model)
		var body := StaticBody3D.new()
		root.add_child(body)
		var ropes: Array = []
		var guns := {"L": [], "R": []}                                # (Stage 2.76) no plank before a gun port, whichever deck it is on
		for g: Node3D in model.find_children("GunMount_*", "", true, false):
			var at := (model.global_transform.affine_inverse() * g.global_transform).origin
			guns["L" if at.x < 0.0 else "R"].append(at.z)
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name)
			if nm.contains("Shroud") or nm.begins_with("Lane"): ropes.append(mi.global_transform * mi.get_aabb())
			if not (nm.begins_with("Hull") or nm.begins_with("Props") or nm.begins_with("Tube") or nm.begins_with("GunPort_") or nm.begins_with("Whole_")): continue          # (Stage 2.68: the last two: what closes a gun port with no gun at it, and what is shot away)
			var sh := ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(mi.global_transform * mi.mesh.get_faces())
			var cs := CollisionShape3D.new()
			cs.shape = sh
			body.add_child(cs)
		for i in 3: await physics_frame
		var space := root.world_3d.direct_space_state
		var D: Object = DS.of(id)
		var long := float(W.ships[id].length)
		var sides := {}
		for s: String in ["L", "R"]:
			var e := -1.0 if s == "L" else 1.0
			var found: Array = []
			for j: int in D.nz:
				var z: float = D.z0 + j * float(D.cell)
				if absf(z) > long * 0.36: continue
				var x_in := NAN                                       # the outermost clear deck, with a pace of it fore and aft
				for k in range(int(6.0 / float(D.cell)), -1, -1):
					var x := e * k * float(D.cell)
					if D.at(Vector2(x, z)) == 2 and D.at(Vector2(x, z - 0.4)) >= 1 and D.at(Vector2(x, z + 0.4)) >= 1 and D.over(Vector2(x, z)) != 2:
						x_in = x
						break
				if is_nan(x_in): continue
				var deck: float = crew.deck_height(z)
				var rail := -INF
				var rail_x := x_in
				var outer := x_in
				var ok := true
				for q: float in [0.0, -0.3, 0.3]:
					for k in 60:
						var x := x_in + e * k * STEP
						var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, deck + 2.3, z + q), Vector3(x, 0.05, z + q)))
						if hit.is_empty(): break
						var y: float = hit.position.y
						if y > deck + 1.75: ok = false                     # (something overhead, or a wall)
						if y > rail:
							rail = y
							rail_x = x
						elif q == 0.0 and y > rail - 0.03: rail_x = x
						if absf(x) > absf(outer) and y > minf(deck, rail - 0.5) - 0.3: outer = x
				if not ok or rail == -INF: continue
				rail = maxf(rail, deck)
				var score: float = absf(rail - 1.95) * (1.0 if rail > 1.95 else 0.5) + (rail - deck) * 0.35 + absf(z) / long * 1.2
				for b: AABB in ropes:
					if signf(b.get_center().x) == e and z > b.position.z - 0.45 and z < b.end.z + 0.45: score += 1.5
				if absf(outer - x_in) > 1.7: score += 1.0
				var free := 9.0
				for g: float in guns[s]: free = minf(free, absf(g - z))
				score += maxf(0.0, 0.95 - free) * 6.0
				var under: Array = []
				for k in range(0, 40):
					var x := rail_x + e * (k * 0.1 - 0.12)
					var y := -INF
					for q: float in [-0.34, -0.28, -0.2, -0.1, 0.0, 0.1, 0.2, 0.28, 0.34]:
						for dx: float in [-0.05, -0.025, 0.0, 0.025, 0.05]:
							var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x + dx, rail + 0.9, z + q), Vector3(x + dx, 0.05, z + q)))
							if not hit.is_empty(): y = maxf(y, hit.position.y)
					under.append(snappedf(y, 0.01) if y > -INF else 0.0)
				while under.size() > 2 and under[-1] == 0.0: under.pop_back()
				found.append([score + maxf(0.0, (under.max() as float) - rail - 0.05) * 2.0, [snappedf(z, 0.01), snappedf(x_in, 0.01), snappedf(deck, 0.01), snappedf(rail_x, 0.01), snappedf(rail, 0.01), snappedf(outer, 0.01), under], free])
			var clear: Array = found.filter(func(f: Array) -> bool: return f[2] >= 0.74)
			if not clear.is_empty(): found = clear
			elif not guns[s].is_empty(): print("%s %s: every place is before a gun, %.2f m clear at best" % [id, s, found.map(func(f: Array) -> float: return f[2]).max() if not found.is_empty() else 0.0])
			found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			var keep: Array = []
			for f: Array in found:
				if keep.size() < 8 and not keep.any(func(k: Array) -> bool: return absf(k[0] - f[1][0]) < 0.7): keep.append(f[1])
			sides[s] = keep
			if s == "R": print("%-18s %s   %d" % [id, str(keep.slice(0, 1)), sides.L.size()])
		# (Stage 2.63) and her stem: how far forward she reaches at each height, for figureheads and rams: every 10 cm up from the water
		var stem: Array = []
		for k in 90:
			var y := k * 0.1
			var z := INF
			for x: float in [0.0, 0.08, -0.08]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y, -long * 1.2), Vector3(x, y, 0)))
				if not hit.is_empty(): z = minf(z, hit.position.z)
			if z == INF: break
			stem.append(snappedf(z, 0.01))
		stems[id] = stem
		if not sides.L.is_empty() or not sides.R.is_empty(): out[id] = sides
		body.free()
		model.free()
	FileAccess.open("res://data/gangways.json", FileAccess.WRITE).store_string(JSON.stringify(out))
	FileAccess.open("res://data/stems.json", FileAccess.WRITE).store_string(JSON.stringify(stems))
	print("GANGWAYS ", out.size(), " of ", W.ships.size())
	quit()
