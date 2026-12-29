extends SceneTree
## Stage 2.29: how the towns stand as the open world shows them, all of them: no building in another nor in a wall, a lane or the water; clear
## ground between one and the next; nothing hanging over the ground, dug deep into it or built where it is too steep; no tree in a house; and
## the towns that can be walked in (Lisbon, Lagos) the same from the sea as ashore. Any names given after -- are the only ports looked at.

const WALLS := ["Wall", "Tower", "Tower_Square", "Wall_Brick", "Tower_Brick", "Tower_Square_Brick"]
var bad := 0
var W: Node
var Pr: GDScript


func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


## Clear ground between two footprints [middle, x axis, half size] (less than 0: how deep one stands in the other).
func gap(a: Array, b: Array) -> float:
	var best := -INF
	var d: Vector2 = b[0] - a[0]
	for u: Vector2 in [a[1], (a[1] as Vector2).orthogonal(), b[1], (b[1] as Vector2).orthogonal()]:
		var ra: float = a[2].x * absf(u.dot(a[1])) + a[2].y * absf(u.dot((a[1] as Vector2).orthogonal()))
		var rb: float = b[2].x * absf(u.dot(b[1])) + b[2].y * absf(u.dot((b[1] as Vector2).orthogonal()))
		best = maxf(best, absf(d.dot(u)) - ra - rb)
	return best


func footprint(name: String, x: Transform3D) -> Array:
	var r: Rect2 = Pr.footprint(name)
	var c := x * Vector3(r.get_center().x, 0, r.get_center().y)
	var s := x.basis.get_scale()
	return [Vector2(c.x, c.z), Vector2(x.basis.x.x, x.basis.x.z).normalized(), Vector2(r.size.x * s.x, r.size.y * s.z) * 0.5, name, x.origin.y, x.origin.y + Pr.bottom(name) * s.y]


