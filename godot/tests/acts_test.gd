extends SceneTree
## Stage 2.46: everything that townsfolk and sailors do with their hands, on people of several builds and in what is worn in several countries: how deep an arm goes into trunk or head (mm), how far a hand that
## has hold of something is from it, and whether what is held goes through the ground.
##   godot --headless --path godot -s tests/acts_test.gd [-- acts with commas between]
const ACTS := ["", "hammer", "low", "saw", "knead", "throw_pot", "weave", "twist", "sew", "mend", "write", "lean", "wipe", "wares", "cry", "pick", "think", "hips", "clasp", "behind", "brow", "speak", "yawn", "stretch", "slump", "sulk", "crossed", "lean_back", "fidget", "gaze", "wave", "dance", "bounce", "kick", "sweep", "draw", "dip", "scrub", "fish", "guard", "toss", "hop",
	"swab", "haul", "lookout", "repair", "coil", "load", "walk", "sit:", "sit:drink", "sit:pray", "bear:basket", "bear:washing", "bear:jar", "bear:halberd", "bear:tray"]
## Whose hands are on it, and which thing it is
const HELD := {"hammer": ["R"], "low": ["R"], "saw": ["R"], "knead": ["L", "R"], "throw_pot": ["L", "R"], "weave": ["L", "R"], "twist": ["L", "R"], "sew": ["L"], "mend": ["L"], "write": ["L", "R"], "wipe": ["L", "R"], "wares": ["L", "R"], "sweep": ["L", "R"],
	"draw": ["L", "R"], "dip": ["L", "R"], "scrub": ["L", "R"], "fish": ["L", "R"], "guard": ["R"], "swab": ["L", "R"], "repair": ["R"], "load": ["L", "R"], "sit:drink": ["R"], "bear:jar": ["R"], "bear:halberd": ["R"], "bear:tray": ["L", "R"]}
const DEEP := 0.042
const OFF := 0.045

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var CR = load("res://scripts/character_rig.gd")
	var CL = load("res://scripts/clothing.gd")
	var TP = load("res://scripts/town_poses.gd")
	var a := OS.get_cmdline_user_args()
	var rng := RandomNumberGenerator.new()
	rng.seed = 46
	var bad := 0
	for what: String in ACTS:
		if a.size() > 0 and not what in a[0].split(","): continue
		var deep := 0.0
		var on := ""
		var off := 0.0
		var off_on := ""
		var under := 0.0
		for w: String in ["iberia man ", "iberia man sailor", "india woman ", "iberia man rich", "iberia man fat", "guinea woman ", "iberia boy "]:
			var b := w.split(" ")
			if b[1] == "boy" and not what in ["", "hop", "toss", "bear:basket", "sit:"]: continue
			var more := {"fat": 1.0} if b[2] == "fat" else {}
			var region: String = b[0] if CL.data().regions.has(b[0]) else CL.data().regions.keys()[(b[0].length() * 5) % CL.data().regions.size()]
			var p: Dictionary = CR.spawn(CL.look(region, b[1], "" if b[2] == "fat" else b[2], rng, more))
			root.add_child(p.node)
			p.id = 2
			p.phase = 0.0
			p.sex = "W" if b[1] == "woman" else ("B" if b[1] == "boy" else "M")
			for i in 4:
				var t := 0.37 + i * 1.47
				if what == "walk": CR.walk_pose(p, t * 2.0, 1.0, t)
				elif what.begins_with("bear:"):
					CR.walk_pose(p, t * 2.0, 1.0, t)
					TP.bear(p, what.substr(5), t)
				elif what.begins_with("sit:"): TP.seated(p, what.substr(4), t)
				else: TP.act(p, what, t)
				TP.put_away(p)
				CR.cloth_update(p)
				var d: Array = inside(p)
				if d[0] > deep:
					deep = d[0]
					on = "%s %s %s t=%.2f" % [w, String(p.look.wear[d[1]].id) if p.look.wear.has(d[1]) else d[1], d[2], t]
				if HELD.has(what):
					for s: String in HELD[what]:
						var fore: Transform3D = (p.node as Node3D).global_transform.affine_inverse() * (p.parts["Fore" + s] as Node3D).global_transform
						var palm: Vector3 = fore * Vector3(0, -float(p.fore) * 0.86, 0)
						var best := INF
						for n: Node3D in (p.in_hand.values() as Array).filter(func(q: Node3D) -> bool: return q.visible):
							var x: Transform3D = (p.node as Node3D).global_transform.affine_inverse() * n.global_transform
							var f: PackedVector3Array = x * (n as MeshInstance3D).mesh.get_faces()
							for k in range(0, f.size(), 3): best = minf(best, near(palm, f[k], f[k + 1], f[k + 2]))
							if n.name != "rod" and not (n.name == "bucket"): under = minf(under, (x * (n as MeshInstance3D).mesh.get_aabb()).position.y if n.name in ["jar", "washing", "basket"] else lowest(f))
						if best > off:
							off = best
							off_on = "%s %s t=%.2f" % [s, w, t]
			(p.node as Node3D).free()
		var wrong := deep > DEEP or off > OFF or under < -0.02
		if wrong: bad += 1
		print("%s %-13s in %3.0f mm (%s)   off %3.0f mm (%s)   under %3.0f mm" % ["FAIL" if wrong else "ok  ", what, deep * 1000, on, off * 1000, off_on, -under * 1000])
	print("ACTS TEST: %s" % ("ALL OK" if bad == 0 else "%d FAILED" % bad))
	quit(bad)

