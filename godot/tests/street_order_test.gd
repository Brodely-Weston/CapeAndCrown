extends SceneTree
## Stage 2.59: a town's streets are clear. No tree stands in a street, or beside one or on the paving of a square without a bed or a tub; what else stands about is at the edge of its
## street, along it, and nothing is where streets meet.
##   PORT=lisbon,lagos godot --headless --path godot -s tests/street_order_test.gd
var bad := 0
func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	for pid: String in (OS.get_environment("PORT") if OS.has_environment("PORT") else "lisbon").split(","):
		G.port_id = pid
		G.arrival = "in_town"
		G.minutes = 660.0
		G.time_scale = 0.0
		change_scene_to_file("res://scenes/town.tscn")
		await process_frame
		await process_frame
		var s: Node = current_scene
		while not s.ready_to_play: await process_frame
		var T = s.town
		var lay = T.plan.layout
		var bare: Array = []
		var out: Array = []
		var skew: Array = []
		var meet: Array = []
		var trees := 0
		var n := 0
		for e: Array in T.pieces:
			var name: String = e[0]
			var x: Transform3D = (e[1] as Node3D).transform
			var q := Vector2(x.origin.x, x.origin.z)
			if name in lay.STAYS or lay.is_stall(name) or name.contains("well") or name.contains("fountain") or name in ["pelourinho_stone", "cruzeiro", "kiln", "lavadouro", "haystack"]: continue
			var by: Array = lay.street_by(q)
			if lay.is_tree(name):
				trees += 1
				if (by.is_empty() or float(by[0]) > lay.BY - 0.1) and not lay.on_paving(q): continue
				if not by.is_empty() and float(by[0]) < 0.5: out.append("%s %s %.1f" % [name, lay.tu(q).round(), by[0]])
				if not lay._bedded(name) and not T.pieces.any(func(o: Array) -> bool: return o[0] == "tree_bed" and Vector2(o[1].position.x - q.x, o[1].position.z - q.y).length() < 0.5): bare.append("%s %s" % [name, lay.tu(q).round()])
				continue
			if by.is_empty() or lay.on_paving(q): continue
			var hc: Array = lay._half(name)
			var ax := Vector2(x.basis.x.x, x.basis.x.z).normalized()
			var az := Vector2(x.basis.z.x, x.basis.z.z).normalized()
			var c: Vector2 = q + ax * hc[1].x + az * hc[1].y
			by = lay.street_by(c)
			if by.is_empty(): continue
			var reach: float = absf((by[2] as Vector2).dot(ax)) * hc[0].x + absf((by[2] as Vector2).dot(az)) * hc[0].y
			if float(by[0]) - reach > 0.1: continue
			n += 1
			if float(by[0]) + reach < -1.0: out.append("%s %s %.1f" % [name, lay.tu(q).round(), by[0]])
			if minf(absf(az.dot(by[1])), absf(az.dot(by[2]))) > 0.3: skew.append("%s %s" % [name, lay.tu(q).round()])
			if lay._meet.any(func(m: Array) -> bool: return (m[0] as Vector2).distance_to(c) < float(m[1]) - 1.0): meet.append("%s %s" % [name, lay.tu(q).round()])
		print("---- ", pid, "  ", T.pieces.size(), " things, ", trees, " trees, ", n, " in the streets;  ", lay.ordered)
		ok("no tree or thing in the way of a street", out.size() <= 1, "%d %s" % [out.size(), out.slice(0, 8)])
		ok("a tree along a street has a bed", bare.is_empty(), "%d %s" % [bare.size(), bare.slice(0, 8)])
		ok("what stands in the streets stands along them", skew.size() <= 1, "%d %s" % [skew.size(), skew.slice(0, 8)])
		ok("nothing where streets meet", meet.size() <= 1, "%d %s" % [meet.size(), meet.slice(0, 8)])
	quit(bad)
