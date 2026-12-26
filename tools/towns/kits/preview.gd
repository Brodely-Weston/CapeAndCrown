extends SceneTree
## Stage 2.32: pictures of the culture kits, to look them over: every building of a culture (or of one type), in rows.
##   godot --path godot --rendering-driver opengl3 -s ../tools/towns/kits/preview.gd -- OUTDIR WIDTH culture[:type or name part]...
func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var W := int(a[1])
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.72, 0.80, 0.88)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.80, 0.86, 1.0)
	env.environment.ambient_light_energy = 0.42
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 38, 0)
	sun.light_energy = 0.72
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 400.0
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 1500.0
	root.add_child(cam)
	for what in a.slice(2):
		var key := what.get_slice(":", 0)
		var only := what.get_slice(":", 1) if ":" in what else ""
		var holder := Node3D.new()
		root.add_child(holder)
		var f := FileAccess.open("res://data/town_kits/%s.json" % key, FileAccess.READ)
		var kit: Dictionary = JSON.parse_string(f.get_as_text())
		var types := {}
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(kit.model), st) == OK:
			var all := doc.generate_scene(st)
			_mips(all)
			for g: String in kit.types: types[g] = all.get_node(g.capitalize())
		var sum := 0.0
		for n: String in kit.buildings:
			var m: Dictionary = kit.buildings[n]
			if only == "" or only == m.group or only.to_lower() in n.to_lower(): sum += (float(m.size[0]) + 3.0) * (float(m.size[1]) + float(m.ridge) * 0.62 + 5.0)
		var row_w := sqrt(sum * 1.5)
		var pts: Array = []
		var x := 0.0
		var z := 0.0
		var deep := 0.0
		var wide := 0.0
		var tall := 0.0
		var names: Array = kit.buildings.keys()
		names.sort_custom(func(p: String, q: String) -> bool: return float(kit.buildings[p].size[1]) + float(kit.buildings[p].ridge) < float(kit.buildings[q].size[1]) + float(kit.buildings[q].ridge))
		var row: Array = []
		var rows: Array = [row]
		for n: String in names:
			var m: Dictionary = kit.buildings[n]
			if only != "" and only != m.group and not only.to_lower() in n.to_lower(): continue
			if x + float(m.size[0]) > row_w and not row.is_empty(): row = []; rows.append(row); x = 0.0
			row.append(n)
			x += float(m.size[0]) + 3.0
		for r: Array in rows:
			var d := 0.0
			var h := 0.0
			for n: String in r: d = maxf(d, kit.buildings[n].size[1]); h = maxf(h, kit.buildings[n].ridge)
			z -= d * 0.5 + 1.0
			x = 0.0
			for n: String in r:
				var m: Dictionary = kit.buildings[n]
				x += float(m.size[0]) * 0.5
				for part in ["_L0", "_L1", "_L2", "_L3", "_L4", "_L5", "_Roof", "_Door"]:
					var mi := types[m.group].find_child(n + part, true, false) as MeshInstance3D
					if mi == null: continue
					var c := mi.duplicate() as MeshInstance3D
					holder.add_child(c)
					c.position = mi.position + Vector3(x, 0, z + d * 0.5 - float(m.size[1]) * 0.5)
				for i in 8: pts.append(Vector3(x, 0, z + d * 0.5 - float(m.size[1]) * 0.5) + Vector3(m.size[0], m.ridge, m.size[1]) * Vector3((i & 1) - 0.5, (i >> 1) & 1, ((i >> 2) & 1) - 0.5))
				var l := Label3D.new()
				l.text = n.get_slice("_", 1) + ("_" + n.get_slice("_", 2) if n.get_slice_count("_") > 2 else "")
				l.pixel_size = 0.022
				l.font_size = 48
				l.modulate = Color(0.05, 0.05, 0.05)
				l.outline_size = 14
				l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				l.no_depth_test = true
				l.position = Vector3(x, 0.0, z + d * 0.5 + 1.6)
				holder.add_child(l)
				x += float(m.size[0]) * 0.5 + 3.0
			wide = maxf(wide, x)
			tall = h
			z -= d * 0.5 + 3.0 + h * 0.62
		var g := MeshInstance3D.new()
		g.mesh = PlaneMesh.new()
		g.mesh.size = Vector2(900, 900)
		g.material_override = StandardMaterial3D.new()
		g.material_override.albedo_color = Color(0.56, 0.58, 0.44)
		g.position = Vector3(0, -0.02, 0)
		holder.add_child(g)
		var tilt := deg_to_rad(32.0)
		cam.rotation = Vector3(-tilt, deg_to_rad(-20.0), 0)
		# fit it
		var bs := cam.basis.inverse()
		var lo := Vector2(INF, INF)
		var hi := -lo
		for q: Vector3 in pts:
			var p := bs * q
			lo = lo.min(Vector2(p.x, p.y))
			hi = hi.max(Vector2(p.x, p.y))
		var sz := hi - lo + Vector2(2, 2)
		var H := int(W * sz.y / sz.x)
		root.size = Vector2i(W, H)
		DisplayServer.window_set_size(Vector2i(W, H))
		cam.size = sz.y
		cam.position = cam.basis * Vector3((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5, 500.0)
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(a[0] + "/" + what.replace(":", "_") + ".jpg", 0.9)
		print(what, " ", W, "x", H)
		holder.free()
		for t in types.values(): t.free()
	quit()


## (loaded without the importer, the pictures have no smaller copies of themselves to be drawn from afar)
var _done := {}
func _mips(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			for i in c.mesh.get_surface_count():
				var m: StandardMaterial3D = c.mesh.surface_get_material(i)
				if m == null or m.albedo_texture == null: continue
				var k := m.resource_name
				if not _done.has(k):
					var t := []
					for tx: Texture2D in [m.albedo_texture, m.normal_texture]:
						if tx == null: t.append(null); continue
						var im := tx.get_image()
						im.generate_mipmaps()
						t.append(ImageTexture.create_from_image(im))
					_done[k] = t
				m.albedo_texture = _done[k][0]
				if _done[k][1] != null: m.normal_texture = _done[k][1]
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
