extends SceneTree
## Stage 1.92: the pictures of the ships in the port's Ships tab (assets/ships/<id>.webp, and <id>_s.webp, the small one). Made from the models themselves: run it again for a ship
## whose model has been changed, and commit the pictures (needs a screen):
##   godot --path godot -s tests/ship_pictures.gd [-- nau galley ...]
const BIG := Vector2i(576, 360)
const SMALL := Vector2i(160, 100)
const OUT := "res://assets/ships/"

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var W: Node = root.get_node("World")
	var SH = load("res://scripts/ship.gd"); var TM = load("res://scripts/toon_materials.gd"); var RO = load("res://scripts/ship_ropes.gd")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var v := SubViewport.new()
	v.own_world_3d = true
	v.size = BIG * 2
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(v)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.45, 0.64, 0.80)
	sky.sky_horizon_color = Color(0.90, 0.90, 0.82)
	sky.sky_curve = 0.35
	sky.ground_horizon_color = Color(0.62, 0.76, 0.76)
	sky.ground_bottom_color = Color(0.30, 0.52, 0.58)
	sky.sun_angle_max = 0.0
	e.sky = Sky.new()
	e.sky.sky_material = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.86, 0.90, 0.96)
	e.ambient_light_energy = 0.55
	env.environment = e
	v.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -38, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 400.0
	v.add_child(sun)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20000, 20000)
	sea.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.25, 0.42, 0.46)
	sm.roughness = 1.0
	sm.metallic_specular = 0.0
	sea.material_override = sm
	v.add_child(sea)
	var cam := Camera3D.new()
	cam.fov = 13.0
	cam.far = 9000.0
	v.add_child(cam)
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty(): ids = W.ships.keys()
	for id: String in ids:
		var m := (load(SH.model_path(id)) as PackedScene).instantiate() as Node3D
		v.add_child(m)
		TM.apply(m)
		for piv: Node3D in m.find_children("Pivot_*", "", true, false):
			var n := String(piv.name).substr(6)
			var s := piv.find_child("Sail_" + n, false, false) as MeshInstance3D
			if s == null: continue
			var square := n.begins_with("Sq")
			if not n == "SqSprit": piv.rotation.y = -0.22 if square else 0.25
			var mat := s.get_surface_override_material(0)
			if mat:
				mat.set_shader_parameter("billow_axis", Vector3(0, 0, -1) if square else Vector3(1, 0, 0))
				mat.set_shader_parameter("fill", 1.0)
				mat.set_shader_parameter("wind", 0.8)
		var ropes: Node3D = RO.new()
		m.add_child(ropes)
		ropes.setup(m)
		# all of her, from off the bow
		var box := AABB()
		var first := true
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			if not mi.is_visible_in_tree() or mi.mesh == null: continue
			var b := mi.global_transform * mi.get_aabb()
			if String(mi.name).begins_with("Pennant"): continue
			box = b if first else box.merge(b)
			first = false
		var way := Vector3(0.80, 0.14, -0.60).normalized()
		var c := box.get_center()
		c.y = maxf(box.end.y, 1.0) * 0.5
		cam.look_at_from_position(c + way, c, Vector3.UP)
		var right := cam.global_basis.x
		var up := cam.global_basis.y
		var lo := Vector2(INF, INF)
		var hi := -lo
		for i in 8:
			var q := box.position + box.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1)
			q.y = maxf(q.y, -0.2)
			var p := Vector2((q - c).dot(right), (q - c).dot(up))
			lo = lo.min(p)
			hi = hi.max(p)
		c += right * (lo.x + hi.x) * 0.5 + up * ((lo.y + hi.y) * 0.5)
		var tall := maxf((hi.y - lo.y) * 1.06, (hi.x - lo.x) * (1.06 if box.size.x < box.size.z * 0.35 else 0.94) * BIG.y / BIG.x)
		cam.position = c + way * (tall * 0.5 / tan(deg_to_rad(6.5)))
		for k in 3: await process_frame
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var im := v.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(BIG.x, BIG.y, Image.INTERPOLATE_LANCZOS)
		im.save_webp(OUT + id + ".webp", true, 0.88)
		im.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_LANCZOS)
		im.save_webp(OUT + id + "_s.webp", true, 0.90)
		print("%s: %d x %d m" % [id, box.size.z, box.size.y])
		m.queue_free()
		await process_frame
	quit()
