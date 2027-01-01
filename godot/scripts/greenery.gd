class_name Greenery
extends RefCounted
## Stage 2.36: what grows in a town where nobody walks: grass, with daisies and poppies in it, and bushes at the foot of the walls and in the corners of the yards.
## All of it in a few small meshes made here, each drawn many times at once (MultiMesh) by squares of the ground, and only near the captain: no pictures, nothing
## see-through (shaders/greenery.gdshader). One can push through bushes (Stage 2.53: scripts/prop_kinds.gd; ways are laid round their stems). What there is, is what grew in Portugal in 1502: no
## agave, no prickly pear, no geranium in a pot -- those came from over the ocean.

const SQUARE := 24.0
const GRASS_REACH := 58.0
const BUSH_REACH := 105.0
## Which bushes a country has: [mesh, how often, how wide its stem's circle is, how high].
const BUSHES := {"iberia": [["rosemary", 5, 0.30, 0.8], ["lavender", 5, 0.26, 0.6], ["cistus", 4, 0.30, 0.8], ["lentisk", 4, 0.36, 1.0], ["acanthus", 3, 0.24, 0.5], ["broom", 2, 0.30, 1.2]],
	"italy": [["rosemary", 5, 0.30, 0.8], ["lavender", 5, 0.26, 0.6], ["cistus", 4, 0.30, 0.8], ["lentisk", 4, 0.36, 1.0], ["acanthus", 3, 0.24, 0.5], ["broom", 2, 0.30, 1.2]], "venetia": [["rosemary", 5, 0.30, 0.8], ["lavender", 5, 0.26, 0.6], ["cistus", 4, 0.30, 0.8], ["lentisk", 4, 0.36, 1.0], ["acanthus", 3, 0.24, 0.5], ["broom", 2, 0.30, 1.2]], "aegean": [["rosemary", 5, 0.30, 0.8], ["lavender", 5, 0.26, 0.6], ["cistus", 4, 0.30, 0.8], ["lentisk", 4, 0.36, 1.0], ["acanthus", 3, 0.24, 0.5], ["broom", 2, 0.30, 1.2]], "ottoman": [["rosemary", 5, 0.30, 0.8], ["lavender", 5, 0.26, 0.6], ["cistus", 4, 0.30, 0.8], ["lentisk", 4, 0.36, 1.0], ["acanthus", 3, 0.24, 0.5], ["broom", 2, 0.30, 1.2]],
	"france": [["lentisk", 6, 0.36, 1.0], ["broom", 3, 0.30, 1.2], ["cistus", 1, 0.30, 0.8]], "britain": [["lentisk", 6, 0.36, 1.0], ["broom", 3, 0.30, 1.2], ["cistus", 1, 0.30, 0.8]], "lowlands": [["lentisk", 6, 0.36, 1.0], ["broom", 3, 0.30, 1.2], ["cistus", 1, 0.30, 0.8]], "hanse": [["lentisk", 6, 0.36, 1.0], ["broom", 3, 0.30, 1.2], ["cistus", 1, 0.30, 0.8]]}          # (Stage 2.76: in the north box, holly and dog-roses, and broom)
const TALL := {"iberia": [["oleander", 3, 0.40, 1.9], ["myrtle", 3, 0.42, 1.5], ["broom", 2, 0.30, 1.2]], "italy": [["oleander", 3, 0.40, 1.9], ["myrtle", 3, 0.42, 1.5], ["broom", 2, 0.30, 1.2]], "venetia": [["oleander", 3, 0.40, 1.9], ["myrtle", 3, 0.42, 1.5], ["broom", 2, 0.30, 1.2]], "aegean": [["oleander", 3, 0.40, 1.9], ["myrtle", 3, 0.42, 1.5], ["broom", 2, 0.30, 1.2]], "ottoman": [["oleander", 3, 0.40, 1.9], ["myrtle", 3, 0.42, 1.5], ["broom", 2, 0.30, 1.2]], "france": [["myrtle", 3, 0.42, 1.5], ["broom", 2, 0.30, 1.2]], "britain": [["myrtle", 3, 0.42, 1.5], ["broom", 2, 0.30, 1.2]], "lowlands": [["myrtle", 3, 0.42, 1.5], ["broom", 2, 0.30, 1.2]], "hanse": [["myrtle", 3, 0.42, 1.5], ["broom", 2, 0.30, 1.2]]}
## Stage 2.76: where there are daisies in the grass, and poppies.
const FLOWERS := ["iberia", "italy", "venetia", "aegean", "ottoman", "france", "britain", "lowlands", "hanse", "nordic", "scotland", "rus", "maghreb"]

