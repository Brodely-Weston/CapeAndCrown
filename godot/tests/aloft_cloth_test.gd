extends SceneTree
## Stage 2.36: a topman on the lee shrouds when the ship goes about and the lateen sail comes over to his side. The shrouds are cast off; does he take hold of the canvas,
## stay on it while it swings, fills and shakes, and come down to the deck without ever hanging in the air or jumping? Also: how many ropes the sails have to keep clear of.
##   godot --headless --path godot -s tests/aloft_cloth_test.gd [-- ship ...]      (pictures: SHOTS=1, not headless)
class Hull:
	var type_id := ""
	var tiller: Node3D
	var whipstaff: Node3D
	var beam := 5.0
	var rowing := false
	var stamina := 1.0
	var sail := 3

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var W = root.get_node("World")
	var S = load("res://scripts/ship.gd")
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty(): ids = ["lightCaravel", "caravelaRedonda", "nau", "xebec", "bergantim", "galleon", "carraque"]
	var bad := 0
	seed(5)
	for id: String in ids:
		if not W.ships.has(id): continue
		var model: Node3D = load(S.model_path(id)).instantiate()
		root.add_child(model)
		load("res://scripts/toon_materials.gd").apply(model)
		var h := Hull.new()
		h.type_id = id
		h.beam = float(W.ships[id].beam)
		var crew: Node3D = load("res://scripts/crew.gd").new()
		model.add_child(crew)
		crew.setup(h, {})
		crew.set_manning(1.0)
		var tried := 0
		for w: Dictionary in (crew.aloft._ways if crew.aloft else []):
			if w.swings == null or w.cloth == null or w.ropes == null: continue
			var m: Dictionary = crew.aloft.men.filter(func(e): return e.job == "topman")[0]
			tried += 1
			for high: float in [0.95, 0.5]:
				var piv: Node3D = w.swings
				var sail: MeshInstance3D = w.cloth.node
				var mat: ShaderMaterial = sail.get_active_material(0)
				var lim_n := piv.find_child("BraceLimit_" + w.mast, false, false)
				var lim: float = lim_n.position.x if lim_n else 1.05
				var off_n := piv.find_child("SideOffset_" + w.mast, false, false)
				var ox: float = off_n.position.x if off_n else 0.0
				var side := -float(w.side)                # the sail lies on the other side
				var u := side
				w.ropes.visible = true
				m.way = w
				m.act = "up"
				m.cling = 0.0
				m.goal = lerpf(w.low, float(w.long) - 1.9, high)
				m.s = float(m.goal) - 0.6
				m.yard = false
				var last := Vector3.INF
				var jump := 0.0
				var jumped := ""
				var gap := 0.0
				var loose := 0.0
				var where := ""
				var seen := {}
				var secs := 0.0
				var shot := 0 if w.side > 0.0 else 4
				while secs < 60.0:
					var dt := 0.05
					secs += dt
					if secs > 2.0: u = move_toward(u, float(w.side), dt * 0.9)
					mat.set_shader_parameter("fill", u)
					mat.set_shader_parameter("flutter", 1.0 - absf(u))
					mat.set_shader_parameter("wind", 1.0)
					piv.rotation.y = u * lim * 0.6
					sail.position.x = ox * u
					w.ropes.visible = u * float(w.side) < 0.3
					crew.aloft._topman(m, dt)
					seen[m.act] = true
					var at: Vector3 = m.node.position
					if last.is_finite() and at.distance_to(last) > jump: jump = at.distance_to(last); jumped = "%s %.1f s" % [m.act, secs]
					last = at
					if m.act in ["down", "up", "work"]:            # is what he holds there?
						var g := 9.0
						if w.ropes.visible: g = 0.0
						else:
							var hand: Vector3 = model.to_local((m.parts.HandL as Node3D).global_position) if m.parts.has("HandL") else at + Vector3(0, 1.4, 0)
							for p: Vector3 in [hand, at + Vector3(0, 0.8, 0)]:
								var c: Array = w.cloth.at(p, model, Vector3(w.side, 0, 0))
								if not c.is_empty() and (c[0] as Vector3).distance_to(p) < 1.2: g = minf(g, absf((p - (c[0] as Vector3)).dot(c[1])))      # (at right angles to the canvas, which stands steep by the yard)
						loose = loose + dt if float(m.cling) >= 1.0 and g > 0.5 else 0.0      # (over the slanting yard for a moment, where his hands are on the spar itself)
						if loose > gap: gap = loose; where = "%.1f s, %.1f m up" % [secs, m.s]
					if OS.has_environment("SHOTS") and high == (0.95 if w.mast == "Mizzen" else 0.5) and secs > [1.5, 4.1, 5.2, 7.5, 99.0][shot]:
						await _shoot("%s_%s_%d" % [id, w.mast, shot], model, m, w)
						shot += 1
					if m.act == "deck": break
				var why := ""
				if m.act != "deck": why += " never down (%s)" % m.act
				if jump > 0.22: why += " jumps %.2f (%s)" % [jump, jumped]
				if gap > 1.1: why += " holds nothing for %.2f s (%s)" % [gap, where]
				if why != "": bad += 1
				print("%-16s %-6s from %3d %%: %4.1f s, %s  jump %.2f loose %.2f s  %s" % [id, w.mast, high * 100, secs, " ".join(seen.keys()), jump, gap, "ok" if why == "" else "BAD" + why])
		if tried == 0: print(id, ": no lateen mast with shrouds to climb")
		model.free()
	print("aloft_cloth_test: ", "ALL OK" if bad == 0 else "%d BAD" % bad)
	quit(bad)

func _shoot(what: String, model: Node3D, m: Dictionary, w: Dictionary) -> void:
	var cam := root.get_node_or_null("Cam") as Camera3D
	if cam == null:
		cam = Camera3D.new(); cam.name = "Cam"; root.add_child(cam); cam.fov = 45
		var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR
		e.environment.background_color = Color(0.55, 0.7, 0.85); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.7, 0.75, 0.8); root.add_child(e)
		var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 60 * float(w.side), 0); root.add_child(l)
	cam.current = true
	var at: Vector3 = m.node.global_position + Vector3(0, 0.9, 0)
	cam.global_position = at + Vector3(float(w.side) * 4.2, 1.0, 3.6)
	cam.look_at(at)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/lgp/cl_%s.jpg" % what, 0.9)
