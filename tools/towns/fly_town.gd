extends SceneTree
## Stage 2.49: a flight over a town one walks in, to see gaps and seams with one's own eyes: from straight above, from four sides, along the quay and low over its streets. (Needs a screen; xvfb-run will do.)
##   godot --path godot -s ../tools/towns/fly_town.gd -- OUTDIR <port>... [--only=top,sides,quay,low] [--at=t,u,height,distance,turn]      -> OUTDIR/<port>_<view>.jpg
func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	await process_frame
	var G = root.get_node("Game")
	var a := Array(OS.get_cmdline_user_args())
	var only := "top,sides,quay,low"
	var ats: Array = []
	var fast := a.has("--fast")
	a.erase("--fast")
	for x: String in a.duplicate():
		if x.begins_with("--only="): only = x.substr(7); a.erase(x)
		if x.begins_with("--at="): ats.append(x.substr(5).split_floats(",")); only = ""; a.erase(x)
	DirAccess.make_dir_recursive_absolute(a[0])
	for pid: String in a.slice(1):
		G.arrival = "in_town"; G.port_id = pid; G.minutes = 660.0; G.time_scale = 0.0
		root.disable_3d = true                                # (nothing is drawn while the town is built)
		change_scene_to_file("res://scenes/town.tscn")
		await process_frame
		await process_frame
		var s: Node = current_scene
		while not s.ready_to_play: await process_frame
		for q in root.find_children("*", "CanvasLayer", true, false): q.visible = false
		root.get_node("World")._fine = PackedByteArray()                # (three gigabytes the pictures have no need of)
		root.disable_3d = false
		print("BUILT ", pid, " ", Time.get_ticks_msec() / 1000)
		if fast:                            # (without shadows: three times as fast without a graphics card)
			for q in root.find_children("*", "Light3D", true, false): q.shadow_enabled = false
		var cam := Camera3D.new()
		s.add_child(cam)
		cam.far = 2500.0
		s.cam_rig.set_process(false)
		s.player.visible = false
		s.player.set_physics_process(false)
		var plan = s.town.plan
		var lay = plan.layout
		var shot := func(name: String, from: Vector3, to: Vector3, up := Vector3.UP) -> void:
			s.player.global_position = to
			cam.current = true
			cam.global_position = from
			cam.look_at(to, up)
			for i in (2 if fast else 4): await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [a[0], pid, name], 0.88)
		var p3 := func(q: Vector2, h: float) -> Vector3: return Vector3(q.x, maxf(plan.height(q), 0.0) + h, q.y)
		var r := Rect2(lay.tu(plan.buildings[0].c), Vector2.ZERO)
		for b in plan.buildings: r = r.expand(lay.tu(b.c))
		var c: Vector2 = lay.at(r.get_center().x, r.get_center().y)
		var up := Vector3(-lay.out.x, 0, -lay.out.y)
		cam.fov = 50.0
		if only.contains("top"):
			var n := Vector2i(maxi(1, ceili(r.size.x / 130.0)), maxi(1, ceili((r.size.y + 24.0) / 75.0)))
			for j in n.y:
				for i in n.x:
					var q: Vector2 = lay.at(r.position.x + (i + 0.5) * r.size.x / n.x, r.position.y - 14.0 + (j + 0.5) * (r.size.y + 24.0) / n.y)
					await shot.call("top_%d%d" % [j, i], Vector3(q.x, plan.height(q) + 100.0, q.y), p3.call(q, 0.0), up)
		if only.contains("sides"):
			var R := maxf(r.size.x, r.size.y) * 0.5 + 40.0
			for k in 4:
				var d := Vector2.from_angle(lay.out.angle() + k * PI / 2)
				await shot.call("side_%d" % k, p3.call(c, R * 0.62) + Vector3(d.x, 0, d.y) * R * 0.95, p3.call(c, 0.0))
		cam.fov = 65.0
		if only.contains("quay"):
			var L: float = 0.5 * absf(plan.quay[-1][2] - plan.quay[0][2]) if plan.quay.size() else 40.0
			for k in [-1, 0, 1]:
				var t: float = k * L * 0.62
				await shot.call("quay_%d" % (k + 1), p3.call(lay.at(t, -24.0), 13.0), p3.call(lay.at(t, 14.0), 0.0))
			await shot.call("quay_3", p3.call(lay.at(-L - 6.0, 2.0), 7.0), p3.call(lay.at(0.0, 8.0), 0.0))
		if only.contains("low"):
			var st: Array = lay.streets.filter(func(q): return q.pts.size() > 1 and not q.get("way_in", false))
			for k in mini(6, st.size()):
				var q = st[k * st.size() / mini(6, st.size())]
				var e: Vector2 = q.pts[0]
				var f: Vector2 = q.pts[-1]
				await shot.call("low_%d" % k, p3.call(e, 5.0) - Vector3((f - e).normalized().x, 0, (f - e).normalized().y) * 6.0, p3.call(e.move_toward(f, 22.0), 0.5))
		for k in ats.size():
			var v: PackedFloat64Array = ats[k]
			var q: Vector2 = lay.at(v[0], v[1])
			var d := Vector2.from_angle(lay.out.angle() + deg_to_rad(v[4]))
			await shot.call("at_%d" % k, p3.call(q, v[2]) + Vector3(d.x, 0, d.y) * v[3], p3.call(q, 0.5))
		print("FLOWN ", pid)
	quit()
