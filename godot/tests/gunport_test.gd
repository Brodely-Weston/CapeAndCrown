extends SceneTree
## Stage 2.59: does a gun go through her side as it runs in and out? Every ship with places for guns, armed with this gun in every set: the barrel, and the carriage under it, from run
## out to run in, against her planks, frames and open lids.
##   godot --headless --path godot -s tests/gunport_test.gd [-- type,type [kind]]
func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	for a in ["Merchants", "Economy", "Weather"]: root.get_node(a).process_mode = Node.PROCESS_MODE_DISABLED
	var SG: GDScript = load("res://scripts/ship_guns.gd")
	var GU: GDScript = load("res://scripts/guns.gd")
	var SF: GDScript = load("res://scripts/ship_fittings.gd")
	var W: Node = root.get_node("World")
	var A := OS.get_cmdline_user_args()
	var ids: Array = A[0].split(",") if A.size() else W.ships.keys()
	var bad := 0
	for id: String in ids:
		var model: Node3D = load("res://assets/models/%s.glb" % W.ships[id].get("model", "caravel")).instantiate()
		root.add_child(model)
		if not SG.has_mounts(model):
			model.free()
			continue
		var kinds: Array = [A[1]] if A.size() > 1 else ["falconet", "saker", "culverin", "camelo"]
		for kind: String in kinds:
			if GU.gun(kind).is_empty(): continue
			var f: Dictionary = SF.shape(id, {})
			var n: int = model.find_children("GunMount_*", "", true, false).size()
			var m: int = f.cannon.size()
			if m == 0: continue
			for i in m: f.cannon[i] = GU.set_id(kind, int(ceil(n / float(m) / 2.0)) * 2)
			var G: Node = SG.arm(model, f)
			if G == null or G.count() == 0: continue
			var body := StaticBody3D.new()
			root.add_child(body)
			for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				var nm := String(mi.name)
				if not (nm == "Hull" or nm.begins_with("Whole_") or nm.begins_with("GunOpen") and mi.visible or nm.begins_with("GunPort") and mi.visible): continue
				var c := CollisionShape3D.new()
				var sh := ConcavePolygonShape3D.new()
				var t := mi.global_transform
				var faces := PackedVector3Array()
				for v in mi.mesh.get_faces(): faces.append(t * v)
				sh.set_faces(faces)
				sh.backface_collision = true
				c.shape = sh
				c.name = nm
				body.add_child(c)
			await physics_frame
			await physics_frame
			var sp := root.get_world_3d().direct_space_state
			var said: Array = []
			for g: Dictionary in G._guns:
				if g.swivel: continue
				var z: Vector3 = g.muzzle
				var r := 0.0
				var arr: Array = (g.mesh as Mesh).surface_get_arrays(0)
				for q in (g.mesh as Mesh).get_surface_count():
					for v: Vector3 in (g.mesh as Mesh).surface_get_arrays(q)[Mesh.ARRAY_VERTEX]: if v.z < z.z + 0.2: r = maxf(r, Vector2(v.x - z.x, v.y - z.y).length())
				var worst := ""
				for k in 9:
					var run: float = float(g.run) * k / 8.0
					var at: Transform3D = (g.rest as Transform3D) * Transform3D(Basis(), Vector3(0, 0, run))
					var s := SphereShape3D.new()
					s.radius = r * 0.9
					var p := PhysicsShapeQueryParameters3D.new()
					p.shape = s
					var y: float = z.z
					while y < 0.3:
						p.transform = at * Transform3D(Basis(), Vector3(z.x, z.y, y))
						if sp.intersect_shape(p, 1).size():
							if A.size() > 1: print("GPX ", sp.intersect_shape(p, 3).map(func(e): return (e.collider.shape_owner_get_owner(e.collider.shape_find_owner(e.shape)) as Node).name), " ", g.side, G._guns.find(g), " ", sp.collide_shape(p, 6).map(func(e): return "%.2v" % ((g.rest as Transform3D).affine_inverse() * e)), " sphere ", "%.2v" % ((g.rest as Transform3D).affine_inverse() * p.transform.origin), " r %.2f" % r)
							worst = "barrel run %.2f at %.2f (height %.2f)" % [run, y, z.y]
							break
						y += 0.06
					if worst != "": break
				if worst != "": said.append("%s%d %s" % [g.side, G._guns.find(g), worst] + (" @%.1v" % (g.rest as Transform3D).origin))
			body.free()
			if said.size(): bad += 1
			print("GP  %-18s %-9s %2d guns, %2d through her side  %s" % [id, kind, G.count(), said.size(), said.slice(0, 5)])
		model.free()
	print("GP  ", "ALL CLEAR" if bad == 0 else "%d BAD" % bad)
	quit(0 if bad == 0 else 1)
