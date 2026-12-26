extends SceneTree
## Stage 2.31: what every town has to stand on, for tools/towns/build_layouts.py: the lie of the land round each port in the town's own
## measure (t metres along the quay from its middle, u metres inland), its quay and jetties, its walls, and how far its houses reach.
##   godot --headless --path godot -s ../tools/towns/dump_ground.gd -- OUTDIR [ports...]
const STEP := 3.0


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var W: Node = root.get_node("World")
	var towns: Node = load("res://scripts/towns.gd").new()
	root.add_child(towns)
	var args := OS.get_cmdline_user_args()
	var dir := args[0]
	DirAccess.make_dir_recursive_absolute(dir)
	for p in W.ports:
		if args.size() > 1 and not p.id in args.slice(1): continue
		var bp: Dictionary = towns.blueprint(p.id)
		var g: Dictionary = bp.g
		var shore: Vector2 = g.shore
		var out: Vector2 = g.out
		var side: Vector2 = g.side
		var tu := func(q: Vector2) -> Array: return [snappedf((q - shore).dot(side), 0.1), snappedf(-(q - shore).dot(out), 0.1)]
		var R := 190.0 if p.get("kind", "") == "capital" or p.get("big", false) else (60.0 if p.get("kind", "") == "village" else 120.0)
		var o := {"id": p.id, "name": p.name, "nation": p.nation, "kind": p.get("kind", ""), "R": R, "shore": [shore.x, shore.y], "out": [out.x, out.y], "side": [side.x, side.y], "islet": g.has("islet"), "quay_w": g.quay[1], "walls": [], "houses": [], "jetties": []}
		o["quay"] = (g.quay[0] as Array).map(func(q: Array) -> Array: return tu.call(q[0]))
		for l in ([g.wall_line] if g.has("wall_line") else []): o.walls = (l as Array).map(func(q: Vector2) -> Array: return tu.call(q))
		for j in g.jetties: o.jetties.append([tu.call(j[0]), snappedf(j[2], 0.1), snappedf(j[3], 0.1)])
		if g.has("market"): o["market"] = tu.call(g.market[0]) + [g.market[1]]
		for it in bp.items:
			var n: String = it[0]
			if not (n.begins_with("House") or n.begins_with("Hut") or "Church" in n or "Temple" in n or "Mosque" in n or "Longhouse" in n or "Hall" in n or "Wall" in n or "Tower" in n or "Castle" in n): continue
			for x: Transform3D in it[1]: o.houses.append(tu.call(Vector2(x.origin.x, x.origin.z)) + [n])
		var ht := R + 45.0
		var nt := int(ht * 2.0 / STEP) + 1
		var nu := int((R * 2.0 + 150.0) / STEP) + 1
		var hs := PackedInt32Array()
		for j in nu:
			for i in nt:
				var q := shore + side * (-ht + i * STEP) - out * (-105.0 + j * STEP)
				hs.append(int(round(W.height_at(q.x, q.y) * 100.0)))
		o["t0"] = -ht
		o["u0"] = -105.0
		o["nt"] = nt
		o["nu"] = nu
		o["step"] = STEP
		o["h"] = hs
		var f := FileAccess.open(dir + "/" + p.id + ".json", FileAccess.WRITE)
		f.store_string(JSON.stringify(o))
		f.close()
	print("done")
	quit()
