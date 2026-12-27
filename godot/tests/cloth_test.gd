extends SceneTree
## Stage 2.43: clothes give, and don't tear: every garment of a man, a woman and a child in the postures that try it most (hauling, climbing, kneeling, seated), and how far the threads of it are
## drawn out; arms stop at what is solid; and who walks against something for three seconds gets round it, or is put down beyond it.
##   godot --headless --path godot -s tests/cloth_test.gd [-- --all]     (--all: what each garment comes to)

var bad := 0


func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


## How the edges of this mesh fare in the posture he is in: [how many are drawn out to more than twice and a half their length and by over three centimetres, of how many, the longest in m].
func drawn(m: Dictionary, mi: MeshInstance3D) -> Array:
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var B: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var X: Array[Transform3D] = []
	for i in mi.skin.get_bind_count(): X.append((m.sk as Skeleton3D).get_bone_global_pose(mi.skin.get_bind_bone(i)) * mi.skin.get_bind_pose(i))
	var q := PackedVector3Array()
	q.resize(v.size())
	for i in v.size():
		var p := Vector3.ZERO
		for k in 4:
			var w := W[i * 4 + k]
			if w > 0.0: p += X[B[i * 4 + k]] * v[i] * w
		q[i] = p
	var n := 0
	var most := 0.0
	for i in range(0, ix.size() - 2, 3):
		for k in 3:
			var e := ix[i + k]
			var f := ix[i + (k + 1) % 3]
			var l0 := v[e].distance_to(v[f])
			var l1 := q[e].distance_to(q[f])
			if l1 > l0 * 2.5 and l1 - l0 > 0.03: n += 1
			most = maxf(most, l1 - l0)
	return [n, ix.size(), most]


