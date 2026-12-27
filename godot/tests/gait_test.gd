extends SceneTree
## Stage 1.92: feet on the floor. For every way of walking, standing, sitting and working: how far the lowest point of his soles is from the floor through a whole step,
## how far a foot that is down slides, and how deep a foot goes in. With --draw=out.png a strip of pictures of each gait (needs a screen).
##   godot --headless -s tests/gait_test.gd
var bad := 0

func ok(c: bool, what: String) -> void:
	print(("ok    " if c else "FAIL  ") + what)
	if not c: bad += 1

func _initialize() -> void: _run.call_deferred()

## [lowest point, and by foot: its lowest point, where its heel and ball are]
var _pick := {}
func soles(m: Dictionary) -> Array:
	var P = load("res://scripts/people.gd"); var CR = load("res://scripts/character_rig.gd")
	var h: Dictionary = P.kind(m.look.kind).head
	if not _pick.has(m.sk):
		var list := [[], []]
		var s: String = "feet" if m.meshes.has("feet") else "skin"
		var r: Array = (m.meshes[s].mesh as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = r[0]; var B: PackedInt32Array = r[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = r[Mesh.ARRAY_WEIGHTS]
		for i in v.size():
			var foot := -1 if W[i * 4] <= 0.99 else (B[i * 4] - 11 if B[i * 4] in [11, 12] else (B[i * 4] - 27 if B[i * 4] in [27, 28] else -1))      # (Stage 2.38: the toes, as if they didn't bend)
			if v[i].y < 0.03 and foot >= 0: list[foot].append(P.bind_pose(h, P.BONES[11 + foot]).affine_inverse() * v[i])
		_pick[m.sk] = list
	var out := [INF, INF]
	for f in 2:
		var x: Transform3D = m.parts.Hips.transform * m.parts["LegL" if f == 0 else "LegR"].transform * m.parts["ShinL" if f == 0 else "ShinR"].transform * m.parts["FootL" if f == 0 else "FootR"].transform
		for q: Vector3 in _pick[m.sk][f]: out[f] = minf(out[f], (x * q).y)
		out.append(x)
	return out

func _run() -> void:
	await process_frame
	var CR = load("res://scripts/character_rig.gd"); var CL = load("res://scripts/clothing.gd")
	var o := {}
	for a in OS.get_cmdline_user_args(): o[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	var folk: Array = []
	for k in ["man", "woman", "boy", "girl"]:
		var rng := RandomNumberGenerator.new(); rng.seed = 5
		var m: Dictionary = CR.spawn(CL.look("iberia", k, "sailor" if k == "man" else "", rng))
		root.add_child(m.node); m["id"] = 3
		folk.append([k, m])
	var low := INF; var high := -INF; var slide := 0.0; var where := ""; var bob := 0.0; var kink := 0.0
	for g: String in CR.GAITS:
		for f: Array in folk:
			var m: Dictionary = f[1]
			CR.set_gait(m, g)
			for speed: float in [0.4, 1.0, 1.6 * float(m.gait.pace)] + ([3.2, 6.5] if g == "easy" else []):
				var ph := 0.0; var was: Array = []; var gl := INF; var gh := -INF; var sl := 0.0; var hy := []; var deep := INF
				for i in 60: CR.steps(m, 0.0, speed)
				var n := 120
				var d: float = m.cycle / n
				for i in n + 1:
					CR.walk_pose(m, ph, 1.0, 0.0, speed > 3.7)
					var s := soles(m)
					var l: float = minf(s[0], s[1]) * m.scale
					gl = minf(gl, l); gh = maxf(gh, l)
					hy.append(m.parts.Hips.position.y * m.scale)
					if not was.is_empty():
						for k in 2:
							if s[k] < 0.004 and was[k] < 0.004 and fposmod(ph / TAU - 0.25 + 0.5 * k, 1.0) < CR._down(speed) - 0.02:
								# the part that is down: heel, or ball; how far has it moved over the ground
								var foot: Vector3 = m.foot
								var pitch: float = (s[2 + k] as Transform3D).basis.get_euler().x
								var spot := Vector3(0, -foot.x, foot.y if pitch > 0.0 else -foot.z)
								var move: Vector3 = ((s[2 + k] as Transform3D) * spot - (was[2 + k] as Transform3D) * spot) * m.scale
								sl += absf(move.z - d)
					was = s; ph += CR.steps(m, d, speed)
				var b: float = hy.max() - hy.min()
				for i in range(1, hy.size() - 1): kink = maxf(kink, absf(hy[i + 1] - 2 * hy[i] + hy[i - 1]))
				if o.has("all"): print("%-9s %-6s %.1f m/s  cycle %.2f m  sole %.1f..%.1f mm  slide %.0f mm of %.0f  bob %.0f mm" % [g, f[0], speed, m.cycle, gl * 1000, gh * 1000, sl * 1000, m.cycle * 1000, b * 1000])
				if speed > 3.7:
					ok(gl > -0.012 and gh < 0.065, "%s running: never more than %.0f mm off the ground, %.0f into it" % [f[0], gh * 1000, -gl * 1000])
					continue
				if gl < low: where = "%s %s %.1f" % [g, f[0], speed]
				low = minf(low, gl); high = maxf(high, gh); slide = maxf(slide, sl / m.cycle); bob = maxf(bob, b)
	ok(low > -0.012, "no sole goes more than %.0f mm into the floor (%s)" % [-low * 1000, where])
	ok(high < 0.02, "one sole at least is always within %.0f mm of it" % (high * 1000))
	ok(slide < 0.12, "and doesn't slide: %.0f%% of the way at most" % (slide * 100))
	ok(bob < 0.075, "he rises and sinks by %.0f mm at most, without a jolt (%.1f mm)" % [bob * 1000, kink * 1000])
	for f: Array in folk:
		var m: Dictionary = f[1]
		var lo := INF; var hi := -INF; var each := 0.0
		for i in 80:
			for p in 7:
				var t := i * 0.7
				match p:
					0: CR.walk_pose(m, 1.0, 0.0, t)
					1: CR.stand_pose(m, t, Vector3(0.2, 0, 0.3), Vector3(0.2, 0, -0.3), 1.2, 1.2)
					2: CR.kneel_pose(m, 0.5 + 0.5 * sin(t))
					3: CR.crouch_pose(m, t)
					4: CR.pose(m, Vector3(0.5, 0, 0.35), Vector3(0.9, 0, -0.2), 0.3, -0.25, Vector3(-0.08, 0, 0), Vector3.ZERO, 0.0, -0.3, -0.25)
					5: CR.pose(m, Vector3.ZERO, Vector3.ZERO, 0.35, -0.3, Vector3.ZERO, Vector3.ZERO, 0.0, -0.35, -0.3)
					6:
						if f[0] in ["boy", "girl"]: continue
						CR.sit_pose(m, t)
				var s := soles(m)
				lo = minf(lo, minf(s[0], s[1])); hi = maxf(hi, minf(s[0], s[1]))
				if p < 2 or p == 6: each = maxf(each, maxf(s[0], s[1]))
		ok(lo > -0.012 and hi < 0.012 and each < 0.012, "%s standing, sitting, kneeling, crouching, at work: soles %.0f to %.0f mm from the floor, both feet down when he stands or sits (%.0f)" % [f[0], lo * 1000, hi * 1000, each * 1000])
	print("ALL OK" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
