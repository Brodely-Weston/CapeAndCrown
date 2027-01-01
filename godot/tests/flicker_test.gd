extends SceneTree
## Stage 2.84: surfaces that lie in one plane and look the same way fight for every pixel, and flicker as one moves. Stands in the houses of a town (its own and the shops, or all of them) and looks
## for such pairs among everything that is drawn there.
##   godot --headless --path . -s tests/flicker_test.gd -- port [key,key | all]
const NEAR := 0.0006              # m apart
const LEAST := 0.0012             # m2 of them
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var G: Node = root.get_node("Game")
	G.new_game()
	G.port_id = a[0] if a.size() > 0 else "lisbon"
	G.arrival = "in_town"
	G.minutes = 660.0
	G.time_scale = 0.0
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame
	await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	s.cam_rig.set_first_person(true)
	var keys: Array = Array(a[1].split(",")) if a.size() > 1 and a[1] != "all" else []
	var total := 0
	var houses := 0
	for b: Dictionary in s.town.plan.buildings:
		if not keys.is_empty() and not b.key in keys and not b.role in keys: continue
		if b.meta.get("inner") == null: continue
		s.player.global_position = b.at * Vector3(0, float(b.meta.levels[0]) + 0.15, 0.3)
		for i in 5: await process_frame
		var r := _look(s, b)
		houses += 1
		var sum := 0.0
		for k: String in r: sum += r[k][0]
		if r.is_empty(): continue
		total += 1
		print("%s (%s, %s): %.3f m2" % [b.key, b.role, b.meta.get("name", b.get("type", ""))  , sum])
		var ks: Array = r.keys()
		ks.sort_custom(func(x: String, y: String) -> bool: return r[x][0] > r[y][0])
		for k: String in ks.slice(0, 12): print("     %.4f m2  %s  at %s facing %s, %.1f mm" % [r[k][0], k, r[k][1], r[k][2], r[k][3] * 1000.0])
	print("flicker_test: %d houses, %d with something in the same plane" % [houses, total])
	quit()


func _open(mat: Material) -> bool:
	if mat is ShaderMaterial and mat.shader: return mat.shader.code.contains("cull_disabled")
	return mat is BaseMaterial3D and mat.cull_mode == BaseMaterial3D.CULL_DISABLED


