extends SceneTree
## Stage 2.35: is there ground everywhere in a town? Looks straight down on every half metre inside the edge of the town, and says where there is a hole:
##   cut     the ground is cut away for a building, but no part of the building is over it
##   under   the ground beside a building lies deeper than its walls reach down (not in the towns of Stage 2.49 and later, where a plinth goes down to it)
##   pit     the ground drops by more than 4.5 metres from one metre to the next, with no wall, step or quay there
##   water   the ground lies under the water, inside the town and not at the quay
##   godot --headless --path godot -s ../tools/towns/check_ground.gd -- <port>... | all <plan>
## (also part of tests/town_zones_test.gd)

func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	var Layout: GDScript = load("res://scripts/town_layout.gd")
	Layout.has("lisbon")
	var a := OS.get_cmdline_user_args()
	var ports: Array = Array(a)
	if a.size() > 1 and a[0] == "all":
		ports = (JSON.parse_string(FileAccess.get_file_as_string("res://data/town_plans/%s.json" % a[1])) as Dictionary).keys()
		for p: String in ports: if not Layout._all.has(p): Layout._all[p] = {"plan": a[1]}
	for pid: String in ports:
		G.port_id = pid
		G.arrival = "in_town"
		G.minutes = 660.0
		G.time_scale = 0.0
		change_scene_to_file("res://scenes/town.tscn")
		await process_frame
		await process_frame
		var s: Node = current_scene
		while not s.get("ready_to_play"): await process_frame
		var bad := holes(s.town)
		print("GROUND %-14s %s" % [pid, "whole" if bad.is_empty() else "%d places: %s" % [bad.size(), bad.slice(0, 6)]])
		if not bad.is_empty():
			for w: String in ["cut", "under", "pit", "water"]: print("       ", w, " ", bad.filter(func(x: String) -> bool: return x.begins_with(w)).size())
	quit()


static func holes(town: Node) -> Array:
	var plan = town.plan
	var out: Array = []
	var over := {}                                       # by building type: what of it is seen from above, 0.5 m squares
	for b in plan.buildings:
		if not over.has(b.type): over[b.type] = _from_above(b)
		var o: Dictionary = over[b.type]
		plan._each_near(b, 0.0, func(k: int, lx: float, lz: float) -> void:
			if plan.inside[k] != b.n + 1: return
			var sc := Vector2((b.at as Transform3D).basis.x.length(), (b.at as Transform3D).basis.z.length())
			var c: Vector3 = (b.at as Transform3D).affine_inverse() * Vector3(b.c.x, b.y, b.c.y)
			var u := Vector2i(floori((c.x + lx / sc.x) * 2.0), floori((c.z + lz / sc.y) * 2.0))
			for i in [-1, 0, 1]: for j in [-1, 0, 1]: if o.has(u + Vector2i(i, j)): return          # (it is over it, or its wall is)
			out.append("cut %s %.0v" % [b.key, b.c + b.ax * lx + b.az * lz]))
		plan._each_near(b, 0.8, func(k: int, lx: float, lz: float) -> void:
			if plan.inside[k] == 0 and plan.stands_on(b, lx, lz, -0.8) and plan.h[k] < b.y - 2.95 and not plan.ramped(): out.append("under %s %.0v (%.1f)" % [b.key, b.c + b.ax * lx + b.az * lz, b.y - plan.h[k]]))
	for j in range(7, plan.nz - 7):
		for i in range(7, plan.nx - 7):
			var k: int = j * plan.nx + i
			if plan.inside[k] != 0: continue
			var q := Vector2(plan.ox + i, plan.oz + j)
			if plan.within(q) < 1.0: continue
			var by_quay: bool = plan.qu.size() > 0 and plan.qu[k] < plan.quay_w + 1.5
			if by_quay or (plan.canals and plan.canals.near[k] < 2.5): continue
			if plan.h[k] < 0.3 and not plan.quay.is_empty():
				var u: Array = plan.quay_at(q)
				if u[1] > 0.0 or u[0] < plan.quay_w + 1.5: continue          # (the strand beside the quay)
			if plan.h[k] < 0.3: out.append("water %.0v" % q); continue
			for e: int in [1, plan.nx]:
				if plan.inside[k + e] != 0 or (plan.qu.size() > 0 and plan.qu[k + e] < plan.quay_w + 1.5): continue
				if absf(plan.h[k] - plan.h[k + e]) > (5.4 if plan.ramped() else 4.5) and plan.streets.tread_h[k] == -INF and plan.streets.tread_h[k + e] == -INF: out.append("pit %.0v (%.1f)" % [q, absf(plan.h[k] - plan.h[k + e])])
	return out


static func _from_above(b: Dictionary) -> Dictionary:
	var out := {}
	for mi: MeshInstance3D in (b.node as Node).find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		var x: Transform3D = (b.at as Transform3D).affine_inverse() * mi.global_transform
		var f := mi.mesh.get_faces()
		for t in range(0, f.size(), 3):
			var p: Array = [x * f[t], x * f[t + 1], x * f[t + 2]]
			var u := PackedVector2Array(p.map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.z)))
			if absf((u[1] - u[0]).cross(u[2] - u[0])) < 0.002: continue
			var r := Rect2(u[0], Vector2.ZERO).expand(u[1]).expand(u[2])
			for i in range(floori(r.position.x * 2.0), floori(r.end.x * 2.0) + 1):
				for j in range(floori(r.position.y * 2.0), floori(r.end.y * 2.0) + 1):
					if not out.has(Vector2i(i, j)) and Geometry2D.is_point_in_polygon(Vector2(i + 0.5, j + 0.5) * 0.5, u): out[Vector2i(i, j)] = true
	return out