static var _made := {}


static func plant(town: TownWalk) -> void:
	var plan := town.plan
	var kit: String = plan.layout.spec.kit
	var green: bool = TownStreets.lush(kit) >= 0.6 and not TownStreets.WILDS.has(kit)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(town.pid + " green")
	var by := {}                                                  # square -> {mesh: [[where, colour]...]}
	var put := func(what: String, x: Transform3D, c: Color) -> void:
		(by.get_or_add(Vector2i(floori(x.origin.x / SQUARE), floori(x.origin.z / SQUARE)), {}) as Dictionary).get_or_add(what, []).append([x, c])
	if BUSHES.has(kit): _bushes(town, kit, rng, put)
	_grass(town, green, kit in FLOWERS, rng, put)
	for c: Vector2i in by:
		for what: String in by[c]:
			var l: Array = by[c][what]
			var grass: bool = what in ["lawn", "daisies", "poppies", "tuft"]
			var reach := GRASS_REACH if grass else BUSH_REACH
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = mesh(what)
			mm.instance_count = l.size()
			for i in l.size():
				mm.set_instance_transform(i, l[i][0])
				mm.set_instance_color(i, l[i][1])
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = _material(reach)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.visibility_range_end = reach + SQUARE * 0.75       # (the shader has sunk them all by then)
			n.name = "Green_%s_%d_%d" % [what, c.x, c.y]
			town.add_child(n)


## Grass: a patch to the square metre where it is green (the same greenness as the ground's colour), less toward the paths.
static func _grass(town: TownWalk, green: bool, flowery: bool, rng: RandomNumberGenerator, put: Callable) -> void:
	var plan := town.plan
	var st := plan.streets
	var PX := TownStreets.PX
	var wide := plan.nx * PX
	var flowers := FastNoiseLite.new()
	flowers.seed = 7
	flowers.frequency = 0.045
	var wild: float = TownStreets.lush(plan.layout.spec.kit)          # (Stage 2.74: in a camp or a village the grass had never been anything but trodden down)
	var thick := FastNoiseLite.new()
	thick.seed = 3
	thick.frequency = 0.11
	for j in range(4, plan.nz - 4):
		for i in range(4, plan.nx - 4):
			if town._blocked[j * plan.nx + i] != 0: continue
			var q := Vector2(plan.ox + i + rng.randf_range(-0.5, 0.5), plan.oz + j + rng.randf_range(-0.5, 0.5))
			var k := (int((q.y - plan.oz) * PX) * wide + int((q.x - plan.ox) * PX)) * 4
			var road := maxf(maxf(st.a_[k], st.a_[k + 1]), maxf(st.a_[k + 2], st.a_[k + 3]))
			if road > -0.75: continue
			var g := float(st.b_[k]) / 255.0
			var n := thick.get_noise_2d(q.x, q.y)
			if rng.randf() > (g * 0.98 + n * 0.55 if green else g * 0.75 + n * 0.45 if wild > 0.3 else g * 0.5): continue
			if float(st.b_[k + 2]) / 255.0 * 8.0 - 4.0 > -0.25 or not plan.inside_outline(q) or not plan.walkable(q) or plan.building_at(q) >= 0: continue
			if _on_quay(plan, q) or plan.canals and (plan.canals.bridge(q) != null or plan.canals.edge(q) < 1.4): continue
			var y := plan.height(q)
			var sx := plan.height(q + Vector2(0.5, 0)) - y
			var sz := plan.height(q + Vector2(0, 0.5)) - y
			if absf(sx) > 0.4 or absf(sz) > 0.4: continue
			var up := Vector3(-sx * 2.0, 1.0, -sz * 2.0).normalized()
			var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU)
			var f := flowers.get_noise_2d(q.x, q.y)
			var what := "tuft"
			if flowery:
				what = "daisies" if f > 0.22 and rng.randf() < 0.55 else ("poppies" if f < -0.26 and rng.randf() < 0.45 else ("tuft" if rng.randf() < 0.14 else "lawn"))
			elif wild > 0.3 and rng.randf() < 0.76: what = "lawn"
			var dry := clampf(0.5 + n * 0.8 + rng.randf_range(-0.15, 0.15), 0.0, 1.0)
			put.call(what, Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.8, 1.25)), Vector3(q.x, y - 0.012, q.y)), Color(0.90, 1.0, 0.86).lerp(Color(1.16, 1.06, 0.88), dry))


