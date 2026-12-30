class_name HandProps
extends RefCounted
## Stage 2.36: what the townsfolk have in their hands: baskets, water jars, mugs, brooms, tools, and the loads of the stevedores. Each is one small mesh in one
## material, made here the first time somebody needs it and shared by all who have one. All of them are drawn the way they stand on the ground: y up, the ground at 0;
## what is held by a handle has its grip at the origin.

static var _made := {}
static var _mat: ShaderMaterial

const WOOD := Color(0.47, 0.31, 0.18)
const PALE := Color(0.66, 0.50, 0.31)
const IRON := Color(0.30, 0.31, 0.34)
const CLAY := Color(0.72, 0.40, 0.25)
const STRAW := Color(0.76, 0.61, 0.33)
const LINEN := Color(0.86, 0.81, 0.69)
const HEMP := Color(0.70, 0.59, 0.42)


static func instance(name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name)
	mi.material_override = _material()
	mi.name = name
	return mi


static func _material() -> ShaderMaterial:
	if _mat == null: _mat = ToonMaterials.make(Color.WHITE, true, true)
	return _mat


static func mesh(name: String) -> ArrayMesh:
	if _made.has(name): return _made[name]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	match name:
		"basket":
			_turn(s, [[0.11, 0.0], [0.15, 0.09], [0.175, 0.17], [0.16, 0.17], [0.13, 0.10]], STRAW)
			_ring(s, 0.165, 0.17, 0.30, 0.012, STRAW.darkened(0.15))
			for i in 6: _ball(s, Vector3(0.075 * cos(i * 1.05), 0.15 + 0.012 * (i % 2), 0.075 * sin(i * 1.05)), 0.045, [Color(0.78, 0.22, 0.13), Color(0.86, 0.52, 0.14), Color(0.55, 0.62, 0.22)][i % 3])
			_ball(s, Vector3(0, 0.17, 0), 0.05, Color(0.77, 0.55, 0.28))
		"washing":
			_turn(s, [[0.15, 0.0], [0.21, 0.12], [0.22, 0.17], [0.19, 0.17]], STRAW)
			for i in 5: _ball(s, Vector3(0.10 * cos(i * 1.26), 0.18, 0.10 * sin(i * 1.26)), 0.085, [LINEN, LINEN.lightened(0.3), Color(0.42, 0.52, 0.68)][i % 3], 0.7)
		"jar":
			_turn(s, [[0.07, 0.0], [0.12, 0.07], [0.15, 0.17], [0.135, 0.26], [0.075, 0.33], [0.06, 0.37], [0.08, 0.41], [0.055, 0.41], [0.045, 0.36]], CLAY)
			for e in [-1.0, 1.0]: _tube(s, [Vector3(e * 0.07, 0.38, 0), Vector3(e * 0.14, 0.35, 0), Vector3(e * 0.135, 0.25, 0)], 0.012, CLAY.darkened(0.1))
		"bowl":                                                               # (Stage 2.64: for sherbet, or for coffee where that has come to)
			_turn(s, [[0.0, -0.022], [0.020, -0.022], [0.022, -0.012], [0.042, 0.010], [0.050, 0.034], [0.046, 0.034], [0.036, 0.012], [0.0, 0.002]], Color(0.90, 0.88, 0.80))
		"mug":
			_turn(s, [[0.036, -0.05], [0.042, 0.05], [0.036, 0.05], [0.032, -0.03]], PALE)
			_tube(s, [Vector3(0.04, 0.03, 0), Vector3(0.075, 0.02, 0), Vector3(0.07, -0.025, 0), Vector3(0.038, -0.035, 0)], 0.007, WOOD)
		"tray":
			_turn(s, [[0.0, 0.0], [0.19, 0.0], [0.205, 0.03], [0.19, 0.03], [0.18, 0.012], [0.0, 0.012]], WOOD)
			for i in 3:
				var c := Vector3(0.09 * cos(i * 2.1), 0.062, 0.09 * sin(i * 2.1))
				_turn(s, [[0.036, -0.05], [0.042, 0.05], [0.036, 0.05], [0.032, 0.0], [0.0, 0.0]], PALE, c)
		"broom":
			_tube(s, [Vector3(0, 0.36, 0), Vector3(0, -0.72, 0)], 0.013, WOOD)
			_turn(s, [[0.0, -0.64], [0.028, -0.66], [0.034, -0.72], [0.085, -1.02], [0.0, -1.02]], STRAW)
		"mallet":
			_tube(s, [Vector3(0, -0.07, 0), Vector3(0, 0.20, 0)], 0.012, PALE)
			_tube(s, [Vector3(0, 0.20, -0.07), Vector3(0, 0.20, 0.07)], 0.036, WOOD, 8)
		"hammer":
			_tube(s, [Vector3(0, -0.07, 0), Vector3(0, 0.19, 0)], 0.012, PALE)
			_box(s, Vector3(0, 0.205, 0), Vector3(0.036, 0.042, 0.125), IRON)
		"mop":                                      # (from the deck, at 0, up)
			_tube(s, [Vector3(0, 0.05, 0), Vector3(0, 1.38, 0)], 0.014, WOOD)
			_tube(s, [Vector3(0, 0.055, 0), Vector3(0, 0.11, 0)], 0.028, HEMP.darkened(0.25), 8)
		"swab":                                     # (and its yarn, spread on the planks)
			_ball(s, Vector3(0, 0.040, 0), 0.075, LINEN.darkened(0.10), 0.5)
			for i in 9:
				var u := Vector3(cos(i * TAU / 9.0), 0, sin(i * TAU / 9.0))
				var l := 0.135 + 0.025 * (i % 3)
				_tube(s, [u * 0.03 + Vector3(0, 0.060, 0), u * 0.09 + Vector3(0, 0.030, 0), u.rotated(Vector3.UP, 0.25) * l + Vector3(0, 0.014, 0)], 0.013, LINEN.darkened(0.06 * (i % 3)), 5)
		"coil":                                     # (over the hand, at 0)
			for i in 5:
				var p: Array = []
				for k in 11: p.append(Vector3(0.10 * sin(k * TAU / 10.0), -0.17 + 0.17 * cos(k * TAU / 10.0), -0.018 * i + 0.036 + 0.01 * sin(k * 1.9 + i)))
				_tube(s, p, 0.011, HEMP.darkened(0.05 * (i % 2)), 5)
		"line", "line_low":                         # (a halyard, 1 long, up)
			_tube(s, [Vector3.ZERO, Vector3(0, 1, 0)], 0.013, HEMP, 5)
		"bight":                                    # (1 long, from the hand at 0 down)
			_tube(s, [Vector3.ZERO, Vector3(0, -1, 0)], 0.011, HEMP, 5)
		"saw":
			_box(s, Vector3(0, 0, 0), Vector3(0.028, 0.10, 0.05), WOOD)
			_box(s, Vector3(0, 0.0, -0.33), Vector3(0.004, 0.085, 0.62), IRON.lightened(0.35))
		"quill":
			_tube(s, [Vector3(0, -0.05, -0.01), Vector3(0.0, 0.07, 0.03), Vector3(0.0, 0.17, 0.10)], 0.004, Color(0.95, 0.93, 0.88))
			_box(s, Vector3(0, 0.12, 0.06), Vector3(0.004, 0.13, 0.035), Color(0.95, 0.93, 0.88))
		"halberd":
			_tube(s, [Vector3(0, -1.05, 0), Vector3(0, 0.95, 0)], 0.016, WOOD)
			_tube(s, [Vector3(0, 0.93, 0), Vector3(0, 1.22, 0)], 0.014, IRON.lightened(0.3), 4, 0.002)
			_box(s, Vector3(0, 0.86, -0.09), Vector3(0.010, 0.22, 0.14), IRON.lightened(0.3))
			_tube(s, [Vector3(0, 0.88, 0.02), Vector3(0, 0.84, 0.13)], 0.012, IRON.lightened(0.3), 4, 0.002)
		"rod":
			_tube(s, [Vector3(0, -0.22, 0.29), Vector3(0, 0.38, -0.503), Vector3(0, 0.95, -1.453)], 0.013, PALE, 5, 0.005)
			_tube(s, [Vector3(0, 0.95, -1.453), Vector3(0, -2.2, -1.65)], 0.0025, LINEN, 3)
		"needle":                                   # (a netting needle, with its twine)
			_box(s, Vector3(0, 0, -0.05), Vector3(0.016, 0.004, 0.17), PALE)
		# Stage 2.41: what they were at work on, and had only seemed to be
		"dough": _ball(s, Vector3(0, 0.05, 0), 0.13, Color(0.90, 0.82, 0.64), 0.42, 1.15)
		"pot": _turn(s, [[0.0, 0.0], [0.055, 0.0], [0.085, 0.06], [0.088, 0.11], [0.062, 0.165], [0.072, 0.19], [0.058, 0.19], [0.048, 0.165], [0.0, 0.15]], CLAY.darkened(0.12))
		"bucket":                                   # (and its rope: from the hand, at 0, down to it)
			_tube(s, [Vector3(0, 0.30, 0), Vector3(0, -0.62, 0)], 0.008, HEMP, 5)
			_turn(s, [[0.0, -0.92], [0.085, -0.92], [0.112, -0.72], [0.098, -0.72], [0.075, -0.90]], WOOD)
			for y in [-0.88, -0.76]: _turn(s, [[0.10 + (y + 0.80) * 0.13, y - 0.012], [0.106 + (y + 0.80) * 0.13, y + 0.012]], IRON)
			_tube(s, [Vector3(-0.105, -0.73, 0), Vector3(-0.06, -0.65, 0), Vector3(0, -0.62, 0), Vector3(0.06, -0.65, 0), Vector3(0.105, -0.73, 0)], 0.007, IRON, 4)
		"lantern":                                  # (Stage 2.65: held by its ring)
			_ring(s, 0.0, -0.045, 0.045, 0.006, IRON)
			_turn(s, [[0.0, -0.05], [0.035, -0.08], [0.072, -0.12], [0.072, -0.13], [0.0, -0.13]], IRON, Vector3.ZERO, 6)
			_turn(s, [[0.055, -0.27], [0.058, -0.13]], Color(1.0, 0.86, 0.50), Vector3.ZERO, 6)
			for i in 6: _tube(s, [Vector3(cos(i * TAU / 6.0) * 0.062, -0.13, sin(i * TAU / 6.0) * 0.062), Vector3(cos(i * TAU / 6.0) * 0.062, -0.27, sin(i * TAU / 6.0) * 0.062)], 0.005, IRON, 4)
			_turn(s, [[0.0, -0.285], [0.070, -0.285], [0.070, -0.268], [0.0, -0.268]], IRON, Vector3.ZERO, 6)
		"pail":
			_turn(s, [[0.0, -0.12], [0.085, -0.12], [0.112, 0.08], [0.098, 0.08], [0.075, -0.10], [0.0, -0.10]], WOOD)
			for y in [-0.08, 0.04]: _turn(s, [[0.098 + y * 0.13, y - 0.012], [0.104 + y * 0.13, y + 0.012]], IRON)
		"linen":                                    # (wrung and rubbed)
			_ball(s, Vector3(0, 0, 0), 0.10, LINEN.lightened(0.2), 0.42, 1.5)
			_ball(s, Vector3(-0.13, -0.02, 0.03), 0.065, LINEN, 0.6, 1.2)
			_ball(s, Vector3(0.13, -0.02, -0.02), 0.065, LINEN, 0.6, 1.2)
		"rag":                                      # (Stage 2.62: crumpled in the hand, its corners hanging; it and the cloth had been stiff boards)
			_ball(s, Vector3(0, -0.01, 0), 0.050, LINEN, 0.7, 1.1)
			_drape(s, 0.11, 0.13, 0.016, LINEN.darkened(0.06), Vector3(0.01, -0.01, 0.012))
			_drape(s, 0.09, 0.10, 0.014, LINEN, Vector3(-0.02, -0.01, -0.012))
		"cloth":                                    # (a length of it, over both hands)
			_drape(s, 0.40, 0.31, 0.022, Color(0.55, 0.22, 0.20), Vector3(0, 0.012, 0))
			_drape(s, 0.38, 0.16, 0.018, Color(0.62, 0.27, 0.23), Vector3(0, 0.014, 0.024))
			_tube(s, [Vector3(-0.20, 0.010, 0.010), Vector3(-0.07, 0.018, 0.014), Vector3(0.07, 0.010, 0.010), Vector3(0.20, 0.016, 0.012)], 0.016, Color(0.62, 0.27, 0.23), 6)
		"thread":                                   # (a sewing needle)
			_tube(s, [Vector3(0, 0, 0.02), Vector3(0, 0, -0.055)], 0.0028, IRON.lightened(0.45), 4, 0.001)
		"cord":                                     # (between both hands, its ends hanging)
			_tube(s, [Vector3(-0.215, -0.22, 0.01), Vector3(-0.21, -0.14, 0), Vector3(-0.185, -0.03, 0), Vector3(-0.14, 0.004, 0), Vector3(-0.05, -0.012, 0), Vector3(0.05, -0.012, 0), Vector3(0.14, 0.004, 0), Vector3(0.185, -0.03, 0), Vector3(0.21, -0.16, 0), Vector3(0.212, -0.27, 0.01)], 0.009, HEMP, 5)
			_tube(s, [Vector3(-0.13, 0.010, 0.006), Vector3(-0.04, -0.008, -0.008), Vector3(0.04, -0.010, 0.008), Vector3(0.13, 0.010, -0.006)], 0.008, HEMP.darkened(0.12), 5)
		"netting":                                  # (Stage 2.62: hanging in folds, its meshes on the slant)
			var at := func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 0.42 * (1.0 - 0.28 * v), -v * 0.40, 0.030 * v * sin(u * 13.0 + v))
			for i in range(-5, 8):
				for e: int in [-1, 1]:
					var p: Array = []
					for k in 6:
						var u := (i + 0.5 if e > 0 else 7.0 - i - 0.5) / 7.0 + e * k * 0.143
						if u >= -0.001 and u <= 1.001: p.append(at.call(u, k / 5.0))
					if p.size() > 1: _tube(s, p, 0.0022, HEMP.darkened(0.1), 3)
			_tube(s, [at.call(0.0, 0.0), at.call(0.5, 0.0), at.call(1.0, 0.0)], 0.006, HEMP, 4)
		"shoe":
			_ball(s, Vector3(0, 0.0, -0.05), 0.075, Color(0.33, 0.20, 0.12), 0.55, 0.55)
			_ball(s, Vector3(0, 0.012, 0.05), 0.06, Color(0.36, 0.22, 0.13), 0.85, 0.65)
			_box(s, Vector3(0, -0.04, 0.0), Vector3(0.062, 0.012, 0.22), Color(0.22, 0.14, 0.09))
		"ledger":                                   # (on his left hand, the page up)
			_box(s, Vector3(0, 0, 0), Vector3(0.34, 0.018, 0.24), Color(0.36, 0.17, 0.12))
			for e in [-1.0, 1.0]: _box(s, Vector3(e * 0.081, 0.015, 0), Vector3(0.155, 0.014, 0.225), Color(0.93, 0.88, 0.76))
		"parcel":
			_box(s, Vector3(0, 0, 0), Vector3(0.20, 0.11, 0.15), HEMP.lightened(0.12))
			_box(s, Vector3(0, 0, 0), Vector3(0.022, 0.116, 0.156), WOOD)
			_box(s, Vector3(0, 0, 0), Vector3(0.206, 0.116, 0.02), WOOD)
		"loaf":
			_ball(s, Vector3(0, 0, 0), 0.11, Color(0.76, 0.52, 0.27), 0.55, 1.0)
			_box(s, Vector3(0, 0.057, 0), Vector3(0.11, 0.008, 0.014), Color(0.90, 0.76, 0.52))
		# Stage 2.42: the tavern keeper's letter: folded and sealed, and open
		"letter":
			_box(s, Vector3(0, 0.004, 0), Vector3(0.20, 0.006, 0.13), Color(0.93, 0.87, 0.72))
			_box(s, Vector3(0, 0.008, 0.012), Vector3(0.19, 0.003, 0.085), Color(0.89, 0.82, 0.66))
			_turn(s, [[0.020, 0.008], [0.018, 0.015], [0.0, 0.015]], Color(0.62, 0.10, 0.08), Vector3(0, 0, 0.012))
		"letter_open":
			_box(s, Vector3(0, 0, 0), Vector3(0.21, 0.28, 0.003), Color(0.93, 0.87, 0.72))
			for i in 9: _box(s, Vector3(-0.005 * (i % 3), 0.10 - i * 0.022, 0.002), Vector3(0.16 - 0.014 * (i % 3), 0.004, 0.002), Color(0.36, 0.27, 0.18))
		"marbles":
			for q: Vector2 in [Vector2(0, 0), Vector2(0.09, 0.03), Vector2(-0.07, 0.06), Vector2(0.04, -0.09), Vector2(-0.12, -0.05)]: _ball(s, Vector3(q.x, 0.022, q.y), 0.022, [CLAY, LINEN, Color(0.30, 0.42, 0.58)][int(absf(q.x * 100.0)) % 3])
		"ball": _ball(s, Vector3.ZERO, 0.075, Color(0.62, 0.36, 0.20))
		"crate":
			_box(s, Vector3(0, 0.16, 0), Vector3(0.44, 0.30, 0.31), PALE)
			for x in [-0.20, 0.20]: _box(s, Vector3(x, 0.16, 0), Vector3(0.05, 0.325, 0.335), WOOD)
			for y in [0.03, 0.29]: _box(s, Vector3(0, y, 0), Vector3(0.47, 0.04, 0.355), WOOD.lightened(0.08))          # (Stage 2.41: clear of the uprights: their faces had lain in one plane, and flickered)
		"keg":
			_turn(s, [[0.0, 0.0], [0.125, 0.0], [0.155, 0.11], [0.163, 0.21], [0.155, 0.31], [0.125, 0.42], [0.112, 0.42], [0.112, 0.40], [0.0, 0.40]], WOOD.lightened(0.06), Vector3.ZERO, 12)
			for e in [[0.05, 0.145], [0.13, 0.162], [0.29, 0.162], [0.37, 0.145]]: _turn(s, [[e[1] - 0.012, e[0] - 0.016], [e[1] + 0.005, e[0] - 0.016], [e[1] + 0.005, e[0] + 0.016], [e[1] - 0.012, e[0] + 0.016]], IRON, Vector3.ZERO, 12)
		"sack":
			_ball(s, Vector3(0, 0.125, 0.0), 0.30, HEMP, 0.42, 0.52)
			_ball(s, Vector3(0.0, 0.12, 0.17), 0.16, HEMP.darkened(0.04), 0.72, 0.8)
			_ball(s, Vector3(0, 0.12, -0.31), 0.045, HEMP.darkened(0.12), 1.0, 1.2)
			_ball(s, Vector3(0, 0.115, -0.37), 0.06, HEMP.lightened(0.05), 0.7, 1.0)
	var m := s.commit()
	_made[name] = m
	return m


