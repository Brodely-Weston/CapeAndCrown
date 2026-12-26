extends SceneTree
## Stage 1.80: where a person can stand on each ship, measured from her model, for scripts/deck_space.gd.
##   godot --headless --path godot -s ../tools/ships/build_decks.gd            writes godot/data/decks.json
##   ... -- --show=nau,barca                                                  prints those decks as well
## A ray is dropped every 10 cm onto the hull and her fittings (not sails, rigging or oars). Where it lands on the deck
## (the model's DeckProfile, as scripts/crew.gd reads it), with BODY metres of the same all round, one may stand.
## (Stage 2.14) "=" and ":" are "#" with something overhead, a roof, an awning or a beam: "=" too low to stand up straight under, ":" too low for a pike.
## Two kinds of cell: "#" clear deck to stand and walk on; "+" somewhere inside the hull that one can clamber over (a
## thwart, a gutter, a coaming) but not stop on. Everything else (".") is out of bounds: masts, boats, guns, the sea.
## Run it again whenever a ship's model changes.

const FINE := 0.1
const CELL := 0.2
const BODY := 0.2           # clear deck wanted round the middle of a man
const RIM := 0.3            # nobody comes nearer than this to where the hull ends
const HEAD := 1.6           # ... and this much room above it


var _lost := 0


func _initialize() -> void: _run.call_deferred()


## The parts of a deck on different levels (main deck, quarterdeck, forecastle) joined up: by the ladder on the
## starboard side of the bulkhead (where tools/blender/build_ships.py puts it), or, where it is no more than a high
## step, in several places across the ship. The cells between are added to `over`; what can't be reached is taken out.
## Returns [[x, z of one end, z of the other, height of one end, height of the other], ...].
func _join(over: Dictionary, crew: Node3D, least := 12) -> Array:
	var part := {}
	var parts: Array = []
	for c: Vector2i in over:
		if part.has(c): continue
		var list: Array = [c]
		part[c] = parts.size()
		var k := 0
		while k < list.size():
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = list[k] + d
				if over.has(q) and not part.has(q):
					part[q] = parts.size()
					list.append(q)
			k += 1
		parts.append(list)
	var out: Array = []
	var group: Array = range(parts.size())
	# every column of cells where two parts face each other across a gap
	var gaps := {}
	for c: Vector2i in over:
		if over.has(c + Vector2i(0, 1)): continue
		for g in range(2, 13):
			var q := c + Vector2i(0, g)
			if not over.has(q): continue
			if part[q] != part[c] and parts[part[q]].size() >= least and parts[part[c]].size() >= least:
				var key := Vector2i(mini(part[q], part[c]), maxi(part[q], part[c]))
				if not gaps.has(key): gaps[key] = []
				gaps[key].append([c, q, g])
			break
	var keys := gaps.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return parts[a.x].size() + parts[a.y].size() > parts[b.x].size() + parts[b.y].size())
	for key: Vector2i in keys:
		if group[key.x] == group[key.y]: continue
		var list: Array = gaps[key]
		var half := 0
		for e: Array in list: half = maxi(half, absi(e[0].x))
		var rise := absf(crew.deck_height(list[0][0].y * CELL) - crew.deck_height(list[0][1].y * CELL))
		var wanted: Array = [(half * CELL + 0.3) * 0.62]
		var marked := false
		for l: Node3D in crew.get_parent().find_children("Ladder_*", "", true, false):      # (Stage 2.00: her model says where her ladders are)
			var at: Vector3 = crew.get_parent().to_local(l.global_position)
			if absf(at.z - (list[0][0].y + list[0][1].y) * 0.5 * CELL) < 1.6:
				wanted = [at.x]
				marked = true
		if not marked and crew.get_parent().find_child("Ladder_0", true, false): continue      # (a wall: nobody goes through it)
		if rise < 0.75: wanted = [half * CELL * 0.6, 0.0, -half * CELL * 0.6]
		for x: float in wanted:
			var best: Array = []
			var bs := INF
			for e: Array in list:
				var score: float = absf(e[0].x * CELL - x) + float(e[2]) * 0.1
				if score < bs:
					bs = score
					best = e
			for i in range(-1, 2):
				for e: Array in list:
					if e[0].x != best[0].x + i: continue
					var t := [snappedf(e[0].x * CELL, 0.01), snappedf(e[0].y * CELL, 0.01), snappedf(e[1].y * CELL, 0.01), snappedf(crew.deck_height(e[0].y * CELL), 0.01), snappedf(crew.deck_height(e[1].y * CELL), 0.01)]
					if t in out: continue
					out.append(t)
					for y in range(e[0].y + 1, e[1].y): over[Vector2i(e[0].x, y)] = true
		var was: int = group[key.y]
		for i in group.size(): if group[i] == was: group[i] = group[key.x]
	# the largest whole is the ship; the rest is scraps
	var size := {}
	for i in parts.size(): size[group[i]] = size.get(group[i], 0) + parts[i].size()
	var main := 0
	for g: int in size: if size[g] > size.get(main, 0): main = g
	_lost = 0
	for i in parts.size():
		if group[i] == main: continue
		for c in parts[i]: over.erase(c)
		_lost += parts[i].size()
	return out