static func _on_quay(plan: TownPlan, q: Vector2) -> bool:
	for i in plan.quay.size():
		var v: Vector2 = q - (plan.quay[i][0] as Vector2)
		if v.length_squared() < (plan.quay_w + 2.5) * (plan.quay_w + 2.5) and -v.dot(plan.quay[i][1]) < plan.quay_w + 0.4: return true
	return false


static func _bushes(town: TownWalk, kit: String, rng: RandomNumberGenerator, put: Callable) -> void:
	var plan := town.plan
	var st := plan.streets
	var PX := TownStreets.PX
	var some := func(l: Array) -> Array:
		var sum := 0
		for e: Array in l: sum += int(e[1])
		var r := rng.randi() % sum
		for e: Array in l:
			r -= int(e[1])
			if r < 0: return e
		return l[0]
	var open := func(q: Vector2, off: float) -> bool:              # nobody's way: no paving near, and no house or stall
		if not plan.walkable(q) or not plan.inside_outline(q) or plan.building_at(q) >= 0 or _on_quay(plan, q): return false
		var k := (int((q.y - plan.oz) * PX) * plan.nx * PX + int((q.x - plan.ox) * PX)) * 4
		return maxf(maxf(st.a_[k], st.a_[k + 1]), maxf(st.a_[k + 2], st.a_[k + 3])) < -off
	var stand := func(e: Array, q: Vector2) -> void:
		var s := rng.randf_range(0.82, 1.2)
		var y := plan.height(q)
		var x := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(q.x, y - 0.02, q.y))
		put.call(e[0], x, Color.WHITE * rng.randf_range(0.90, 1.10))
		var r: float = float(e[2]) * s * 0.85
		town._stand_box(Transform3D(Basis.IDENTITY, x.origin), AABB(Vector3(-r, -0.2, -r), Vector3(r * 2.0, float(e[3]) * s + 0.2, r * 2.0)), "bush")          # (Stage 2.53: one can push through)
	# along the walls, the sides and the back of a house, where there is still room to pass
	for b: Dictionary in plan.buildings:
		if b.role in ["Shipyard", "Timber", "Store"] or not (b.parts as Array).is_empty(): continue
		for w: Array in [[b.ax, b.az, b.he.x, b.he.y], [-b.ax, b.az, b.he.x, b.he.y], [-b.az, b.ax, b.he.y, b.he.x]]:
			if rng.randf() < 0.18: continue
			var e: Array = some.call(BUSHES[kit])
			var n: Vector2 = w[0]
			var along: float = -float(w[3]) + 0.8
			while along < float(w[3]) - 0.7:
				var q: Vector2 = b.c + n * (float(w[2]) + 0.58) + (w[1] as Vector2) * along
				along += rng.randf_range(0.8, 1.5) if rng.randf() < 0.75 else rng.randf_range(2.0, 4.0)
				if rng.randf() < 0.3: e = some.call(BUSHES[kit])
				if not open.call(q, 0.7) or not town.free_at(q + n * 1.35) or not town.free_at(q + n * 2.1) or absf(plan.height(q) - plan.height(q - n * 0.4)) > 0.25: continue
				if plan.buildings.any(func(o: Dictionary) -> bool: return (o.step as Vector2).distance_to(q) < 2.4 or (o.sill as Vector2).distance_to(q) < 2.4): continue
				stand.call(e, q)
	# and by twos and threes in the open
	for j in range(6, plan.nz - 6, 7):
		for i in range(6, plan.nx - 6, 7):
			var c := Vector2(plan.ox + i + rng.randf_range(-2.5, 2.5), plan.oz + j + rng.randf_range(-2.5, 2.5))
			if rng.randf() > 0.34 or not open.call(c, 1.4): continue
			if plan.layout.zone_at(c) in ["industrial", "fishery"] and rng.randf() < 0.7: continue
			var room := true
			for a in 8: room = room and town.free_at(c + Vector2.from_angle(a * TAU / 8.0) * 2.4)
			if not room: continue
			stand.call(some.call(TALL[kit]), c)
			for k in rng.randi_range(0, 2):
				var q := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.8, 1.15)
				if open.call(q, 1.0): stand.call(some.call(BUSHES[kit]), q)


