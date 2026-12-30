extends SceneTree
## Stage 2.59: how broad every hull is, at 48 places along her and 12 heights from well under the water to her rail: the sea is left out just where she is
## (scripts/hull_shape.gd, shaders/ocean.gdshader). Run it again when a ship's model changes:
##   godot --headless --path godot -s ../tools/ships/hull_shapes.gd
const ALONG := 48
const HIGH := 12


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	for a in ["Merchants", "Economy", "Weather"]:
		if root.has_node(a): root.get_node(a).process_mode = Node.PROCESS_MODE_DISABLED
	var ship: GDScript = load("res://scripts/ship.gd")
	var W: Node = root.get_node("World")
	var out := {"along": ALONG, "high": HIGH, "ships": {}}
	var rows: Array = []
	for id: String in W.ships:
		var path: String = ship.model_path(id)
		if not ResourceLoader.exists(path): continue
		var model: Node3D = load(path).instantiate()
		var st: Dictionary = W.ships[id]
		var gun: float = ship.gunwale(id, model)
		var tris := PackedVector3Array()
		for n: String in ["Hull", "Whole_1", "Whole_2"]:
			for mi: MeshInstance3D in model.find_children(n, "MeshInstance3D", true, false):
				var t := Transform3D()
				var p: Node = mi
				while p != model and p != null:
					t = (p as Node3D).transform * t
					p = p.get_parent()
				for v in mi.mesh.get_faces(): tris.append(t * v)
		var parts: Array = []                                  # [middle, half length, reach to either side, rail]
		for e: Node3D in model.find_children("Dry_*", "", true, false):
			var p := String(e.name).split("_")
			parts.append([e.position, float(p[2]) / 100.0 * 1.12, float(p[3]) / 100.0 * 1.3, e.position.y])
		if parts.is_empty(): parts.append([Vector3.ZERO, float(st.length) * 0.56, float(st.beam) * 0.58, gun])
		var list: Array = []
		for q: Array in parts:
			var lo := -maxf(0.5, minf(float(st.beam), q[2] * 2.0) * 0.32)
			var hi := float(q[3])
			var first := rows.size()
			for h in HIGH: rows.append(_cut(tris, q[0], q[1], q[2], lerpf(lo, hi, h / float(HIGH - 1))))
			list.append([first / HIGH, snappedf(q[1], 0.01), snappedf(lo, 0.01), snappedf(hi, 0.01)])
			if q == parts[0]:
				var w := ""
				for i in range(0, ALONG, 6): w += "%.2f " % rows[first + 4][i]
				print("%-18s %d hulls, rail %.2f, near the water: %s" % [id, parts.size(), hi, w])
		out.ships[id] = list
		model.free()
	var img := Image.create(ALONG, rows.size(), false, Image.FORMAT_RH)
	for j in rows.size():
		for i in ALONG: img.set_pixel(i, j, Color(rows[j][i], 0, 0))
	out.shape = img
	var r := preload("res://scripts/hull_shape.gd").new()
	r.ships = out.ships
	r.shape = img
	ResourceSaver.save(r, "res://data/hull_shapes.res", ResourceSaver.FLAG_COMPRESS)
	print("DONE ", rows.size() / HIGH, " hulls")
	quit()


## Half her breadth at that height, stem to stern (-z is ahead).
func _cut(tris: PackedVector3Array, mid: Vector3, half: float, reach: float, y: float) -> PackedFloat32Array:
	var w := PackedFloat32Array()
	w.resize(ALONG)
	for k in range(0, tris.size(), 3):
		var a := tris[k]
		var b := tris[k + 1]
		var c := tris[k + 2]
		if minf(a.y, minf(b.y, c.y)) > y or maxf(a.y, maxf(b.y, c.y)) < y: continue
		var at := PackedVector2Array()
		for e: Array in [[a, b], [b, c], [c, a]]:
			if (e[0].y > y) != (e[1].y > y):
				var m: Vector3 = (e[0] as Vector3).lerp(e[1], (y - e[0].y) / (e[1].y - e[0].y))
				at.append(Vector2(m.z - mid.z, absf(m.x - mid.x)))
		if at.size() < 2: continue
		var p := at[0] if at[0].x < at[1].x else at[1]
		var r := at[1] if at[0].x < at[1].x else at[0]
		if maxf(p.y, r.y) > reach: continue
		var i0 := maxi(0, ceili((p.x / half * 0.5 + 0.5) * (ALONG - 1)))
		var i1 := mini(ALONG - 1, floori((r.x / half * 0.5 + 0.5) * (ALONG - 1)))
		for i in range(i0, i1 + 1):
			var z := (i / float(ALONG - 1) - 0.5) * 2.0 * half
			w[i] = maxf(w[i], lerpf(p.y, r.y, (z - p.x) / maxf(0.0001, r.x - p.x)))
	return w