static func lowest(f: PackedVector3Array) -> float:
	var y := INF
	for v in f: y = minf(y, v.y)
	return y

static func near(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var n := (b - a).cross(c - a)
	if n.length_squared() > 1e-14:
		var q := p - n * ((p - a).dot(n) / n.length_squared())
		if (b - a).cross(q - a).dot(n) >= 0 and (c - b).cross(q - b).dot(n) >= 0 and (a - c).cross(q - c).dot(n) >= 0: return p.distance_to(q)
	return minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)), minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p, b, c)), p.distance_to(Geometry3D.get_closest_point_to_segment(p, c, a))))


## How deep any point of an arm (from the middle of the upper arm on) is under the outside of what is on his trunk, his thighs and his head: [m, what, where along the arm].
static func inside(m: Dictionary) -> Array:
	var CR = load("res://scripts/character_rig.gd")
	var PE = load("res://scripts/people.gd")
	var h: Dictionary = PE.kind(m.look.kind).head
	var x: Array[Transform3D] = []
	var at: Array[Transform3D] = []
	for i in CR.PARTS.size():
		var n: Node = m.parts[CR.PARTS[i]]
		var t := Transform3D()
		while n != m.node:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		at.append(t)
		x.append(t * PE.bind_pose(h, CR.PARTS[i]).affine_inverse())
	for i in PE.FINE.size(): x.append(x[PE.FINE_PARENT[i]])
	var arm: Array = []
	var cells := {}
	for s: String in m.meshes:
		if s in ["hair", "beard", "head", "neck"] or (s == "over" and m.look.wear.over.id in ["cloak", "mantle", "poncho", "shawl"]): continue
		var r: Array = (m.meshes[s].mesh as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = r[0]
		var nn: PackedVector3Array = r[1]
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
			var n := Vector3.ZERO
			var w := 0.0
			for k in 4:
				var b := B[i * 4 + k]
				var ww := W[i * 4 + k]
				if ww > 0.0:
					q += x[b] * v[i] * ww
					n += x[b].basis * nn[i] * ww
					if b in [3, 4, 5, 6] or (b >= 13 and b < 27) or (b >= 29 and b < 33): w += ww
			if w > 0.97:
				if i % 5 == 0: arm.append(q)
			elif w < 0.05:
				n = n.normalized()
				var from := at[1] * Vector3(0, clampf((at[1].affine_inverse() * q).y, -0.1, 0.45), 0.0)
				if q.y < at[0].origin.y - 0.12 or n.dot((q - from).normalized()) < 0.35 or absf(n.y) > 0.6: continue          # (the inside of a garment)
				var c := Vector3i((q / 0.04).floor())
				if not cells.has(c): cells[c] = []
				cells[c].append([q, n.normalized(), s])
	var worst := 0.0
	var where := ""
	var place := ""
	for q: Vector3 in arm:
		var sd := 0 if q.distance_to(at[5].origin) < q.distance_to(at[6].origin) else 1
		var S: Vector3 = at[3 + sd].origin
		var E: Vector3 = at[5 + sd].origin
		var H: Vector3 = at[5 + sd] * Vector3(0, -m.fore, 0)
		var a := Geometry3D.get_closest_point_to_segment(q, S, E)
		var b := Geometry3D.get_closest_point_to_segment(q, E, H)
		var u := (a - S).length() / (E - S).length() if q.distance_to(a) < q.distance_to(b) else 1.0 + (b - E).length() / (H - E).length()
		if u < 0.5: continue
		var c := Vector3i((q / 0.04).floor())
		var by := INF
		var of: Array = []
		for i in range(-2, 3): for j in range(-2, 3): for k in range(-2, 3):
			for e: Array in cells.get(c + Vector3i(i, j, k), []):
				if q.distance_squared_to(e[0]) < by:
					by = q.distance_squared_to(e[0])
					of = e
		if of.is_empty(): continue
		var dn := (q - (of[0] as Vector3)).dot(of[1])
		if -dn > worst:
			worst = -dn
			where = of[2]
			place = "%.1f %s %s" % [u, "LR"[sd], str(q.snappedf(0.01))]
	return [worst, where, place]