static var _mats := {}
static func _material(reach: float) -> ShaderMaterial:
	if not _mats.has(reach):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/greenery.gdshader")
		m.set_shader_parameter("reach", reach)
		m.set_shader_parameter("rim_amount", 0.0)
		m.set_shader_parameter("wrap", 0.4)
		_mats[reach] = m
	return _mats[reach]


# ------------------------------------------------------------------ the plants
static func mesh(what: String) -> ArrayMesh:
	if _made.has(what): return _made[what]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = hash(what)
	var low := Color(0.17, 0.25, 0.08)
	var top := Color(0.42, 0.54, 0.19)
	match what:
		"lawn": _blades(s, r, 64, 0.78, 0.07, 0.17, low, top)
		"tuft": _blades(s, r, 20, 0.13, 0.20, 0.40, low, top.lerp(Color(0.66, 0.62, 0.30), 0.4), 0.55)
		"daisies":
			_blades(s, r, 54, 0.78, 0.06, 0.15, low, top)
			for i in 9: _flower(s, _about(r, 0.66), r.randf_range(0.10, 0.20), 0.024, Color(0.96, 0.95, 0.90), Color(0.94, 0.76, 0.16))
		"poppies":
			_blades(s, r, 48, 0.78, 0.08, 0.22, low, top.lerp(Color(0.62, 0.60, 0.28), 0.25))
			for i in 6: _flower(s, _about(r, 0.62), r.randf_range(0.22, 0.38), 0.036, Color(0.86, 0.13, 0.07), Color(0.12, 0.05, 0.07))
			for i in 2: _flower(s, _about(r, 0.62), r.randf_range(0.24, 0.34), 0.026, Color(0.52, 0.34, 0.74), Color(0.34, 0.20, 0.54))
		"rosemary": _bush(s, r, Vector3(0.42, 0.66, 0.42), 130, 0.15, 0.022, Color(0.14, 0.21, 0.13), Color(0.36, 0.45, 0.31), Color(0.50, 0.56, 0.84), 26, 0.85)
		"lavender":
			_bush(s, r, Vector3(0.36, 0.36, 0.36), 90, 0.16, 0.020, Color(0.23, 0.29, 0.20), Color(0.52, 0.58, 0.44), Color.BLACK, 0, 0.7)
			for i in 34:
				var a := _about(r, 0.22)
				var o := a * 1.75
				var h := r.randf_range(0.46, 0.64)
				var tip := Vector3(o.x, h, o.y)
				_leaf(s, Vector3(a.x, 0.22, a.y), tip, 0.006, Color(0.45, 0.52, 0.36), Color(0.45, 0.52, 0.36), 0.6, 1.0)
				_leaf(s, tip - Vector3(0, 0.02, 0), tip + Vector3(o.x * 0.12, 0.11, o.y * 0.12), 0.017, Color(0.42, 0.30, 0.66), Color(0.60, 0.46, 0.82), 1.0, 1.0)
		"cistus": _bush(s, r, Vector3(0.44, 0.60, 0.44), 120, 0.11, 0.036, Color(0.15, 0.23, 0.11), Color(0.38, 0.47, 0.24), Color(0.96, 0.93, 0.90), 15, 0.5, 0.045)
		"lentisk": _bush(s, r, Vector3(0.52, 0.80, 0.52), 170, 0.12, 0.034, Color(0.09, 0.17, 0.07), Color(0.27, 0.40, 0.15), Color(0.62, 0.16, 0.10), 12, 0.4, 0.018)
		"myrtle": _bush(s, r, Vector3(0.66, 1.25, 0.66), 230, 0.13, 0.036, Color(0.08, 0.16, 0.08), Color(0.25, 0.39, 0.17), Color(0.97, 0.95, 0.88), 34, 0.4, 0.030)
		"broom":
			_bush(s, r, Vector3(0.42, 0.80, 0.42), 70, 0.24, 0.013, Color(0.16, 0.24, 0.09), Color(0.38, 0.48, 0.17), Color(0.97, 0.80, 0.14), 70, 1.5, 0.028)
		"oleander": _bush(s, r, Vector3(0.68, 1.62, 0.68), 250, 0.21, 0.026, Color(0.12, 0.20, 0.10), Color(0.35, 0.47, 0.25), Color(0.90, 0.44, 0.56), 40, 1.0, 0.050)
		"acanthus":
			for i in 15:
				var a := i * 2.4
				var d := Vector3(cos(a), 0, sin(a))
				var l := r.randf_range(0.30, 0.48)
				var mid := d * l * 0.55 + Vector3(0, l * 0.62, 0)
				_leaf(s, d * 0.03, mid, 0.075, Color(0.10, 0.20, 0.07), Color(0.22, 0.38, 0.13), 0.0, 0.4)
				_leaf(s, mid - d * 0.04, d * l + Vector3(0, l * 0.42, 0), 0.085, Color(0.22, 0.38, 0.13), Color(0.34, 0.50, 0.20), 0.4, 0.8)
			for i in 2: _leaf(s, Vector3(0.05 * i, 0.1, 0.04 * i), Vector3(0.09 * i - 0.04, 0.78, 0.05), 0.045, Color(0.46, 0.34, 0.46), Color(0.78, 0.70, 0.76), 0.2, 0.9)
	_made[what] = s.commit()
	return _made[what]