func _look(s: Node, b: Dictionary) -> Dictionary:
	var inv: Transform3D = (b.at as Transform3D).affine_inverse()
	var hx: float = float(b.meta.size[0]) * 0.5 + 0.6
	var hz: float = float(b.meta.size[1]) * 0.5 + 0.6
	var lots := {}
	var faces := PackedVector3Array()
	for g: GeometryInstance3D in s.find_children("*", "GeometryInstance3D", true, false):
		if not (g is MeshInstance3D or g is MultiMeshInstance3D) or not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		if g.get_parent() is Skeleton3D: continue
		var mesh: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g.multimesh else null)
		if mesh == null: continue
		var xs: Array = [g.global_transform]
		if g is MultiMeshInstance3D:
			xs = []
			var n: int = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
			if n > 20000: continue
			for i in n: xs.append(g.global_transform * g.multimesh.get_instance_transform(i))
		var box := mesh.get_aabb()
		for xi in xs.size():
			var x: Transform3D = inv * (xs[xi] as Transform3D)
			var w := x * box
			if w.position.x > hx or w.end.x < -hx or w.position.z > hz or w.end.z < -hz: continue
			for si in mesh.get_surface_count():
				if mesh is ArrayMesh and mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES: continue
				var mat: Material = g.material_override if g.material_override else ((g as MeshInstance3D).get_active_material(si) if g is MeshInstance3D else mesh.surface_get_material(si))
				var open := _open(mat)
				var grow: float = float(mat.get_shader_parameter("grow")) if mat is ShaderMaterial and mat.get_shader_parameter("grow") != null else 0.0
				var who := "%s.%d%s" % [String(g.get_meta("prop")) if g.has_meta("prop") else String(g.name), si, "[%s]" % mat.resource_name if mat and mat.resource_name != "" else ""]
				var arr := mesh.surface_get_arrays(si)
				var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
				var col: Variant = arr[Mesh.ARRAY_COLOR]
				for k in range(0, ix.size() - 2, 3):
					var p := x * V[ix[k]]
					var q := x * V[ix[k + 1]]
					var t := x * V[ix[k + 2]]
					if minf(p.x, minf(q.x, t.x)) > hx or maxf(p.x, maxf(q.x, t.x)) < -hx or minf(p.z, minf(q.z, t.z)) > hz or maxf(p.z, maxf(q.z, t.z)) < -hz: continue
					faces.append_array([p, q, t])
					var nn := (t - p).cross(q - p)
					if nn.length() < 0.0008: continue
					nn = nn.normalized()
					p += nn * grow
					q += nn * grow
					t += nn * grow
					var c: Color = (col as PackedColorArray)[ix[k]] if col != null else Color.WHITE
					for side: float in ([1.0, -1.0] if open else [1.0]):
						var m := nn * side
						var d := m.dot(p)
						var key := Vector3i((m * 40.0).round())
						var lot: Dictionary = lots.get_or_add(key, {})
						(lot.get_or_add(roundi(d / 0.02), []) as Array).append([p, q, t, m, d, who, "%s.%d" % [g.get_instance_id(), xi], c, mat])
	# Is that place inside something solid, where nobody can look? Out from it: the first surface met shows its back. (Three ways, not square to anything.)
	var tri := TriangleMesh.new()
	tri.create_from_faces(faces)
	var hidden := func(at: Vector3, m: Vector3) -> bool:
		var n := 0
		for o: Vector3 in [Vector3(0.11, 0.07, 0.05), Vector3(-0.13, 0.05, 0.09), Vector3(0.06, -0.12, -0.10)]:
			var d := (m + o).normalized()
			var hit := tri.intersect_ray(at + m * 0.0045, d)
			if hit.is_empty(): continue
			var k: int = int(hit.face_index) * 3
			if (faces[k + 2] - faces[k]).cross(faces[k + 1] - faces[k]).dot(d) > 0.0: n += 1
		return n >= 2
	var out := {}
	for key: Vector3i in lots:
		for dk: int in lots[key]:
			var A: Array = lots[key][dk]
			var B: Array = A + lots[key].get(dk + 1, [])
			for i in A.size():
				var p: Array = A[i]
				var m: Vector3 = p[3]
				var u := (Vector3.UP if absf(m.y) < 0.8 else Vector3.RIGHT).cross(m).normalized()
				var v := m.cross(u)
				var P := PackedVector2Array([Vector2(p[0].dot(u), p[0].dot(v)), Vector2(p[1].dot(u), p[1].dot(v)), Vector2(p[2].dot(u), p[2].dot(v))])
				var pb := Rect2(P[0], Vector2.ZERO).expand(P[1]).expand(P[2])
				for j in range(i + 1, B.size()):
					var q: Array = B[j]
					if absf(q[4] - p[4]) > NEAR or (q[3] as Vector3).dot(m) < 0.9995: continue
					if is_same(q[8], p[8]) and q[7] == p[7] and q[5] == p[5]: continue          # (they look alike: nobody can tell which is in front)
					var Q := PackedVector2Array([Vector2(q[0].dot(u), q[0].dot(v)), Vector2(q[1].dot(u), q[1].dot(v)), Vector2(q[2].dot(u), q[2].dot(v))])
					if not pb.intersects(Rect2(Q[0], Vector2.ZERO).expand(Q[1]).expand(Q[2])): continue
					var area := 0.0
					var mid := Vector2.ZERO
					var of := 0
					for poly: PackedVector2Array in Geometry2D.intersect_polygons(P, Q):
						for z in poly.size():
							area += poly[z].cross(poly[(z + 1) % poly.size()]) * 0.5
							mid += poly[z]
							of += 1
					area = absf(area)
					if area < LEAST * 0.25: continue
					mid /= of
					var at: Vector3 = u * mid.x + v * mid.y + m * maxf(p[4], q[4])
					if hidden.call(at, m): continue
					var nm: Array = [p[5], q[5]]
					nm.sort()
					var k := "%s  |  %s" % nm
					if not out.has(k): out[k] = [0.0, at.snapped(Vector3.ONE * 0.01), m.snapped(Vector3.ONE * 0.1), absf(q[4] - p[4])]
					out[k][0] += area
	for k: String in out.keys(): if out[k][0] < LEAST: out.erase(k)
	return out
