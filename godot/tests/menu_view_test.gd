extends SceneTree
## Stage 2.83: what is behind the start menu: the barca lies afloat off Lisbon, her captain stands in the bow by himself with the glass in both hands and at his eye, puts it down and takes it up again; and when a game begins
## nothing of it is left behind. Then to sea, back to the menu and to sea again.
##   godot --headless --fixed-fps 30 --path godot -s tests/menu_view_test.gd -- --menuview
var bad := 0


func _initialize() -> void: _run.call_deferred()
func ok(yes: bool, what: String) -> void:
	print("ok    " if yes else "FAIL  ", what)
	if not yes: bad += 1


func _run() -> void:
	await process_frame
	var W = root.get_node("World"); var X = root.get_node("Weather"); var M = root.get_node("Merchants"); var G = root.get_node("Game"); var L = root.get_node("Loading")
	for lap in 3:
		if lap == 0: change_scene_to_file("res://scenes/menu.tscn")
		else: await G.travel("res://scenes/menu.tscn", "Cape & Crown")
		for i in 3: await process_frame
		var v = current_scene._view
		ok(v != null, "the menu has its view")
		if v == null: break
		if lap == 0:
			for s: Array in v.load_steps():
				while true:
					var r = s[2].call()
					if not (r is float) or r >= 1.0: break
					await process_frame
		var deep: float = W.height_at(v.at.x, v.at.y)
		ok(deep < -2.0 and v.towns.is_built("lisbon") and v.towns.built_count() == 1, "she lies in %.0f m of water, and Lisbon stands behind her, and no other town" % -deep)
		var alone := true
		var held := 0.0
		var eye := 0.0
		var downs := 0
		var wet := -INF
		var feet := 0.0
		for i in 30 * 50:
			await process_frame
			var n: Node3D = v.man.node
			for m: Dictionary in v.ship.crew.sailors + [v.ship.crew.captain]:
				if (m.node as Node3D).visible and (m.node as Node3D).global_position.distance_to(n.global_position) < 0.7:
					alone = false
			var g: Transform3D = v.glass.global_transform
			if i > 60:
				for h: Array in [["R", -0.10], ["L", -0.40]]: held = maxf(held, ((v.man.parts["Fore" + h[0]] as Node3D).global_transform * Vector3(0, -float(v.man.fore) * 0.86, 0)).distance_to(g * Vector3(0, 0, h[1])))
				if v._up >= 1.0: eye = maxf(eye, g.origin.distance_to((v.man.parts.Head as Node3D).global_transform * v.EYE))
			if v._up <= 0.0: downs += 1
			wet = maxf(wet, W.wave_height(n.global_position.x, n.global_position.z) - n.global_position.y)
			feet = maxf(feet, n.position.distance_to(v._stand))
		ok(alone and wet < 0.0 and feet < 0.01, "he stands by himself in the bow (moved %.2f m), dry (%.1f m above the sea at least)" % [feet, -wet])
		ok(eye < 0.01 and held < 0.12 and downs > 60, "the glass is at his eye and in his hands (%.2f m at most), and down now and then" % held)
		ok(not root.disable_3d, "and it is to be seen")
		# ---- and away
		G.new_game(); G.arrival = "from_town"
		await G.travel("res://scenes/main.tscn", "")
		for i in 5: await process_frame
		ok(M.cine_focus == Vector2.INF and X.base_override < 0.0 and not root.disable_3d and W.berth_hook.is_valid() and root.find_children("*", "MenuView", true, false).is_empty(), "nothing of it is left at sea")
		ok(current_scene.towns.is_built("lisbon") and current_scene.ship.type_id == "barca", "and the game is as it was: %s at %s" % [current_scene.ship.type_id, G.port_id])
	print("MENU VIEW: ", "ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(0 if bad == 0 else 1)
