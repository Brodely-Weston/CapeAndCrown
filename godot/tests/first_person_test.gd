extends SceneTree
## Stage 2.38: a walkable town through the captain's own eyes: he isn't seen, but his shadow is; indoors nothing of the house is cut away, and it is again when one looks at him from outside;
## his eyes stay at the height of his head up the stairs, and he goes the way he looks.
##   godot --headless --fixed-fps 30 --path godot -s tests/first_person_test.gd      (PORT=lagos)
var bad := 0
func _initialize() -> void: _run.call_deferred()
func _say(ok: bool, what: String) -> void:
	print(("ok    " if ok else "WRONG ") + what)
	if not ok: bad += 1
func _run() -> void:
	await process_frame
	var G: Node = root.get_node("Game")
	G.new_game()
	G.port_id = OS.get_environment("PORT") if OS.has_environment("PORT") else "lisbon"
	G.arrival = "in_town"
	change_scene_to_file("res://scenes/town.tscn")
	await process_frame
	await process_frame
	var s: Node = current_scene
	while not s.ready_to_play: await process_frame
	var pl: Node3D = s.player
	var rig: Node3D = s.cam_rig
	var solid := func(b: Dictionary) -> bool: return ([b.roof] + b.levels).all(func(e): return e == null or e.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	var seen := func() -> bool: return pl.rig.node.find_children("*", "GeometryInstance3D", true, false).all(func(g): return g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	var v := InputEventKey.new()
	v.physical_keycode = KEY_V
	v.pressed = true
	Input.parse_input_event(v)
	for i in 5: await process_frame
	_say(rig.first_person and not seen.call(), "V: his own eyes, and his head is only a shadow")
	_say(pl.rig.meshes.skin.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and pl.rig.meshes.skin.is_visible_in_tree() and pl.rig.mat.get_shader_parameter("no_head") == 1.0, "the rest of him is there to be looked down at (Stage 2.84)")
	_say(absf(rig.cam.global_position.y - pl.global_position.y - 1.56) < 0.12 and rig.cam.fov > 60.0, "at the height of his head (%.2f m)" % (rig.cam.global_position.y - pl.global_position.y))
	var from := pl.global_position
	rig.yaw = pl.facing()
	var look: Vector3 = -rig.cam.global_basis.z
	pl.auto_move = Vector2(0, -1)
	for i in 30: await process_frame
	pl.auto_move = Vector2.ZERO
	var went := pl.global_position - from
	_say(went.length() < 0.3 or went.normalized().dot(Vector3(-sin(rig.yaw), 0, -cos(rig.yaw))) > 0.7, "he goes the way he looks (%.1f m)" % went.length())
	for key: String in ["Tavern", "Captain", "Church"]:
		for b: Dictionary in s.town.plan.buildings:
			if b.key != key: continue
			pl.global_position = b.at * Vector3(0, float(b.meta.levels[0]) + 0.15, -1.0 if b.meta.type != "church" else 6.0)
			for i in 8: await process_frame
			if s._room.is_empty(): print("      (not in the %s?)" % key)
			_say(solid.call(b), "%s: roof and ceilings over him" % key)
			rig.set_first_person(false)
			for i in 4: await process_frame
			_say(not solid.call(b) and seen.call(), "%s: cut away, and he is seen, from outside" % key)
			rig.set_first_person(true)
			for i in 4: await process_frame
			_say(solid.call(b), "%s: whole again" % key)
	pl.global_position = from + Vector3(0, 0.2, 0)
	for i in 8: await process_frame
	_say(s.town.plan.buildings.all(func(b): return solid.call(b)), "no house is left without its roof")
	rig.set_first_person(false)
	print("FIRST PERSON TEST %s" % ("ALL OK" if bad == 0 else "%d WRONG" % bad))
	quit(bad)