func _run() -> void:
	await process_frame
	var CR = load("res://scripts/character_rig.gd")
	var CL = load("res://scripts/clothing.gd")
	var PE = load("res://scripts/people.gd")
	var U = load("res://scripts/unstuck.gd")
	var LI = load("res://scripts/limbs.gd")
	var TP = load("res://scripts/town_poses.gd")
	var all := OS.get_cmdline_user_args().has("--all")
	# ---- cloth
	for who: String in ["man", "woman", "boy"]:
		var kind := "child" if who == "boy" else who
		var worst := []
		var n := 0
		for id: String in PE.kind(kind).head.meshes:
			var e: Dictionary = PE.entry(kind, id)
			if not e.get("slot", "") in ["shirt", "legs", "body", "waist", "over"]: continue
			n += 1
			var L: Dictionary = CL.look("iberia", who, "", RandomNumberGenerator.new(), {"fat": 0.0, "fit": 0.4})
			L.wear = {e.slot: {"id": id, "col": [Color.RED]}}
			var m: Dictionary = CR.spawn(L)
			root.add_child(m.node)
			for pose: String in ["haul", "climb", "kneel", "sit"]:
				match pose:
					"haul": CR.pose(m, Vector3(2.8, 0, 0.12), Vector3(1.3, 0, -0.12), 0.25, -0.15, Vector3(-0.13, 0, 0), Vector3.ZERO, 0.0, -0.25, -0.1, 0.2, 1.3)
					"climb": CR.pose(m, Vector3(2.2, 0, 0.15), Vector3(2.2, 0, -0.15), 1.3, 0.3, Vector3(-0.10, 0, 0), Vector3.ZERO, 0.0, -1.7, -0.5, 0.5, 0.5, false)
					"kneel": CR.kneel_pose(m, 0.5)
					"sit": CR.sit_pose(m, 0.0)
				m.sway = PackedFloat32Array()              # (as it hangs once it is still)
				CR.cloth_update(m)
				var d := drawn(m, m.meshes[e.slot])
				worst.append([float(d[0]) / float(d[1]), id, pose, d[0], d[2]])
			m.node.free()
		worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		if all: for w: Array in worst.slice(0, 24): print("      %-20s %-6s %5d edges (%.2f %%), most %.0f cm" % [w[1], w[2], w[3], w[0] * 100.0, w[4] * 100.0])
		var up := worst.filter(func(w: Array) -> bool: return w[2] == "haul")
		if all: for w: Array in up: if float(w[4]) >= 0.2: print("      long: %s %d edges, %.0f cm" % [w[1], w[3], w[4] * 100.0])
		if all: for w: Array in up.slice(0, 6): print("      up: %-16s %5d edges (%.2f %%), most %.0f cm" % [w[1], w[3], w[0] * 100.0, w[4] * 100.0])
		ok("the %d garments of a %s give with an arm raised" % [n, who], float(up[0][0]) < 0.03 and up.all(func(w: Array) -> bool: return w[1] == "poncho" or float(w[0]) < 0.012 and float(w[4]) < 0.3), "worst: %s, %.2f %% of its edges; then %s, %.2f %%" % [up[0][1], float(up[0][0]) * 100.0, up[1][1], float(up[1][0]) * 100.0])
		ok("... and climbing, kneeling and seated", float(worst[0][0]) < 0.045, "worst: %s, %s: %.2f %%" % [worst[0][1], worst[0][2], float(worst[0][0]) * 100.0])
	# ---- an arm against a wall, and against himself
	var m: Dictionary = CR.spawn(CL.look("iberia", "man", "", RandomNumberGenerator.new(), {"fat": 0.0, "fit": 0.4}))
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(m.node)
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2, 3, 0.2)
	cs.shape = box
	wall.add_child(cs)
	world.add_child(wall)
	wall.position = Vector3(0, 1, -0.42)              # (its near side 32 cm before him)
	for i in 4: await physics_frame
	var tip := func(s: String) -> Vector3: return (m.parts["Fore" + s] as Node3D).global_transform * Vector3(0, -float(m.fore) * 0.86, 0)
	var sp: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	CR.stand_pose(m, 0.0, Vector3(1.4, 0, 0.1), Vector3(1.4, 0, -0.1), 0.1, 0.1)
	var before: float = (tip.call("R") as Vector3).z
	for i in 12:
		CR.stand_pose(m, 0.0, Vector3(1.4, 0, 0.1), Vector3(1.4, 0, -0.1), 0.1, 0.1)
		LI.hold(m, sp, m.node.global_transform)
	ok("a hand held out stops at a wall", before < -0.36 and (tip.call("R") as Vector3).z > -0.36 and (tip.call("L") as Vector3).z > -0.36, "at %.2f m, not %.2f; the wall at -0.32" % [(tip.call("R") as Vector3).z, before])
	CR.stand_pose(m, 0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0)
	TP.hand(m, "R", Vector3(0.0, 1.25, 0.0))
	var inside: Vector3 = tip.call("R")
	LI.own(m)
	var out: Vector3 = tip.call("R")
	ok("and none goes through himself", Vector2(inside.x, inside.z).length() < 0.1 and Vector2(out.x / float(m.girth.x), out.z / float(m.girth.y)).length() > 0.75, "%s, was %s" % [out.snapped(Vector3.ONE * 0.01), inside.snapped(Vector3.ONE * 0.01)])
	world.free()
	# ---- getting free: a wall across his way with an end to it, and a cell with none
	for case: Array in [["a wall he can get round", 0.6], ["a pen he can't get out of", 9.0]]:
		var half: float = case[1]
		var good := func(q: Vector2) -> bool: return absf(q.y) > 0.3 or absf(q.x) > half
		var way := func(_a: Vector2, q: Vector2, _m: Dictionary) -> bool: return good.call(q)
		var p := {"bp": Vector2(0, 1.0), "br": 0.27, "bw": 1.0}
		var goal := Vector2(0, -3)
		U.caught = 0
		U.jumped = 0
		var t := 0.0
		var backed := false
		while t < 60.0 and (p.bp as Vector2).distance_to(goal) > 0.3:
			t += 1.0 / 30.0
			if U.busy(p):
				var s: Dictionary = U.step(p, 1.0 / 30.0, [], way)
				if float(s.went) < 0.0: backed = true
				continue
			var q: Vector2 = (p.bp as Vector2).move_toward(goal, 1.0 / 30.0)            # (as one who only knows straight on)
			if good.call(q): p.bp = q
			if U.watch(p, 1.0 / 30.0) and not U.begin(p, goal):
				p.bp = U.landing(p, [goal], [], good)
				U.reset(p)
		ok("%s: he steps back, turns aside, and gets there" % case[0], backed and (p.bp as Vector2).distance_to(goal) <= 0.3 and (U.jumped == 0 if half < 1.0 else U.jumped == 1 and U.caught == 3), "in %.0f s, caught %d times, put down %d" % [t, U.caught, U.jumped])
	print("CLOTH: %s" % ("ALL OK" if bad == 0 else "%d FAILED" % bad))
	quit(bad)
