extends SceneTree
# the pictures of people for the encyclopedia: people_<nation>, dress_<region>, crew_<kind>
var OUT := "res://../tools/encyclopedia/new/"
func _initialize() -> void: _r.call_deferred()
var CV; var CL; var CR; var PE; var RE; var PO
func world(px: Vector2i) -> SubViewport:
	var v: SubViewport = CV._world(17.0, Vector3.ZERO); v.size = px; root.add_child(v); return v
func take(v: SubViewport, n: String, px: Vector2i) -> void:
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var im: Image = v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(px.x, px.y, Image.INTERPOLATE_LANCZOS); im.save_webp(OUT + n + ".webp", true, 0.86)
	v.queue_free(); await process_frame
func fig(look: Dictionary, x: float, yaw: float, rng: RandomNumberGenerator, mood: String, v: SubViewport) -> Dictionary:
	var m: Dictionary = CR.spawn(look); CR.randomize_face(m, rng, mood); m.node.position.x = x; m.node.rotation.y = yaw
	CR.stand_pose(m, 0.0, Vector3(0.05, 0, 0.1), Vector3(0.05, 0, -0.1), 0.2, 0.2, Vector3.ZERO, Vector3(0, -yaw * .4, 0)); m.blink_t = 9.0; CR.face_update(m, 0.0, 0.0, mood); CR.cloth_update(m); v.add_child(m.node); return m
func _r() -> void:
	await process_frame
	CV = load("res://scripts/captain_view.gd"); CL = load("res://scripts/clothing.gd"); CR = load("res://scripts/character_rig.gd"); RE = load("res://scripts/regions.gd"); PO = load("res://scripts/portraits.gd")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var only := OS.get_environment("ONLY")
	for r: String in RE.NATIONS:
		if only == "" or only == "dress":
			var rng := RandomNumberGenerator.new(); rng.seed = hash("dress " + r)
			var v := world(Vector2i(640, 640)); var cam: Camera3D = v.get_node("Cam"); cam.fov = 24.0
			cam.position = Vector3(0, 0.95, -4.9); cam.rotation = Vector3(0, PI, 0)
			fig(CL.look(r, "man", "rich", rng), 0.68, -0.25, rng, "calm", v); fig(CL.look(r, "woman", "", rng), 0.0, 0.0, rng, "calm", v); fig(CL.look(r, "man", "", rng), -0.68, 0.25, rng, "calm", v)
			await take(v, "dress_" + r, Vector2i(320, 320))
		if only != "" and only != "people": continue
		for n: String in RE.NATIONS[r]:
			var rng := RandomNumberGenerator.new(); rng.seed = hash("people " + n)
			var v := world(Vector2i(640, 640)); var cam: Camera3D = v.get_node("Cam"); cam.fov = 17.0
			var a := fig(CL.look(r, "man", "rich" if rng.randf() < 0.5 else "", rng), 0.24, -0.38, rng, "calm", v)
			var b := fig(CL.look(r, "woman", "", rng), -0.24, 0.38, rng, "happy" if rng.randf() < 0.2 else "calm", v)
			cam.position = Vector3(0, 1.40, -3.0); cam.rotation = Vector3(0, PI, 0)
			var re := RegEx.create_from_string("\\W")
			await take(v, "people_" + re.sub(n.to_lower(), "_", true), Vector2i(320, 320))
	if only == "" or only == "crew":
		for k: String in ["novice", "experienced", "veteran", "corsair", "slave", "captain"]:
			var rng := RandomNumberGenerator.new(); rng.seed = hash("crew " + k)
			var L: Dictionary
			match k:
				"captain": L = CL.look_of_captain(); rng.seed = 1502
				"corsair": L = CL.look("maghreb", "man", "corsair_captain", rng)
				"slave": L = CL.look("guinea", "man", "", rng)
				"veteran": L = CL.look("iberia", "man", "sailor", rng, {"hair_col": Color("a8a4a0"), "old": true, "beard": "full_beard"})
				"novice": L = CL.look("iberia", "man", "sailor", rng, {"beard": "", "fat": -0.4, "fit": 0.2})
				_: L = CL.look("iberia", "man", "sailor", rng)
			var v := world(Vector2i(640, 640))
			var m := fig(L, 0.0, -0.3, rng, "sad" if k == "slave" else ("stern" if k == "corsair" else "calm"), v)
			PO.frame(v.get_node("Cam"), m); v.get_node("Cam").position.z *= 1.45; v.get_node("Cam").position.y -= 0.12
			await take(v, "crew_" + k, Vector2i(320, 320))
	print("PEOPLE DONE"); quit()
