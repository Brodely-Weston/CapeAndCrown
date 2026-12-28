extends SceneTree
## Pictures of people, to look them over (Stage 1.83; not part of the game):
##   godot --path godot -s tests/people_sheet.gd -- out.png iberia:woman:rich iberia:man ... [--pose=walk|sit|kneel|crouch|row] [--yaw=0.6] [--face] [--far] [--seed=3]
## or a garment by itself, on a given build:  item:man:0.5:0.3:coat,breeches,shirt

func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var o := {"pose": "stand", "yaw": "-0.5", "seed": "3"}
	var who: Array = []
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"): o[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
		elif out == "": out = a
		else: who.append(a)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.74, 0.78, 0.82)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.86, 0.87, 0.95)
	e.ambient_light_energy = 0.55
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 155, 0)
	sun.light_energy = 0.8
	root.add_child(sun)
	var CR = load("res://scripts/character_rig.gd")
	var CL = load("res://scripts/clothing.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o.seed)
	var per := int(o.get("per", "9"))
	var rows := int(ceil(who.size() / float(per)))
	var gap := (0.32 if o.has("head") else 0.5) if o.has("face") else float(o.get("gap", "1.0"))             # (--face --head: closer still)
	var t0 := Time.get_ticks_usec()
	for i in who.size():
		var p: PackedStringArray = who[i].split(":")
		var L: Dictionary
		if p[0] == "captain": L = CL.look_of_captain()
		elif p[0] == "item":
			L = CL.look("iberia", p[1], "", rng, {"fat": float(p[2]), "fit": float(p[3]), "wear": {}, "tall": 1.7 if p[1] == "man" else 1.6})
			for id in p[4].split(","): L.wear[CL.slot_of(id)] = {"id": id, "col": [Color("8c4a33"), Color("2f3f5e"), Color("d8c48a"), Color("cbab58")]}
		else:                                    # region:who:role:over -- over: hair=bun,beard=goatee,hat=felt_hat,fat=0.8
			var over := {}
			if p.size() > 3:
				for one in p[3].split(","): over[one.get_slice("=", 0)] = float(one.get_slice("=", 1)) if one.get_slice("=", 1).is_valid_float() else one.get_slice("=", 1)
			var hat: String = over.get("hat", "")
			over.erase("hat")
			L = CL.look(p[0], p[1], p[2] if p.size() > 2 else "", rng, over)
			if over.has("hair"): L.wear.erase("head")
			if hat != "": L.wear["head"] = {"id": hat, "col": [Color("8a6a40"), Color("4a3024"), Color("e8e0d0"), Color("caa050")]}
		var m: Dictionary = CR.spawn(L)
		root.add_child(m.node)
		CR.randomize_face(m, rng)
		m.node.position = Vector3(-(i % per) * gap, 0, 0)
		m.node.position.y = -(i / per) * 2.15
		if o.has("face"): m.node.position.y = 1.7 - L.tall - (i / per) * 0.46
		m.node.rotation.y = float(o.yaw)
		if o.has("stoop"): m["stoop"] = (i % per) / maxf(1.0, per - 1.0) if o.stoop == "all" else float(o.stoop)
		if o.has("step"): CR.steps(m, 0.0, 1.5)
		match o.pose:
			"walk": CR.walk_pose(m, float(o.get("step", "1.57")), 1.0, 0.0)
			"sit": CR.sit_pose(m, 0.0)
			"kneel": CR.kneel_pose(m, 0.5)
			"crouch": CR.crouch_pose(m, 0.0)
			_: CR.walk_pose(m, 0.0, 0.0, 0.0)
		CR.cloth_update(m)
		CR.face_update(m, 0.0, 0.0)
		m.face.set_shader_parameter("blink", 0.0)
		if o.has("far"): CR.set_far(m, true)
	print("made %d in %.0f ms" % [who.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = 20
	var W := (mini(per, who.size()) - 1) * gap
	if o.has("face"):
		var mid := 1.60 - (rows - 1) * 0.23 if o.has("head") else 1.54
		var far := maxf((W + gap) * float(root.size.y) / root.size.x, rows * 0.46) / (2.0 * tan(deg_to_rad(10.0)))
		cam.position = Vector3(-W * 0.5, mid, -far)
		cam.look_at(Vector3(-W * 0.5, mid, 0))
	else:
		var dist := maxf((W + 1.0) * float(root.size.y) / root.size.x, rows * 2.15) / (2.0 * tan(deg_to_rad(10.0)))
		cam.position = Vector3(-W * 0.5, 1.2 - (rows - 1) * 1.075, -dist)
		cam.look_at(Vector3(-W * 0.5, 0.90 - (rows - 1) * 1.075, 0))
	for k in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit()
