extends SceneTree
## Stage 2.80: does any gun go through the ship it stands in? Every ship with places for guns, every kind of gun in every one of them, run out, half in and in: each edge of the gun's own
## model that crosses a face of the ship is counted, by what it crosses. (tests/gunport_test.gd asks the same of a few kinds, with a ball for a barrel; this is the drawn gun itself.)
##   godot --headless --path godot -s ../tools/ships/gun_clips.gd -- out.json [ship,ship] [kind,kind]
const LOW := 0.16                      # below this over the deck it stands on the deck

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	for a in ["Merchants", "Economy", "Weather"]: root.get_node(a).process_mode = Node.PROCESS_MODE_DISABLED
	var SG: GDScript = load("res://scripts/ship_guns.gd")
	var GU: GDScript = load("res://scripts/guns.gd")
	var SF: GDScript = load("res://scripts/ship_fittings.gd")
	var W: Node = root.get_node("World")
	var A := OS.get_cmdline_user_args()
	var ids: Array = A[1].split(",") if A.size() > 1 and A[1] != "" else W.ships.keys()
	var kinds: Array = A[2].split(",") if A.size() > 2 else GU.data().guns.keys()
	var out := {}
	var edges := {}
	for kind: String in kinds:
		var G: Dictionary = SG._gun(kind)
		if G.is_empty(): continue
		var seen := {}
		var list: Array = []
		var f: PackedVector3Array = (G.mesh as Mesh).get_faces()
		for i in range(0, f.size(), 3):
			for k in 3:
				var p: Vector3 = f[i + k]; var q: Vector3 = f[i + (k + 1) % 3]
				if minf(p.z, q.z) > 0.5 or not G.swivel and maxf(p.y, q.y) < LOW: continue
				var a := Vector3i(p * 2000.0); var b := Vector3i(q * 2000.0)
				var key := [a, b] if a < b else [b, a]
				if seen.has(key) or a == b: continue
				seen[key] = true
				list.append([p, q, minf(p.y, q.y) > (G.muzzle as Vector3).y - 0.02 or (p.z + q.z) * 0.5 < -0.12])
		edges[kind] = list
	for id: String in ids:
		var file := "res://assets/models/%s.glb" % W.ships[id].get("model", "caravel")
		var model: Node3D = load(file).instantiate()
		root.add_child(model)
		var mounts: Array = model.find_children("GunMount_*", "Node3D", true, false)
		if mounts.is_empty():
			model.free()
			continue
		var body := StaticBody3D.new()
		root.add_child(body)
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name)
			if nm.begins_with("Broken") or nm.begins_with("GunPort") or "Sail" in nm or "Far" in nm or mi.mesh == null: continue
			var c := CollisionShape3D.new()
			var sh := ConcavePolygonShape3D.new()
			var faces := PackedVector3Array()
			for v in mi.mesh.get_faces(): faces.append(mi.global_transform * v)
			if faces.is_empty(): continue
			sh.set_faces(faces)
			sh.backface_collision = true
			c.shape = sh
			c.name = nm
			body.add_child(c)
		await physics_frame
		await physics_frame
		var sp := root.get_world_3d().direct_space_state
		var rep := {}
		var total := 0
		for kind: String in edges:
			if GU.unfit(id, kind) != "": continue          # (she can't bear it, or it is of another day)
			var G: Dictionary = SG._gun(kind)
			var fit: Dictionary = SF.shape(id, {})
			var runs := {}
			if not G.swivel and fit.cannon.size():          # (how far each can run back where she stands, as the game has it)
				for i in fit.cannon.size(): fit.cannon[i] = GU.set_id(kind, int(ceil(mounts.size() / float(fit.cannon.size()) / 2.0)) * 2)
				var all: Node = SG.arm(model, fit)
				for g: Dictionary in all._guns: runs["%.2v" % (g.rest as Transform3D).origin] = float(g.run)
			for m: Node3D in mounts:
				var at: Node3D = m
				if G.swivel:
					at = m.find_child("Rail_*", false, false)
					if at == null: continue
				var run := 0.0 if G.swivel else float(runs.get("%.2v" % m.global_position, 0.3))
				var hit := {}
				for k in (1 if G.swivel else 4):
					var x: Transform3D = at.global_transform * Transform3D(Basis(), Vector3(0, 0, run * k / 3.0))
					for e: Array in edges[kind]:
						var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(x * (e[0] as Vector3), x * (e[1] as Vector3)))
						if r.is_empty(): continue
						var what: String = (body.shape_owner_get_owner(body.shape_find_owner(r.shape)) as Node).name
						what = what.get_slice("_", 0) + (" barrel" if e[2] else " bed")
						var l: Vector3 = x.affine_inverse() * (r.position as Vector3)
						var h: Array = hit.get_or_add(what, [0, k, 9.0, -9.0, 9.0, -9.0, 9.0, -9.0])
						h[0] += 1
						for j in 3:
							h[2 + j * 2] = snappedf(minf(h[2 + j * 2], l[j]), 0.001)
							h[3 + j * 2] = snappedf(maxf(h[3 + j * 2], l[j]), 0.001)
				if not hit.is_empty():
					rep.get_or_add(kind, {})[String(m.name).trim_prefix("GunMount_")] = hit
					total += 1
		out[id] = {"mounts": mounts.size(), "clips": rep}
		print("GC %-18s %3d places, %4d clips  %s" % [id, mounts.size(), total, rep.keys().map(func(k: String) -> String: return "%s %d" % [k, rep[k].size()])])
		body.free()
		model.free()
	FileAccess.open(A[0], FileAccess.WRITE).store_string(JSON.stringify(out))
	print("GC DONE")
	quit()
