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
var _told := ""


## Stage 2.87: is there a rail, or anything else at the height of a man's waist, across the edge of the higher deck there?
func _railed(sp: PhysicsDirectSpaceState3D, crew: Node3D, x: float, za: float, zb: float) -> bool:
	var y := maxf(crew.deck_height(za), crew.deck_height(zb))
	for dx: float in [-0.18, 0.0, 0.18]:
		for h: float in [0.35, 0.6, 0.72]:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x + dx, y + h, za), Vector3(x + dx, y + h, zb), 1)
			if sp.intersect_ray(q): return true
	return false


## Stage 2.87: the ladders, where they really are. They had been taken to stand somewhere near the edge of the upper deck, as wide as three men and no longer than the gap in the deck there, so that
## people walked in among the treads, rose two metres in a stride and came out through the rail beside it. Here the treads are felt for with rays. One man goes up at a time, down the middle of the
## flight, from its foot to its head, and nobody comes at it from the side; nor nearer to the rail and the bulkhead on either side of it than his own breadth.
## Returns [[x, z of one end, z of the other, height there, height there, half the width], ...], and changes the cells to suit.
func _flights(over: Dictionary, grid: Dictionary, crew: Node3D, sp: PhysicsDirectSpaceState3D) -> Array:
	var out: Array = []
	_told = ""
	if crew._deck.is_empty(): return out
	var z_a: float = crew._deck_z0
	var z_b: float = crew._deck_z0 + crew._deck_dz * (crew._deck.size() - 1)
	var wide := 0
	for c: Vector2i in over: wide = maxi(wide, absi(c.x))
	var marks: Array = []
	for l: Node3D in crew.get_parent().find_children("Ladder_*", "", true, false): marks.append(crew.get_parent().to_local(l.global_position))
	var z := z_a
	while z < z_b - 0.1:
		var h0: float = crew.deck_height(z)
		var h1: float = crew.deck_height(z + 0.05)
		z += 0.05
		if absf(h1 - h0) < 0.6: continue
		var f := 1.0 if h1 < h0 else -1.0             # the way down
		var top := maxf(h0, h1)
		var low := minf(h0, h1)
		var edge := z - 0.025
		var rise := top - low
		# across the ship, where are there treads?
		var runs: Array = []
		var x := -wide * CELL - 0.4
		while x <= wide * CELL + 0.4:
			var foot := _treads(sp, x, edge, f, top, crew)
			if foot.y > 0.0:
				if not runs.is_empty() and x - float(runs[-1][1]) < 0.11: runs[-1][1] = x; runs[-1][2].append(foot)
				else: runs.append([x, x, [foot]])
			x += 0.05
		var able: Array = []
		for r: Array in runs:
			var w: float = r[1] - r[0]
			if w < 0.35 or w > 1.3: continue
			var mid: float = (r[0] + r[1]) * 0.5
			var d := 0.0
			if not marks.is_empty():
				d = 9.0
				for m: Vector3 in marks: if absf(m.z - edge) < 1.6: d = minf(d, absf(m.x - mid))
			var begins: Array = (r[2] as Array).map(func(v: Vector2) -> float: return v.x)
			var feet: Array = (r[2] as Array).map(func(v: Vector2) -> float: return v.y)
			begins.sort(); feet.sort()
			able.append([d, mid, w, feet[feet.size() / 2], begins[begins.size() / 2]])
		able.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		if OS.has_environment("DECKS_WHY") and able.is_empty(): print("    runs ", runs, " at ", edge)
		var found := ""
		for e: Array in able:
			var lx := snappedf(e[1], 0.01)
			var half: float = e[2] * 0.5
			var foot: float = edge + f * float(e[3])
			var col := roundi(lx / CELL)
			# keep off the rail, the bulkhead and the flight
			var gone := {}
			for c: Vector2i in over:
				var p := Vector2(c.x * CELL, c.y * CELL)
				var off := (p.y - edge) * f
				if (off > -0.28 and off < float(e[4]) + 0.16) or (off > 0.0 and off < float(e[3]) + 0.08 and absf(p.x - lx) < half + 0.24): gone[c] = true
			# and up the middle of it
			var ja := int(floor(minf(edge, foot) / CELL))
			var jb := int(ceil(maxf(edge, foot) / CELL))
			while ja > -999 and ja > int(floor(minf(edge, foot) / CELL)) - 5 and (not over.has(Vector2i(col, ja)) or gone.has(Vector2i(col, ja))): ja -= 1
			while jb < int(ceil(maxf(edge, foot) / CELL)) + 5 and (not over.has(Vector2i(col, jb)) or gone.has(Vector2i(col, jb))): jb += 1
			if not over.has(Vector2i(col, ja)) or gone.has(Vector2i(col, ja)) or not over.has(Vector2i(col, jb)) or gone.has(Vector2i(col, jb)):
				found += "  (A FLIGHT NOBODY CAN COME TO at x %.2f)" % lx
				continue
			for c: Vector2i in gone:
				over.erase(c)
				grid.erase(c)
			for j in range(ja + 1, jb): over[Vector2i(col, j)] = true
			found += "  flight at x %.2f, z %.2f to %.2f, %.2f m" % [lx, edge, foot, rise]
			out.append([lx, snappedf(minf(edge, foot), 0.01), snappedf(maxf(edge, foot), 0.01), snappedf(top if edge < foot else low, 0.01), snappedf(low if edge < foot else top, 0.01), snappedf(half, 0.01), snappedf(float(e[4]), 0.01)])
			break
		_told += found if found != "" else "  (no treads at z %.2f, %.2f m)" % [edge, rise]
	return out


