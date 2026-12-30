extends SceneTree
## Stage 2.59: does a mast, shroud or stay show through the canvas? Every ship's sails, braced all the way round and filled both ways: how many of the ropes and masts beside a sail
## pass through the cloth, as it is held now (scripts/sail_clear.gd) and as it would hang by itself.
##   godot --headless --path godot -s tests/sail_clear_test.gd [-- type ...]
func _initialize() -> void: _run.call_deferred()


var tell := false
var U2: PackedVector2Array
var box: AABB


func _through(tris: PackedInt32Array, v: PackedVector3Array, picked: Array, u: int, ax: int, fwd: float) -> Array:
	var bad := 0
	var worst := 0.0
	for p: Array in picked:
		var a: Vector3 = p[1]
		var b: Vector3 = p[2]
		var deep := 0.0
		for t in range(0, tris.size(), 3):
			var x := v[tris[t]]
			var y := v[tris[t + 1]]
			var z := v[tris[t + 2]]
			var hit = Geometry3D.segment_intersects_triangle(a, b, x, y, z)
			if hit == null: continue
			# how much of it is on the wrong side near there: the farthest corner's height over the line
			var q := a.lerp(b, clampf(((x + y + z) / 3.0 - a).dot(b - a) / maxf((b - a).length_squared(), 1e-6), 0.0, 1.0))
			for c: Vector3 in [x, y, z]: deep = maxf(deep, (c[ax] - q[ax]) * fwd * p[4] + p[3])
			if tell: print("SCX side %d r %.2f hit (%.2f %.2f %.2f) box %s line %.1v %.1v tri free %s" % [p[4], p[3], hit.x, hit.y, hit.z, box, a, b, [0, 1, 2].map(func(i): return snappedf(maxf(U2[tris[t + i]].x, U2[tris[t + i]].y), 0.01))])
		if deep > 0.0: bad += 1
		worst = maxf(worst, deep)
	return [bad, worst]


func _run() -> void:
	await process_frame
	for a in ["Merchants", "Economy", "Weather"]: root.get_node(a).process_mode = Node.PROCESS_MODE_DISABLED
	var W: Node = root.get_node("World")
	var only := OS.get_cmdline_user_args()
	var fails := 0
	var all0 := 0
	var all1 := 0
	for id: String in W.ships:
		if only.size() and not id in only: continue
		var model: Node3D = load("res://assets/models/%s.glb" % W.ships[id].get("model", "caravel")).instantiate()
		root.add_child(model)
		var L: Array = SailClear.lines(model)
		var said := ""
		var n0 := 0
		var n1 := 0
		for piv: Node3D in model.find_children("Pivot_*", "", true, false):
			var n := String(piv.name).substr(6)
			var sail := piv.find_child("Sail_" + n, false, false) as MeshInstance3D
			if sail == null: continue
			var sq := n.begins_with("Sq")
			var limn := piv.find_child("BraceLimit_" + n, false, false) as Node3D
			var offn := piv.find_child("SideOffset_" + n, false, false) as Node3D
			var lim: float = limn.position.x if limn else (0.55 if sq else 1.05)
			var off: float = offn.position.x if offn else 0.0
			var arr := sail.mesh.surface_get_arrays(0)
			var v0: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
			var tris: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var flat := SailClear.spacing(sail.mesh)
			var ax := 2 if sq else 0
			var fwd := -1.0 if sq else 1.0
			var u := 0 if sq else 2
			var worst := 0.0
			var who := 0
			for k in 7:
				var side := 1.0 if sq or k >= 3 else -1.0
				piv.rotation.y = lerpf(-lim, lim, k / 6.0) if sq else side * lerpf(0.12, minf(lim, 1.05), absf(k - 3) / 3.0 if k > 3 else absf(2 - k) / 2.0)
				sail.position.x = 0.0 if sq else off * side
				for fill: float in ([1.0, -0.6] if sq else [side]):
					var s := {"sail": sail, "pivot": piv, "square": sq, "aabb": sail.get_aabb()}
					var gone := {}
					if not sq:
						for g: String in ["L", "R"]:
							if model.find_child("Shrouds_%s_%s" % [n, g], true, false) and (side > 0.0) == (g == "R"): gone[n + g] = true
					var picked := SailClear.near(s, L, sail.global_transform.affine_inverse() * model.global_transform, gone)
					var v := v0.duplicate()
					for i in v.size(): v[i][ax] *= fill
					var before := _through(tris, v, picked, u, ax, fwd)
					var ho := SailClear.hang_off(s, picked)
					for q: Array in picked:
						q[1][ax] -= ho * fwd
						q[2][ax] -= ho * fwd
					for i in v.size(): v[i] = SailClear.held(v[i], SailClear.give(v0[i], uv2[i], sq, sail.get_aabb()), sq, picked, flat)
					tell = only.size() == 1
					U2 = uv2
					box = sail.get_aabb()
					if tell: print("SCX -- ", n, " brace %.2f fill %.1f hang %.2f" % [piv.rotation.y, fill, ho])
					var after := _through(tris, v, picked, u, ax, fwd)
					tell = false
					n0 += before[0]
					n1 += after[0]
					if after[1] > worst: worst = after[1]
					who = maxi(who, after[0])
			if who > 0: said += "  %s: up to %d, %.2f m" % [n, who, worst]
		all0 += n0
		all1 += n1
		print("SC  %-18s %3d lines  by itself %4d through, now %3d %s" % [id, L.size(), n0, n1, said])
		model.free()
	print("SC  ALL by itself ", all0, " now ", all1)
	quit(0)