func _run() -> void:
	await process_frame
	var W: Node = root.get_node("World")
	var show: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--show="): show = a.substr(7).split(",")
	var out := {}
	for id: String in W.ships:
		var model: Node3D = load(load("res://scripts/ship.gd").model_path(id)).instantiate()
		root.add_child(model)
		var crew: Node3D = load("res://scripts/crew.gd").new()
		model.add_child(crew)
		crew.set_process(false)
		crew._read_deck_profile(model)
		var body := StaticBody3D.new()
		root.add_child(body)
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name)
			if not (nm.begins_with("Hull") or nm.begins_with("Props") or nm.begins_with("Tube")): continue
			var sh := ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(mi.global_transform * mi.mesh.get_faces())
			var cs := CollisionShape3D.new()
			cs.shape = sh
			body.add_child(cs)
		var above := StaticBody3D.new()
		above.collision_layer = 2
		body.add_child(above)
		for mi: MeshInstance3D in model.find_children("Awning*", "MeshInstance3D", true, false):
			var sh := ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(mi.global_transform * mi.mesh.get_faces())
			var cs := CollisionShape3D.new()
			cs.shape = sh
			above.add_child(cs)
		await physics_frame
		await physics_frame
		var st: Dictionary = W.ships[id]
		var nx := int(ceil(float(st.beam) * 1.3 / FINE)) | 1
		var nz := int(ceil(float(st.length) * 1.1 / FINE)) | 1
		var x0 := -(nx - 1) * 0.5 * FINE
		var z0 := -(nz - 1) * 0.5 * FINE
		var sp := root.get_world_3d().direct_space_state
		var ok := PackedByteArray()
		ok.resize(nx * nz)
		var solid := PackedByteArray()
		solid.resize(nx * nz)
		for j in nz:
			var z := z0 + j * FINE
			var y: float = crew.deck_height(z)
			if not crew._deck.is_empty() and (z < crew._deck_z0 or z > crew._deck_z0 + crew._deck_dz * (crew._deck.size() - 1)): continue
			for i in nx:
				var x := x0 + i * FINE
				var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + HEAD, z), Vector3(x, y - 0.3, z), 1))
				if hit and absf(hit.position.y - y) < 0.16: ok[j * nx + i] = 1
				var low := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + 1.0, z), Vector3(x, y - 0.6, z), 1))
				if low: solid[j * nx + i] = 2 if low.position.y < y + 0.55 else 1
		# room for his body, sampled every CELL
		var r := int(ceil(BODY / FINE))
		var cx := (nx - 1) / 2
		var cz := (nz - 1) / 2
		var kx := int(cx * FINE / CELL)
		var kz := int(cz * FINE / CELL)
		var step := int(round(CELL / FINE))
		var rows: Array = []
		var grid := {}
		var over := {}
		var roof := {}
		var rim := int(ceil(RIM / FINE))
		for j in range(-kz, kz + 1):
			for i in range(-kx, kx + 1):
				var good := true
				for dj in range(-r, r + 1):
					for di in range(-r, r + 1):
						if di * di + dj * dj > r * r: continue
						var a := cx + i * step + di
						var b := cz + j * step + dj
						if a < 0 or b < 0 or a >= nx or b >= nz or ok[b * nx + a] == 0: good = false
				var here := Vector2i(i, j)
				var a0 := cx + i * step
				var b0 := cz + j * step
				if a0 < rim or b0 < rim or a0 >= nx - rim or b0 >= nz - rim or solid[b0 * nx + a0] != 2: continue
				var inside := true
				for dj in range(-rim, rim + 1):
					for di in range(-rim, rim + 1):
						if solid[(b0 + dj) * nx + a0 + di] == 0: inside = false
				if not inside: continue
				# (a mast or a post is hollow to a ray from above: feel for its sides)
				var p := Vector3(x0 + a0 * FINE, crew.deck_height(z0 + b0 * FINE), z0 + b0 * FINE)
				var clear := true
				for h: float in [0.8, 1.2]:
					for d: Vector3 in [Vector3(BODY, 0, 0), Vector3(-BODY, 0, 0), Vector3(0, 0, BODY), Vector3(0, 0, -BODY)]:
						if sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, h, 0), p + d + Vector3(0, h, 0), 1)): clear = false
				if not clear: continue
				over[here] = true
				for d: Vector3 in [Vector3.ZERO, Vector3(0.22, 0, 0), Vector3(-0.22, 0, 0), Vector3(0, 0, 0.22), Vector3(0, 0, -0.22)]:
					var up := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + d + Vector3(0, 1.3, 0), p + d + Vector3(0, 2.35, 0)))
					if up: roof[here] = "=" if up.position.y < p.y + 2.05 or roof.get(here, "") == "=" else ":"
				if good: grid[here] = 0
		# (Stage 1.96) where a level ends just between two rows, nobody may step off the edge of it: only the ladder joins them
		if model.find_child("GunMount_*", true, false):
			for c: Vector2i in over.keys():
				if over.has(c + Vector2i(0, 1)) and absf(crew.deck_height(c.y * CELL) - crew.deck_height((c.y + 1) * CELL)) > 0.2:
					var low := c if crew.deck_height(c.y * CELL) < crew.deck_height((c.y + 1) * CELL) else c + Vector2i(0, 1)
					over.erase(low)
					grid.erase(low)
		# scraps nobody could get to are no place to stand
		var n := 0
		for c: Vector2i in grid:
			if grid[c] != 0: continue
			n += 1
			var part: Array = [c]
			grid[c] = n
			var k := 0
			while k < part.size():
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if grid.get(part[k] + d, -1) == 0:
						grid[part[k] + d] = n
						part.append(part[k] + d)
				k += 1
			if part.size() < 4:
				for q in part: grid[q] = -2
		# (Stage 2.30) an outrigger canoe's booms lie right across her narrow hull and cut it into short lengths: where most of it would be lost for that, even the
		# short ones count, and one steps over the boom
		var all := over.duplicate()
		var ladders := _join(over, crew)
		if _lost > all.size() * 0.38:
			over = all
			ladders = _join(over, crew, 3)
		for c: Vector2i in grid.keys():
			if not over.has(c): grid.erase(c)
		for j in range(-kz, kz + 1):
			var s := ""
			for i in range(-kx, kx + 1): s += roof.get(Vector2i(i, j), "#") if grid.get(Vector2i(i, j), 0) > 0 else ("+" if over.has(Vector2i(i, j)) else ".")
			rows.append(s)
		out[id] = {"x0": snappedf(-kx * CELL, 0.01), "z0": snappedf(-kz * CELL, 0.01), "cell": CELL, "ladders": ladders, "rows": rows}
		var area := 0
		var more := 0
		for s: String in rows:
			area += s.count("#") + s.count("=") + s.count(":")
			more += s.count("+")
		print("%-16s %5.1f +%5.1f m2 of deck" % [id, area * CELL * CELL, more * CELL * CELL], "  steps ", ladders.size(), "  left out ", _lost)
		if id in show: for s: String in rows: print("   ", s)
		body.free()
		model.free()
	var f := FileAccess.open("res://data/decks.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "", false).replace("},\"", "},\n\""))
	f.close()
	quit()