## Going down from the edge of a deck at x: how far to where the planks really end, and how far to the foot of the steps there; (0, 0) if there are none.
func _treads(sp: PhysicsDirectSpaceState3D, x: float, edge: float, f: float, top: float, crew: Node3D) -> Vector2:
	var last := top
	var levels := 0
	var begin := 0.0
	var d := 0.0
	while d < 3.2:
		var z := edge + f * d
		var low: float = crew.deck_height(z + f * 0.03)
		if low > top - 0.3: low = crew.deck_height(edge + f * 0.3)
		var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, top + 0.1, z), Vector3(x, low - 0.3, z), 1))
		var y: float = hit.position.y if hit else low
		d += 0.03
		if levels == 0 and d < 0.3 and (y < low + 0.1 or last - y > 0.62): continue      # (a chink between the last plank and the first tread, or the deck drawn a hand's breadth short)
		if y > last + 0.08: return Vector2.ZERO                       # (up again: no stair)
		if last - y > 0.62: return Vector2.ZERO                       # (a drop)
		if y < top - 0.08 and levels == 0: begin = d - 0.03
		if y < last - 0.06:
			levels += 1
			last = y
		if y < low + 0.10: return Vector2(begin, d - 0.03) if levels >= 2 else Vector2.ZERO
	return Vector2.ZERO


func _initialize() -> void: _run.call_deferred()


## The parts of a deck on different levels (main deck, quarterdeck, forecastle) joined up: by the ladder on the
## starboard side of the bulkhead (where tools/blender/build_ships.py puts it), or, where it is no more than a high
## step, in several places across the ship. The cells between are added to `over`; what can't be reached is taken out.
## Returns [[x, z of one end, z of the other, height of one end, height of the other], ...].
func _join(over: Dictionary, crew: Node3D, least := 12, sp: PhysicsDirectSpaceState3D = null) -> Array:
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
				if rise > 0.25 and _railed(sp, crew, e[0].x * CELL, e[0].y * CELL, e[1].y * CELL): continue          # (Stage 2.87)
				var score: float = absf(e[0].x * CELL - x) + float(e[2]) * 0.1
				if score < bs:
					bs = score
					best = e
			if best.is_empty(): continue
			for i in range(-1, 2):
				for e: Array in list:
					if e[0].x != best[0].x + i: continue
					if i != 0 and rise > 0.25 and _railed(sp, crew, e[0].x * CELL, e[0].y * CELL, e[1].y * CELL): continue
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
				for h: float in ([0.6, 0.8, 1.2] if float(st.beam) > 3.0 else [0.8, 1.2]):                       # (Stage 2.87: and at the height of a breast rail, which comes to his waist: he had gone with a hip through it)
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
		var lanes := _flights(over, grid, crew, sp)
		var all := over.duplicate()
		var ladders := _join(over, crew, 12, sp)
		if _lost > all.size() * 0.38:
			over = all
			ladders = _join(over, crew, 3, sp)
		ladders = lanes + ladders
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
		print("%-16s %5.1f +%5.1f m2 of deck" % [id, area * CELL * CELL, more * CELL * CELL], "  steps ", ladders.size(), "  left out ", _lost, _told)
		if id in show: for s: String in rows: print("   ", s)
		body.free()
		model.free()
	var f := FileAccess.open("res://data/decks.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "", false).replace("},\"", "},\n\""))
	f.close()
	quit()
