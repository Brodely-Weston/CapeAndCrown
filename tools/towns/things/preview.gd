extends SceneTree
## Stage 2.33: pictures of the small things, to look them over, in the game's own materials.
##   godot --path godot --rendering-driver opengl3 -s ../tools/towns/things/preview.gd -- OUTDIR WIDTH file[:part of a name|inside|outside]...
func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var T = load("res://scripts/toon_materials.gd")
	var a := OS.get_cmdline_user_args()
	var W := int(a[1])
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.60, 0.52)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.80, 0.86, 1.0)
	env.environment.ambient_light_energy = 0.38
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 32, 0)
	sun.light_energy = 0.55
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 400.0
	root.add_child(cam)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	(floor_.mesh as PlaneMesh).size = Vector2(400, 400)
	floor_.material_override = T.make(Color(0.60, 0.64, 0.52))
	root.add_child(floor_)
	for what in a.slice(2):
		var file := what.get_slice(":", 0)
		var only := what.get_slice(":", 1) if ":" in what else ""
		var holder := Node3D.new()
		root.add_child(holder)
		var all: Node = load("res://assets/towns/things/%s.glb" % file).instantiate()
		var L: Array = []
		for q in all.find_children("*", "MeshInstance3D", true, false):
			if only == "" or only == String(q.get_parent().name).to_lower() or only in String(q.name): L.append(q)
		L.sort_custom(func(p, q) -> bool: return p.mesh.get_aabb().size.z + p.mesh.get_aabb().size.y * 0.7 < q.mesh.get_aabb().size.z + q.mesh.get_aabb().size.y * 0.7)
		var area := 0.0
		for q in L: area += (q.mesh.get_aabb().size.x + 0.5) * (q.mesh.get_aabb().size.z + q.mesh.get_aabb().size.y * 0.72 + 0.6)
		var wide := sqrt(area * 1.55)
		var x := 0.0
		var z := 0.0
		var rows: Array = [[]]
		for q in L:
			var b: AABB = q.mesh.get_aabb()
			if x > 0.0 and x + b.size.x > wide:
				rows.append([])
				x = 0.0
			rows[-1].append([q, x])
			x += b.size.x + 0.5
		for r in rows:
			var deep := 0.0
			var tall := 0.0
			for e in r:
				deep = maxf(deep, e[0].mesh.get_aabb().size.z)
				tall = maxf(tall, e[0].mesh.get_aabb().end.y)
			z += tall * 0.72 + 0.1
			for e in r:
				var b: AABB = e[0].mesh.get_aabb()
				var m := MeshInstance3D.new()
				m.mesh = e[0].mesh.duplicate()
				for i in m.mesh.get_surface_count(): m.mesh.surface_set_material(i, T.convert_material(m.mesh.surface_get_material(i)))
				m.position = Vector3(e[1] - b.position.x, 0.0, z + (deep - b.size.z) - b.position.z)
				holder.add_child(m)
				var l := Label3D.new()
				l.text = String(e[0].name)
				l.pixel_size = wide / W * 1.0
				l.font_size = 15
				l.outline_size = 5
				l.modulate = Color(1, 1, 1)
				l.outline_modulate = Color(0, 0, 0)
				l.rotation_degrees = Vector3(-54, 0, 0)
				l.position = Vector3(e[1] + b.size.x * 0.5, 0.06, z + deep + 0.22)
				holder.add_child(l)
			z += deep + 0.5
		var pitch := deg_to_rad(54.0)
		var high := z * sin(pitch) + 1.2
		var H := int(W * high / (wide + 0.6))
		root.size = Vector2i(W, H)
		cam.size = high
		cam.position = Vector3(wide * 0.5 - 0.1, 0, z * 0.5) + Vector3(0, sin(pitch), cos(pitch)) * 100.0
		cam.look_at(Vector3(wide * 0.5 - 0.1, 0, z * 0.5))
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [a[0], what.replace(":", "_")], 0.9)
		print("%s %dx%d" % [what, W, H])
		holder.queue_free()
	quit()