static func _about(r: RandomNumberGenerator, wide: float) -> Vector2:
	return Vector2.from_angle(r.randf() * TAU) * wide * sqrt(r.randf())


static func _v(s: SurfaceTool, p: Vector3, n: Vector3, c: Color, sway: float) -> void:
	s.set_color(Color(c.r, c.g, c.b, sway))
	s.set_normal(n)
	s.add_vertex(p)


static func _blades(s: SurfaceTool, r: RandomNumberGenerator, count: int, wide: float, h0: float, h1: float, low: Color, top: Color, lean := 0.35) -> void:
	for i in count:
		var a := _about(r, wide)
		var h := r.randf_range(h0, h1)
		var side := Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU)
		var out := (Vector3(a.x, 0, a.y) / wide * 0.6 + Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)) * 0.5) * h * lean * 2.0
		var foot := Vector3(a.x, -0.02, a.y)
		var c := top.lerp(top.lightened(0.18), r.randf())
		var w := 0.014 + h * 0.060
		_v(s, foot - side * w, Vector3.UP, low, 0.0)
		_v(s, foot + side * w, Vector3.UP, low, 0.0)
		_v(s, foot + out + Vector3(0, h, 0), Vector3.UP, c, 1.0)


static func _flower(s: SurfaceTool, at: Vector2, h: float, size: float, petal: Color, heart: Color) -> void:
	var foot := Vector3(at.x, 0, at.y)
	var head := foot + Vector3(at.y * 0.08, h, -at.x * 0.08)
	_v(s, foot - Vector3(0.004, 0, 0), Vector3.UP, Color(0.25, 0.36, 0.13), 0.0)
	_v(s, foot + Vector3(0.004, 0, 0), Vector3.UP, Color(0.25, 0.36, 0.13), 0.0)
	_v(s, head, Vector3.UP, Color(0.38, 0.50, 0.20), 1.0)
	for i in 5:
		var a := i * TAU / 5.0
		_v(s, head, Vector3.UP, petal.lerp(heart, 0.35), 1.0)
		_v(s, head + Vector3(cos(a), 0.35, sin(a)) * size, Vector3.UP, petal, 1.0)
		_v(s, head + Vector3(cos(a + 1.1), 0.35, sin(a + 1.1)) * size, Vector3.UP, petal, 1.0)
	for i in 2: _v(s, head + Vector3(size * 0.35 * (i * 2 - 1), 0.012, 0), Vector3.UP, heart, 1.0)
	_v(s, head + Vector3(0, 0.012, size * 0.45), Vector3.UP, heart, 1.0)