# ------------------------------------------------------------------ shapes
static func _tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color) -> void:
	for e in [[a, na], [b, nb], [c, nc]]:
		s.set_color(col)
		s.set_normal(e[1])
		s.add_vertex(e[0])


static func _box(s: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	for ax in 3:
		for e: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = e
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 0.5 * size[(ax + 1) % 3]
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = 0.5 * size[(ax + 2) % 3] * e
			var o := c + n * size[ax] * 0.5
			_tri(s, o - u - v, o + u + v, o + u - v, n, n, n, col)
			_tri(s, o - u - v, o - u + v, o + u + v, n, n, n, col)


## A turned shape: [[radius, height]...] from below, outside first.
static func _turn(s: SurfaceTool, prof: Array, col: Color, at := Vector3.ZERO, sides := 10) -> void:
	for i in prof.size() - 1:
		var a := Vector2(prof[i][0], prof[i][1])
		var b := Vector2(prof[i + 1][0], prof[i + 1][1])
		var n2 := Vector2(b.y - a.y, a.x - b.x).normalized()
		for k in sides:
			var u := Vector3(cos(k * TAU / sides), 0, sin(k * TAU / sides))
			var v := Vector3(cos((k + 1) * TAU / sides), 0, sin((k + 1) * TAU / sides))
			var nu := u * n2.x + Vector3.UP * n2.y
			var nv := v * n2.x + Vector3.UP * n2.y
			var pa := at + u * a.x + Vector3.UP * a.y
			var pb := at + v * a.x + Vector3.UP * a.y
			var pc := at + v * b.x + Vector3.UP * b.y
			var pd := at + u * b.x + Vector3.UP * b.y
			if a.x > 0.0001: _tri(s, pa, pb, pc, nu, nv, nv, col)
			if b.x > 0.0001: _tri(s, pa, pc, pd, nu, nv, nu, col)


static func _tube(s: SurfaceTool, path: Array, r: float, col: Color, sides := 6, tip := -1.0) -> void:
	for i in path.size() - 1:
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var d := (b - a).normalized()
		var x := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
		var y := d.cross(x)
		var ra := r if tip < 0.0 else lerpf(r, tip, float(i) / (path.size() - 1))
		var rb := r if tip < 0.0 else lerpf(r, tip, float(i + 1) / (path.size() - 1))
		for k in sides:
			var u := x * cos(k * TAU / sides) + y * sin(k * TAU / sides)
			var v := x * cos((k + 1) * TAU / sides) + y * sin((k + 1) * TAU / sides)
			_tri(s, a + u * ra, b + v * rb, a + v * ra, u, v, v, col)
			_tri(s, a + u * ra, b + u * rb, b + v * rb, u, u, v, col)
			if i == 0 and r > 0.02: _tri(s, a, a + u * ra, a + v * ra, -d, -d, -d, col)
			if i == path.size() - 2 and r > 0.02: _tri(s, b, b + v * rb, b + u * rb, d, d, d, col)


## Cloth hanging from the line y = 0, in folds; to be seen from both sides.
static func _drape(s: SurfaceTool, wide: float, long: float, fold: float, col: Color, at := Vector3.ZERO) -> void:
	var pt := func(i: int, k: int) -> Vector3:
		var u := i / 10.0 - 0.5
		var v := k / 4.0
		return at + Vector3(u * wide * (1.0 - 0.10 * v), -v * long * (1.0 + 0.07 * sin(u * 9.0 + 1.0)), fold * v * sin(u * 15.0 + v * 1.2) + fold * 0.3)
	for i in 10:
		for k in 4:
			var q: Array = [pt.call(i, k), pt.call(i + 1, k), pt.call(i + 1, k + 1), pt.call(i, k + 1)]
			var n: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[3] as Vector3) - q[0]).normalized()
			var o: Vector3 = n * 0.003
			_tri(s, q[0] - o, q[1] - o, q[2] - o, -n, -n, -n, col)
			_tri(s, q[0] - o, q[2] - o, q[3] - o, -n, -n, -n, col)
			_tri(s, q[0] + o, q[2] + o, q[1] + o, n, n, n, col)
			_tri(s, q[0] + o, q[3] + o, q[2] + o, n, n, n, col)


## A handle over the top.
static func _ring(s: SurfaceTool, r: float, y: float, high: float, thick: float, col: Color) -> void:
	var p: Array = []
	for i in 7: p.append(Vector3(r * cos(i * PI / 6.0), y + (high - 0.02) * 0.62 * sin(i * PI / 6.0), 0))
	_tube(s, p, thick, col, 5)


static func _ball(s: SurfaceTool, c: Vector3, r: float, col: Color, flat := 1.0, narrow := 1.0) -> void:
	var at := func(i: int, k: int) -> Vector3:
		var a := PI * i / 6.0
		var b := TAU * k / 10.0
		return Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
	var sc := Vector3(r * narrow, r * flat, r)
	for i in 6:
		for k in 10:
			var p: Array = [at.call(i, k), at.call(i, k + 1), at.call(i + 1, k + 1), at.call(i + 1, k)]
			var n: Array = p.map(func(e: Vector3) -> Vector3: return (e / sc).normalized())
			var v: Array = p.map(func(e: Vector3) -> Vector3: return c + e * sc)
			if i > 0: _tri(s, v[0], v[2], v[1], n[0], n[2], n[1], col)
			if i < 5: _tri(s, v[0], v[3], v[2], n[0], n[3], n[2], col)