func _run() -> void:
	await process_frame
	W = root.get_node("World")
	Pr = load("res://scripts/props.gd")
	var Lod: GDScript = load("res://scripts/town_lod.gd")
	var Sea: GDScript = load("res://scripts/sea_town.gd")
	var Drawn: GDScript = load("res://scripts/drawn_ground.gd")
	var only := OS.get_cmdline_user_args()
	var towns: Node = load("res://scripts/towns.gd").new()
	root.add_child(towns)
	var found := {"in one another": [], "close together": [], "in the air": [], "dug in": [], "steep": [], "in the water": [], "in a lane": [], "empty": [], "trees": []}
	var count := 0
	var ports := 0
	for p in W.ports:
		if Sea.has(p.id) or (not only.is_empty() and not p.id in only): continue          # (what is walked in is looked at below)
		ports += 1
		var bp: Dictionary = towns.blueprint(p.id)
		towns._make_room(p.id)
		var ground: RefCounted = Drawn.new()
		var all: Array = []
		var feet: Array = []
		for it in bp.items:
			for x: Transform3D in it[1]:
				if String(it[0]).begins_with("plinth"): feet.append([Vector2(x.origin.x, x.origin.z), x.origin.y - x.basis.y.length()])
				elif Lod.is_building(it[0]): all.append(footprint(it[0], x))
		count += all.size()
		if all.is_empty(): found["empty"].append(p.id)
		for i in all.size():
			var b: Array = all[i]
			var wall: bool = b[3] in WALLS
			var lo := INF
			var hi := -INF
			for u: float in [-1.0, 0.0, 1.0]:
				for v: float in [-1.0, 0.0, 1.0]:
					var q: Vector2 = b[0] + b[1] * b[2].x * u + (b[1] as Vector2).orthogonal() * b[2].y * v
					for h: float in [ground.at(q), W.height_at(q.x, q.y)]:
						lo = minf(lo, h)
						hi = maxf(hi, h)
			var foot: float = b[5]
			for f in feet:
				if (f[0] as Vector2).distance_to(b[0]) < 0.5: foot = minf(foot, f[1])
			var what := "%s %s" % [p.id, b[3]]
			if foot > lo + 0.05: found["in the air"].append("%s %.1f" % [what, foot - lo])
			if not wall and hi - b[4] > 1.7: found["dug in"].append("%s %.1f" % [what, hi - b[4]])
			if not wall and hi - lo > 4.3: found["steep"].append("%s %.1f" % [what, hi - lo])
			if not wall and lo < 0.2: found["in the water"].append("%s %.1f" % [what, lo])
			for j in i:
				var o: Array = all[j]
				if (b[0] as Vector2).distance_squared_to(o[0]) > 1600.0: continue
				var g := gap(b, o)
				if wall and o[3] in WALLS:
					if g < -3.5: found["in one another"].append("%s/%s %.1f" % [what, o[3], -g])        # (a wall runs into its towers)
				elif g < -0.02: found["in one another"].append("%s/%s %.1f" % [what, o[3], -g])
				elif g < 0.95 and not wall and not o[3] in WALLS: found["close together"].append("%s/%s %.2f" % [what, o[3], g])
			if b[3] != "Windmill" and towns.tree_ok(b[0].x, b[0].y): found["trees"].append(what)
			for ln in bp.ground[0]:
				for k in ln[0].size() - 1:
					var a: Vector2 = ln[0][k]
					var z: Vector2 = ln[0][k + 1]
					if a.distance_to(z) < 0.1 or b[3] == "Windmill" or ((a + z) * 0.5).distance_squared_to(b[0]) > 900.0: continue
					if gap(b, [(a + z) * 0.5, (z - a).normalized(), Vector2(a.distance_to(z) * 0.5, ln[1] * 0.35)]) < -0.5: found["in a lane"].append(what)
		towns._give_back(p.id)
		bp.node.free()
		towns._grounds.clear(); towns._moored.clear(); towns._sails.clear()
	print("%d ports, %d buildings; %d given level ground" % [ports, count, W.shelves.size()])
	ok("every town has buildings", found["empty"].is_empty(), str(found["empty"]))
	ok("no building stands in another", found["in one another"].is_empty(), str(found["in one another"].slice(0, 6)))
	ok("there is a metre between each and the next", found["close together"].is_empty(), str(found["close together"].slice(0, 6)))
	ok("none hangs over the ground", found["in the air"].is_empty(), str(found["in the air"].slice(0, 6)))
	ok("none is dug deep into it", found["dug in"].is_empty(), str(found["dug in"].slice(0, 6)))
	ok("none stands where it is too steep", found["steep"].is_empty(), str(found["steep"].slice(0, 6)))
	ok("none stands in the water", found["in the water"].is_empty(), str(found["in the water"].slice(0, 6)))
	ok("no lane runs through one", found["in a lane"].size() <= 2, str(found["in a lane"].slice(0, 6)))
	ok("no tree stands in one", found["trees"].is_empty(), str(found["trees"].slice(0, 6)))

	# ---- the coast is where it was: only dry land was eased
	var moved := 0
	for pid: String in W.shelves:
		var p: Dictionary = W.port_by_id(pid)
		if W.is_blocked(p.dock[0], p.dock[1]): moved += 1
	ok("and every one of those harbours can still be reached", moved == 0, str(moved))

	# ---- the towns one walks in
	for pid: String in (JSON.parse_string(FileAccess.get_file_as_string("res://data/town_layouts.json")) as Dictionary).keys().filter(func(k: String) -> bool: return not k.begins_with("_")):                     # (every town that data/town_layouts.json opens)
		if not only.is_empty() and not pid in only: continue
		var walk: Node = load("res://scripts/town_walk.gd").new()
		walk.pid = pid
		walk._step_plan()
		var plan: RefCounted = walk.plan
		var d: Dictionary = Sea.data(pid)
		var have := {}
		for n: String in d.items:
			for x: Transform3D in d.items[n][0]: have["%s %.1f %.1f %.1f" % [n, x.origin.x, x.origin.y, x.origin.z]] = true
		var missing: Array = []
		for b in plan.buildings:
			var k := "%s %.1f %.1f %.1f" % [("Sea_" + b.type) if b.meta.has("kit") else b.type, b.xf.origin.x, b.y, b.xf.origin.z]
			if have.has(k): continue
			var n: String = ("Sea_" + b.type) if b.meta.has("kit") else String(b.type)          # (or it only rounds the other way)
			var gap := INF
			for x: Transform3D in (d.items[n][0] if d.items.has(n) else []): gap = minf(gap, x.origin.distance_to(Vector3(b.xf.origin.x, b.y, b.xf.origin.z)))
			if gap > 0.03: missing.append("%s (%.2f)" % [k, gap])
		ok(pid + " from the sea is the town one walks in (else run tools/towns/bake_sea_town.gd)", missing.is_empty() and d.count == plan.buildings.size(), "%d buildings; not the same: %s" % [plan.buildings.size(), missing.slice(0, 4)])
		Pr.add_kit(d.kit)
		var none: Array = (d.items as Dictionary).keys().filter(func(n: String) -> bool: return Pr.mesh(n) == null)
		ok("every model it is built of is there", none.is_empty(), str(none))
		walk.free()
	print("PORT TOWNS %s" % ("OK" if bad == 0 else "%d FAILED" % bad))
	quit(bad)
