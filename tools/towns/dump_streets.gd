extends SceneTree
## Stage 2.37: a walkable town's streets, squares, quay, houses and the height of its ground, for tools/towns/build_streets.py.
##   godot --headless --path godot -s ../tools/towns/dump_streets.gd -- lisbon      -> /tmp/streets_<port>.json, .bin
func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var port: String = OS.get_cmdline_user_args()[0]
	G.port_id = port
	G.arrival = "in_town"
	G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame
	await process_frame
	var s: Node = current_scene
	while not s.get("ready_to_play"): await process_frame
	var p = s.town.plan
	var st = p.streets
	var v := func(q: Vector2) -> Array: return [q.x, q.y]
	var d := {"port": port, "nx": p.nx, "nz": p.nz, "ox": p.ox, "oz": p.oz, "deck": p.DECK, "quay_w": p.quay_w, "sign": st.sign_(), "turn": atan2(p.side.y, p.side.x), "PX": st.PX, "ramped": p.ramped(),
		"quay": p.quay.map(func(q: Array) -> Array: return [q[0].x, q[0].y, q[1].x, q[1].y, q[2]]),
		"squares": p.layout.squares.map(func(q: Dictionary) -> Dictionary: return {"name": q.name, "paving": q.paving, "border": q.opt.get("border", ""), "soft": q.opt.get("soft", false),
			"c": v.call(q.c), "ax": v.call(q.ax), "az": v.call(q.az), "h": v.call(q.h), "g": v.call(q.get("g", Vector2.ZERO)), "y": q.get("y", 0.0)}),
		"streets": p.layout.streets.map(func(q: Dictionary) -> Dictionary: return {"name": q.name, "kind": q.kind, "w": q.w, "paving": q.paving, "gutter": q.gutter, "steps": q.steps, "order": q.order,
			"pts": Array(q.pts).map(func(e: Vector2) -> Array: return v.call(e)), "ys": (q.ys as Array).map(func(ids: PackedInt32Array) -> Array: return Array(ids).map(func(i: int) -> float: return st.ys[i]))}),
		"houses": p.buildings.map(func(b: Dictionary) -> Dictionary: return {"key": b.key, "type": b.type, "kind": b.meta.type, "c": v.call(b.c), "ax": v.call(b.ax), "az": v.call(b.az), "he": v.call(b.he), "y": b.y, "sill": v.call(b.sill),
			"parts": b.parts.map(func(e: Array) -> Array: return [v.call(e[0]), e[1] if e[1] is float else v.call(e[1])])}),
		"treads": st.treads.map(func(t: Array) -> Array: return [t[0].x, t[0].y, t[1].x, t[1].y, t[2], t[3]]),
		"gates": p.gates.map(func(g: Array) -> Array: return [g[0].x, g[0].y, g[1].x, g[1].y])}
	FileAccess.open("/tmp/streets_%s.json" % port, FileAccess.WRITE).store_string(JSON.stringify(d))
	var f := FileAccess.open("/tmp/streets_%s.bin" % port, FileAccess.WRITE)
	f.store_buffer((p.h as PackedFloat32Array).to_byte_array())
	f.store_buffer((p.inside as PackedInt32Array).to_byte_array() if p.inside is PackedInt32Array else PackedInt32Array(Array(p.inside)).to_byte_array())
	f.store_buffer(st.b_)
	print("STREETS moved ", p.moved, " ", p.layout.streets.size(), " streets, ", p.nx, " x ", p.nz)
	f.close()
	quit()
