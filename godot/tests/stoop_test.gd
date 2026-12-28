extends SceneTree
## Stage 2.48: stooping. How high people are at every depth of it (against CharacterRig.LOW), that their feet stay where they are set, and that stoop_for() gets a head under what it is told.
##   godot --headless --path godot -s tests/stoop_test.gd
var bad := 0

func _initialize() -> void: _run.call_deferred()

func ok(what: String, yes: bool, more := "") -> void:
	print("%s  %s  --  %s" % ["ok   " if yes else "FAIL ", what, more])
	if not yes: bad += 1

## The highest of him: his crown (a ball about his head), or the back of his neck.
static func top(m: Dictionary) -> float:
	var h: Transform3D = (m.parts.Hips as Node3D).transform * (m.parts.Torso as Node3D).transform
	var neck := h * (m.parts.Head as Node3D).position
	var up: float = float(m.look.tall) / float(m.scale) - m.neck0
	h = h * (m.parts.Head as Node3D).transform
	var r := up * 0.5
	return maxf((h * Vector3(0, r, 0)).y + r, neck.y + 0.05) * float(m.scale)

func _run() -> void:
	await process_frame
	var CR = load("res://scripts/character_rig.gd")
	var CL = load("res://scripts/clothing.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var worst := 0.0
	var slide := 0.0
	var over := 0.0
	for who: String in ["man", "man", "man", "woman", "woman", "boy", "girl"]:
		var m: Dictionary = CR.spawn(CL.look("iberia", who, "", rng))
		root.add_child(m.node)
		CR.walk_pose(m, 0.0, 0.0, 0.0)
		m["neck0"] = ((m.parts.Hips as Node3D).transform * (m.parts.Torso as Node3D).transform * (m.parts.Head as Node3D).position).y
		m.neck0 = ((m.rest.Hips as Vector3) + (m.parts.Torso as Node3D).position + (m.parts.Head as Node3D).position).y
		var line := ""
		for k in 9:
			m["stoop"] = k / 8.0
			var hi := 0.0
			for i in 24:
				CR.steps(m, 0.0, 1.4)
				CR.walk_pose(m, TAU * i / 24.0, 1.0, 0.0)
				hi = maxf(hi, top(m))
				# the lower of his ankles is on the ground, as high as an ankle is
				var lo := INF
				for s: String in ["L", "R"]:
					var a: Transform3D = (m.parts.Hips as Node3D).transform * (m.parts["Leg" + s] as Node3D).transform * (m.parts["Shin" + s] as Node3D).transform
					lo = minf(lo, (a * (m.rest["Foot" + s] as Vector3)).y - CR._sole(m, (a.basis * (m.parts["Foot" + s] as Node3D).basis).get_euler().x))
				slide = maxf(slide, absf(lo))
			CR.walk_pose(m, 0.0, 0.0, 0.0)
			hi = maxf(hi, top(m))
			var r: float = hi / float(m.look.tall)
			var want := 0.0
			for j in range(1, CR.LOW.size()):
				if m.stoop <= CR.LOW[j][0]:
					want = lerpf(CR.LOW[j - 1][1], CR.LOW[j][1], (m.stoop - CR.LOW[j - 1][0]) / (CR.LOW[j][0] - CR.LOW[j - 1][0]))
					break
			worst = maxf(worst, r - want)
			line += " %.2f" % r
		print("%-6s %.2f m: %s" % [who, m.look.tall, line])
		for c: float in [1.6, 1.45, 1.3, 1.16]:
			m["stoop"] = CR.stoop_for(m, c)
			CR.walk_pose(m, 1.0, 1.0, 0.0)
			over = maxf(over, top(m) - c)
		m.node.queue_free()
	ok("nobody is higher than the table says", worst < 0.012, "%.3f of his height" % worst)
	ok("bent for 1.16 m and more, everyone is under it", over < 0.02, "%.0f mm too high at worst" % (over * 1000.0))
	ok("feet are on the ground", slide < 0.02, "%.0f mm at worst" % (slide * 1000.0))
	print("STOOP TEST ", "PASSED" if bad == 0 else "FAILED")
	quit(bad)
