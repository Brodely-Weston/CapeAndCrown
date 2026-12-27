extends SceneTree
## Stage 1.91: do the arms go into the clothes? People of every region, in what they wear there, standing, walking and running: how deep, in mm, any point of
## the clothes on trunk and legs lies inside a sleeve or hand, from a third of the way down the upper arm.
##   godot --headless --path godot -s tests/arms_test.gd [-- how many of each (1)] [region]
const SOFT := ["cloak", "mantle", "poncho", "shawl"]      # (hang over the arms)
const MOST := 0.030

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var CR = load("res://scripts/character_rig.gd")
	var CL = load("res://scripts/clothing.gd")
	var a := OS.get_cmdline_user_args()
	var each := int(a[0]) if a.size() > 0 else 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var n := 0
	var over := 0
	var by := {}                    # what was run into, on whom -> [times, deepest]
	var sum := {"stand": [0, 0.0], "walk": [0, 0.0], "run": [0, 0.0]}
	for region in CL.data().regions:
		if a.size() > 1 and region != a[1]: continue
		for w in ["man:", "man:sailor", "man:rich", "woman:", "woman:rich", "boy:", "girl:"]:
			for k in each:
				var L: Dictionary = CL.look(region, w.get_slice(":", 0), w.get_slice(":", 1), rng)
				var m: Dictionary = CR.spawn(L)
				root.add_child(m.node)
				n += 1
				var worst := 0.0
				for p in ["stand", "walk", "walk", "run", "run"]:
					var ph: float = PI * 0.5 if p == "stand" else rng.randf() * TAU
					CR.walk_pose(m, ph, 0.0 if p == "stand" else 1.0, 0.0, p == "run")
					var d: Array = depth(m)
					sum[p][1] = maxf(sum[p][1], d[0])
					if d[0] > 0.010:
						sum[p][0] += 1
						var key := "%s %s (%s) %s" % [L.kind, (L.wear[d[1]].id if L.wear.has(d[1]) else d[1]), ",".join(L.wear.values().filter(func(g): return CL.slot_of(g.id) in ["shirt", "body", "over"]).map(func(g): return g.id)), d[2]]
						if not by.has(key): by[key] = [0, 0.0, p, region]
						by[key][0] += 1
						if d[0] > by[key][1]: by[key][1] = d[0]; by[key][2] = p
					worst = maxf(worst, d[0])
				if worst > MOST: over += 1
				m.node.free()
	var keys := by.keys()
	keys.sort_custom(func(x, y): return by[x][1] > by[y][1])
	for k in keys.slice(0, 45): print("  %3.0f mm x%d %s: %s [%s]" % [by[k][1] * 1000.0, by[k][0], by[k][2], k, by[k][3]])
	for p in sum: print("%s: deepest %.0f mm, deeper than 10 mm %d times" % [p, sum[p][1] * 1000.0, sum[p][0]])
	print("%s: %d people of %d with more than %.0f mm" % ["ALL OK" if over <= n * 0.02 else "FAILED", over, n, MOST * 1000.0])
	quit(0 if over <= n * 0.02 else 1)

static func depth(m: Dictionary) -> Array:
	var CR = load("res://scripts/character_rig.gd")
	var PE = load("res://scripts/people.gd")
	var h: Dictionary = PE.kind(m.look.kind).head
	var at: Array[Transform3D] = []
	var x: Array[Transform3D] = []
	for i in CR.PARTS.size():
		var n: Node = m.parts[CR.PARTS[i]]
		var t := Transform3D()
		while n != m.node:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		at.append(t)
		x.append(t * PE.bind_pose(h, CR.PARTS[i]).affine_inverse())
	for i in PE.FINE.size(): x.append(x[PE.FINE_PARENT[i]])           # (Stage 2.38: hands and toes go with what they hang from)
	var arm := [[], []]
	var body: Array = []
	for s in m.meshes:
		if s in ["face", "hair", "beard", "head"] or (s == "over" and m.look.wear.over.id in SOFT): continue
		var r: Array = (m.meshes[s].mesh as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = r[0]
		var bs: Array = (m.meshes[s].mesh as ArrayMesh).surface_get_blend_shape_arrays(0)
		var base := v.duplicate()
		for j in bs.size():
			var amt: float = (m.meshes[s] as MeshInstance3D).get_blend_shape_value(j)
			if absf(amt) < 0.01: continue
			var to: PackedVector3Array = bs[j][0]
			for i in v.size(): v[i] += (to[i] - base[i]) * amt
		var B: PackedInt32Array = r[Mesh.ARRAY_BONES]
		var W: PackedFloat32Array = r[Mesh.ARRAY_WEIGHTS]
		for i in v.size():
			var q := Vector3.ZERO
			var w := [0.0, 0.0]
			for k in 4:
				var b := B[i * 4 + k]
				if W[i * 4 + k] > 0.0:
					q += x[b] * v[i] * W[i * 4 + k]
					if b in [3, 5] or (b >= 13 and b < 27 and b % 2 == 1): w[0] += W[i * 4 + k]
					elif b in [4, 6] or (b >= 13 and b < 27): w[1] += W[i * 4 + k]
			if w[0] > 0.97: arm[0].append(q)
			elif w[1] > 0.97: arm[1].append(q)
			elif w[0] + w[1] < 0.05: body.append([q, s])
	var worst := 0.0
	var where := ""
	var place := ""
	for sd in 2:
		var B: Dictionary = m.look.body
		var shift := Vector3((0.015 * B.shoulders + 0.005 * B.arms) * (0.7 if m.look.kind == "child" else 1.0) * (-1.0 if sd == 0 else 1.0), 0, 0)      # (style.py: shx)
		var S: Vector3 = at[3 + sd].origin + shift
		var E: Vector3 = at[5 + sd].origin + shift
		var H: Vector3 = at[5 + sd] * Vector3(0, -m.fore, 0) + shift
		var lu := (E - S).length()
		var total := lu + (H - E).length()
		var along := func(q: Vector3) -> Array:
			var c1 := Geometry3D.get_closest_point_to_segment(q, S, E)
			var c2 := Geometry3D.get_closest_point_to_segment(q, E, H)
			return [(c1 - S).length(), q - c1] if (q - c1).length() < (q - c2).length() else [lu + (c2 - E).length(), q - c2]
		var bins: Array = []      # by place along the arm (24) and direction round it (12): how far out the sleeve is
		bins.resize(24 * 12)
		bins.fill(0.0)
		var ax := (H - S).normalized()
		var u := ax.cross(Vector3.BACK).normalized()
		var w := ax.cross(u)
		var cell := func(o: Array) -> int: return clampi(int(o[0] / total * 24.0), 0, 23) * 12 + (int((atan2(o[1].dot(w), o[1].dot(u)) + PI) / TAU * 12.0) % 12)
		for q in arm[sd]:
			var o: Array = along.call(q)
			var c: int = cell.call(o)
			bins[c] = maxf(bins[c], (o[1] as Vector3).length())
		for b in body:
			var o: Array = along.call(b[0])
			if o[0] < lu * 0.36: continue
			var d: float = bins[cell.call(o)] - (o[1] as Vector3).length()
			if d > worst:
				worst = d
				where = b[1]
				place = "%d%%" % (int(10.0 * o[0] / total) * 10)
	return [worst, where, place]
