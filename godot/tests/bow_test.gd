extends SceneTree
## Stage 2.84: the waves on her sailing, and the splash as her bow comes down. Each hull sails two minutes into, across and before the seas, in calm and storm.
##   godot --headless --fixed-fps 30 --path . -s tests/bow_test.gd
var bad := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  WRONG: ", what)
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	var W := root.get_node("World")
	W.set_process(false)
	for id: String in ["barca", "caravelaRedonda", "nau", "galley", "rowboat"]:
		var s: Node3D = load("res://scripts/ship.gd").new()
		root.add_child(s)
		s.configure(id)
		s.set_process(false)
		var n := [0]
		var hard := [0.0]
		s.slammed.connect(func(_a: Vector3, h: float) -> void: n[0] += 1; hard[0] += h)
		for storm: float in [0.0, 0.5, 1.0]:
			W.storm = storm
			var line := "%-16s storm %.1f:" % [id, storm]
			var mean := {}
			for way: String in ["into", "across", "before"]:
				s.position = Vector3(-3000, 0, 6000)
				s.speed = 8.0; s.sail = 3; s.sail_set = 1.0; s._shove = 0.0; s.yaw_rate = 0.0; s.helm = 0.0; s.rudder = 0.0; s.rowing = false
				var sw: Vector3 = W.swell_at(-3000, 6000)
				var to := atan2(-sw.x, -sw.y)
				s.heading = to + {"into": PI, "across": PI / 2, "before": 0.0}[way]
				var h0: float = s.heading
				n[0] = 0; hard[0] = 0.0
				var lo := INF; var hi := -INF; var sum := 0.0; var side := 0.0; var yaw := 0.0
				s._wind = Vector2(0, 1)
				for i in 3600:
					W.time += 1.0 / 30.0
					s._swell = W.swell_at(s.position.x, s.position.z)
					s._current = Vector2.ZERO
					s.efficiency = 0.8
					s._move(1.0 / 30.0, Vector2(s.heading, 1.0))
					s._update_pose(1.0 / 30.0)
					yaw = maxf(yaw, absf(angle_difference(h0, s.heading)))
					if i % 15 == 0: s.heading = lerp_angle(s.heading, h0, 0.04)
					if i > 600:
						lo = minf(lo, s.speed); hi = maxf(hi, s.speed); sum += s.speed; side += s._shove
				mean[way] = sum / 3000.0
				line += "  %s %.1f (%.1f-%.1f) side %+.2f yaw %.0f° splashes %d x %.2f" % [way, mean[way], lo, hi, side / 3000.0, rad_to_deg(yaw), n[0], hard[0] / maxf(1, n[0])]
				check(lo > 0.0 or id == "rowboat", "%s stopped by the sea" % id)
				check(yaw < 0.7, "%s thrown about" % id)
			print(line)
			check(mean.before >= mean.into - 0.01, "%s: no slower into the seas" % id)
		s.free()
	print("bow_test: ", "all well" if bad == 0 else "%d wrong" % bad)
	quit(1 if bad else 0)