## A leaf or a twig from a to b, broadest in the middle.
static func _leaf(s: SurfaceTool, a: Vector3, b: Vector3, w: float, ca: Color, cb: Color, sa: float, sb: float, n := Vector3.ZERO) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	if n == Vector3.ZERO: n = (x.cross(d) * signf(x.cross(d).y + 0.001) + Vector3.UP * 0.4).normalized()
	var m := a.lerp(b, 0.45)
	var cm := ca.lerp(cb, 0.5)
	var sm := lerpf(sa, sb, 0.5)
	for t: Array in [[a, ca, sa, m - x * w, cm, sm, m + x * w, cm, sm], [m - x * w, cm, sm, b, cb, sb, m + x * w, cm, sm]]:
		for k in 3: _v(s, t[k * 3], n, t[k * 3 + 1], t[k * 3 + 2])


## A bush: a dark heart, so that one doesn't see through it, and leaves standing out from it all round; the last of them flowers.
static func _bush(s: SurfaceTool, r: RandomNumberGenerator, size: Vector3, leaves: int, long: float, w: float, dark: Color, light: Color, bloom: Color, blooms: int, upright: float, bloom_size := 0.024) -> void:
	var c := Vector3(0, size.y * 0.46, 0)
	var h := Vector3(size.x * 0.80, size.y * 0.46, size.z * 0.80)
	var core := h * 0.74
	for i in 5:
		for k in 8:
			var at := func(u: int, v: int) -> Vector3:
				var a := PI * u / 5.0
				var b := TAU * v / 8.0
				var bump := 1.0 + 0.16 * sin(v * 2.4 + u * 1.7)
				return c + Vector3(sin(a) * cos(b) * core.x * bump, cos(a) * core.y, sin(a) * sin(b) * core.z * bump)
			var p: Array = [at.call(i, k), at.call(i, k + 1), at.call(i + 1, k + 1), at.call(i + 1, k)]
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				for e: int in t:
					var q: Vector3 = p[e]
					_v(s, q, ((q - c) / h).normalized(), dark.darkened(0.25).lerp(light, 0.22 * clampf(q.y / size.y, 0.0, 1.0)), 0.25 * q.y / size.y)
	leaves = int(leaves * 1.9)
	w *= 1.55
	for i in leaves + blooms:
		var y := r.randf_range(-0.75, 1.0) if i < leaves else r.randf_range(0.0, 1.0)
		var a := r.randf() * TAU
		var flat := sqrt(1.0 - y * y)
		var n := Vector3(flat * cos(a), y, flat * sin(a))
		var from := c + n * h * r.randf_range(0.80, 1.0)
		if i >= leaves:                                                # flowers: a little star of three
			from = c + n * h * 1.05 + n * long * 0.30
			for k in 3:
				var e := Vector3.UP.rotated(n, k * TAU / 3.0 + a) if absf(n.y) < 0.9 else Vector3.RIGHT.rotated(n, k * TAU / 3.0 + a)
				_leaf(s, from, from + (e + n * 0.5) * bloom_size, bloom_size * 0.5, bloom.darkened(0.12), bloom, 0.6, 0.7, (n + Vector3.UP * 0.5).normalized())
			continue
		var to := (n * 0.50 + Vector3(r.randf_range(-1.0, 1.0), upright * r.randf_range(0.3, 1.1) + 0.2, r.randf_range(-1.0, 1.0))).normalized()
		var lit := clampf(0.30 + 0.45 * (y * 0.5 + 0.5) + r.randf_range(-0.12, 0.30), 0.0, 1.0)
		_leaf(s, from, from + to * long * r.randf_range(0.7, 1.2), w, dark.lerp(light, lit * 0.6), dark.lerp(light, lit).lightened(0.08 * r.randf()), 0.2 + 0.3 * from.y / size.y, 0.4 + 0.4 * from.y / size.y, (n + Vector3.UP * 0.35).normalized())
