class_name Harbours
## Harbour works for the port towns (Stage 1.29), built as procedural meshes that follow the ground:
##   quay(...)    a continuous quay wall traced along the shoreline itself (the coast-distance contour), stone or timber
##   jetty(...)   a stone mole or timber jetty running out from the shore, straight or curving
##   crane(...)   a treadwheel harbour crane (London, Antwerp, Hamburg)
##   moored(...)  a ship lying at the quay with her sails furled (decoration; the sea's traffic anchors offshore)
##   islet(...)   a rocky islet offshore (Algiers)
## Everything registers its footprint with World.add_obstacle so ships can't sail through it.

const TOP := 1.6                   # quay deck height (matches the cargo props and the pier)
const FOOT := -3.2                 # how deep the wall face runs

const STONE := {"top": Color(0.57, 0.54, 0.48), "face": Color(0.52, 0.49, 0.45), "edge": Color(0.48, 0.45, 0.405)}   # (Stage 1.82: the grey it had mostly shown while it was laid double)
const TIMBER := {"top": Color(0.475, 0.365, 0.245), "face": Color(0.33, 0.24, 0.16), "edge": Color(0.355, 0.26, 0.17)}


static func material() -> Material: return ToonMaterials.make(Color(1, 1, 1), true, false)


## The shoreline near a town, as runs of [point, seaward normal, t], from `t0` to `t1` metres along the coast from
## the shore point nearest `shore` (t > 0 toward `side`). The trace walks along the coast-distance contour (`at`
## metres off the coastline, negative = in the water), so the quay bends with the shore however it lies. It stops
## at cliffs and where the coast doubles back.
static func shore_runs(shore: Vector2, side: Vector2, t0: float, t1: float, step := 5.0, at := -1.5) -> Array:
	var q0 := _to_contour(shore, at)
	if q0 == Vector2.INF or q0.distance_to(shore) > 60.0:
		return []
	var halves: Array = []
	for sgn: float in [-1.0, 1.0]:
		var pts: Array = []
		var p := q0
		var t := 0.0
		var lim := absf(t0) if sgn < 0.0 else absf(t1)
		var prev_tan := Vector2.ZERO
		while t < lim:
			var g := _grad(p)
			if g == Vector2.ZERO: break
			var tan := Vector2(-g.y, g.x)
			if tan.dot(side) * sgn < 0.0: tan = -tan
			if prev_tan != Vector2.ZERO and tan.dot(prev_tan) < 0.5: break        # the coast turns sharply
			var q := _to_contour(p + tan * step, at)
			if q == Vector2.INF or q.distance_to(p) > step * 1.8: break
			t += q.distance_to(p)
			p = q
			prev_tan = tan
			var nrm := -_grad(q)
			if World.height_at(q.x - nrm.x * 9.0, q.y - nrm.y * 9.0) > 6.5: break    # a cliff
			pts.append([q, nrm, t * sgn])
		halves.append(pts)
	var run: Array = []
	var left: Array = halves[0]
	for i in range(left.size() - 1, -1, -1): run.append(left[i])
	var n0 := -_grad(q0)
	if n0 != Vector2.ZERO: run.append([q0, n0, 0.0])
	run.append_array(halves[1])
	if t0 > 0.0 or t1 < 0.0:
		run = run.filter(func(e: Array) -> bool: return float(e[2]) >= t0 and float(e[2]) <= t1)
	return [run] if run.size() >= 3 else []


## Signed distance to the coastline, positive inland (World.coast_distance is positive out at sea).
static func _sd(x: float, z: float) -> float:
	return -World.coast_distance(x, z)


static func _grad(p: Vector2) -> Vector2:
	var e := 3.0
	var g := Vector2(_sd(p.x + e, p.y) - _sd(p.x - e, p.y), _sd(p.x, p.y + e) - _sd(p.x, p.y - e))
	return g.normalized() if g.length() > 0.001 else Vector2.ZERO          # points inland


static func _to_contour(p: Vector2, at: float) -> Vector2:
	for i in 10:
		var d := _sd(p.x, p.y) - at
		if absf(d) < 0.3: return p
		var g := _grad(p)
		if g == Vector2.ZERO: return Vector2.INF
		p -= g * clampf(d, -12.0, 12.0)
	return p if absf(_sd(p.x, p.y) - at) < 2.0 else Vector2.INF


## A quay along a shore run: a deck `width` metres deep behind a wall face standing just off the waterline.
static func quay(run: Array, width: float, style: Dictionary, timber := false, dips := []) -> MeshInstance3D:
	if not dips.is_empty(): run = _finer(run)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := run.size()
	var fr: Array = []
	var bk: Array = []
	for i in n:
		var p: Vector2 = run[i][0]
		var nr: Vector2 = run[i][1]
		fr.append(p + nr * 1.0)
		bk.append(p - nr * width)
	for i in n - 1:
		var a: Vector2 = fr[i]
		var b: Vector2 = fr[i + 1]
		var c: Vector2 = bk[i + 1]
		var d: Vector2 = bk[i]
		if dips.is_empty(): _quad(st, _v(a, TOP), _v(b, TOP), _v(c, TOP), _v(d, TOP), style.top)
		else: for k in 8: _quad(st, _v(a.lerp(d, k / 8.0), TOP - 0.06), _v(b.lerp(c, k / 8.0), TOP - 0.06), _v(b.lerp(c, (k + 1) / 8.0), TOP - 0.06), _v(a.lerp(d, (k + 1) / 8.0), TOP - 0.06), style.top)          # (a little under the paving that is laid over it ashore)
		var na: Vector2 = run[i][1]
		var nb: Vector2 = run[i + 1][1]
		var seg := b - a
		if seg.length() > 0.01:
			var mid := (a + b) * 0.5 - (na + nb).normalized() * 1.2
			World.add_obstacle(mid, seg, seg.length() * 0.5 + 0.4, 2.4)
	QuayBrush.quay(st, run, width, style, timber)               # (Stage 2.52: its face, coping, corners, rings and stairs)
	var mi := _mesh(st)
	if not dips.is_empty(): _bend(mi, run, dips)
	return mi


## Stage 2.65: a stretch of the quay lies lower (QuayWorks.dips): the run in short steps, and what was built along it bent down.
static func _finer(run: Array) -> Array:
	var out: Array = []
	for i in run.size() - 1:
		for k in 5: out.append([(run[i][0] as Vector2).lerp(run[i + 1][0], k / 5.0), (run[i][1] as Vector2).lerp(run[i + 1][1], k / 5.0).normalized(), lerpf(run[i][2], run[i + 1][2], k / 5.0)])
	out.append(run[-1])
	return out


static func _bend(mi: MeshInstance3D, run: Array, dips: Array) -> void:
	var arr := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in v.size():
		if v[i].y < -0.6: continue
		var q := Vector2(v[i].x + mi.position.x, v[i].z + mi.position.z)
		var best := 0
		var bd := INF
		for k in run.size():
			var d := (run[k][0] as Vector2).distance_squared_to(q)
			if d < bd:
				bd = d
				best = k
		var off := q - (run[best][0] as Vector2)
		var t: float = float(run[best][2])
		if best > 0 and best < run.size() - 1:
			var ab: Vector2 = (run[best + 1][0] as Vector2) - run[best - 1][0]
			t += off.dot(ab) / maxf(0.01, ab.length_squared()) * (float(run[best + 1][2]) - float(run[best - 1][2]))
		v[i].y -= QuayWorks.dip_at(dips, t, -off.dot(run[best][1])) * clampf((v[i].y + 0.6) / 2.2, 0.0, 1.0)
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = m


## A mole or jetty from `start` heading `dir`, `length` long and `width` wide; `bend` turns it (radians over its
## length). Timber jetties stand on piles. Returns [mesh, end point, end direction].
static func jetty(start: Vector2, dir: Vector2, length: float, width: float, style: Dictionary, bend := 0.0, timber := false, top := TOP) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(2, int(length / 4.0))
	var pts: Array = []
	var dirs: Array = []
	var p := start
	var d := dir.normalized()
	for i in steps + 1:
		pts.append(p)
		dirs.append(d)
		if i < steps:
			p += d * (length / steps)
			d = d.rotated(bend / steps)
	var hw := width * 0.5
	var foot := FOOT if not timber else top - 0.5
	var left: Array = []
	var right: Array = []
	for i in steps:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var la: Vector2 = a + Vector2(-dirs[i].y, dirs[i].x) * hw
		var ra: Vector2 = a - Vector2(-dirs[i].y, dirs[i].x) * hw
		var lb: Vector2 = b + Vector2(-dirs[i + 1].y, dirs[i + 1].x) * hw
		var rb: Vector2 = b - Vector2(-dirs[i + 1].y, dirs[i + 1].x) * hw
		_quad(st, _v(ra, top), _v(rb, top), _v(lb, top), _v(la, top), style.top)
		if i == 0: left.append(la); right.append(ra)
		left.append(lb); right.append(rb)
		if timber:
			_quad(st, _v(lb, top), _v(la, top), _v(la, foot), _v(lb, foot), style.face)
			_quad(st, _v(ra, top), _v(rb, top), _v(rb, foot), _v(ra, foot), style.face)
			for s: Vector2 in [la, ra]:
				_post(st, s, 0.22, FOOT, top + 0.1, style.face)
		World.add_obstacle((a + b) * 0.5, b - a, a.distance_to(b) * 0.5 + 0.4, hw + 0.6)
	# the head
	var e: Vector2 = pts[-1]
	var ed: Vector2 = dirs[-1]
	var el := e + Vector2(-ed.y, ed.x) * hw
	var er := e - Vector2(-ed.y, ed.x) * hw
	if timber: _quad(st, _v(el, top), _v(er, top), _v(er, foot), _v(el, foot), style.face)
	else:                                                       # (Stage 2.52: of the same stones as the quay)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%.0v" % start)
		var c1 := Color(0.60, 0.565, 0.50)
		var c2 := Color(0.64, 0.61, 0.55)
		var in_ := minf(0.8, hw * 0.24)
		for e_: Array in [[left, 1.0], [right, -1.0], [[el, er], 1.0]]:
			var l: Array = e_[0]
			var sg: float = e_[1]
			if (((l[1] as Vector2) - l[0]).orthogonal() * sg).dot((l[0] as Vector2) - (start if l.size() > 2 else e - ed)) < 0.0: sg = -sg
			QuayBrush.face(st, l, sg, c1, rng, false)
			QuayBrush.coping(st, l, sg, in_, c2, rng, false)
	if timber:
		_post(st, e, 0.3, FOOT, top + 0.1, style.face)
	return [_mesh(st), e, ed]


## A wooden treadwheel crane on the quay, its jib reaching out over the water (`out`).
static func crane(pos: Vector2, out: Vector2) -> Node3D:
	var root := Node3D.new()
	var y := maxf(World.height_at(pos.x, pos.y), TOP)
	root.position = Vector3(pos.x, y, pos.y)
	root.rotation.y = atan2(out.x, out.y)
	var wood := ToonMaterials.make(Color(0.42, 0.3, 0.19), false, true)
	var dark := ToonMaterials.make(Color(0.3, 0.21, 0.13), false, true)
	var roof := ToonMaterials.make(Color(0.36, 0.26, 0.2), false, true)
	root.set_meta("solid", [AABB(Vector3(-2.2, -0.3, -2.2), Vector3(4.4, 6.5, 4.4))])          # (Stage 2.76: for the town one walks in)
	_box(root, Vector3(4.4, 1.0, 4.4), Vector3(0, 0.5, 0), dark)                 # plinth
	_box(root, Vector3(4.0, 5.2, 4.0), Vector3(0, 3.6, 0), wood)                 # the wheel house
	var r := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(4.6, 2.2, 4.6)
	r.mesh = pm
	r.material_override = roof
	r.position = Vector3(0, 7.3, 0)
	root.add_child(r)
	var jib := _box(root, Vector3(0.45, 0.45, 8.0), Vector3(0, 7.6, 4.2), dark)    # the jib over the water
	jib.rotation.x = -0.32
	_box(root, Vector3(0.06, 6.2, 0.06), Vector3(0, 6.0, 7.8), dark)            # the fall, hanging
	_box(root, Vector3(0.7, 0.5, 0.7), Vector3(0, 2.8, 7.8), wood)              # a bale on the hook
	return root


static func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


## A ship lying alongside, sails furled, under her nation's colours.
static func moored(type_id: String, nation: String, pos: Vector2, heading: float, obstacle := true) -> Node3D:
	var node := Node3D.new()
	var model := (load(Ship.model_path(type_id)) as PackedScene).instantiate() as Node3D
	node.add_child(model)
	ToonMaterials.apply(model)
	ShipGuns.arm(model, Guns.fit_out({"type": type_id, "uid": int(pos.x * 7.0 + pos.y * 13.0)}))
	for piv: Node3D in model.find_children("Pivot_*", "", true, false):
		var sm := piv.find_child("Sail_" + String(piv.name).substr(6), false, false) as Node3D
		if sm: sm.scale = Vector3(1.0, 0.12, 1.0)
	var flags: Dictionary = preload("res://scripts/npc_ships.gd").FLAGS
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var nm := String(mi.name)
		if nm.begins_with("Pennant"):
			mi.visible = false
		elif (nm == "Flag" or nm == "Ensign") and not flags.has(nation) and nation != "Portugal":
			mi.visible = false                     # (Stage 1.34) no flag drawn for this nation yet
		elif (nm == "Flag" or nm == "Ensign") and flags.has(nation):
			var m := mi.get_surface_override_material(0)
			if m:
				m = m.duplicate()
				(m as ShaderMaterial).set_shader_parameter("albedo_texture", flags[nation])
				mi.set_surface_override_material(0, m)
		elif nm.begins_with("Sail") and nation != "Portugal":
			var sm2 := mi.get_surface_override_material(0)
			if sm2 is ShaderMaterial and String(World.ships[type_id].get("sail_mark", "christ")) == "christ":
				sm2 = sm2.duplicate()
				sm2.set_shader_parameter("use_texture", false)
				sm2.set_shader_parameter("albedo", Color(0.93, 0.89, 0.80))
				mi.set_surface_override_material(0, sm2)
	for oar: Node3D in model.find_children("Oar_*", "", true, false):
		oar.visible = false
	node.position = Vector3(pos.x, -0.35, pos.y)
	node.rotation.y = heading
	var st: Dictionary = World.ships[type_id]
	if obstacle: World.add_obstacle(pos, Vector2(-sin(heading), -cos(heading)), float(st.length) * 0.5, float(st.beam) * 0.5 + 0.5)
	return node


## A low rocky islet: a cluster of big rocks (Algiers' islets before the Spanish fort).
static func islet(pos: Vector2, r: float, rng: RandomNumberGenerator) -> Array:
	var xfs: Array = []
	for k in 7:
		var a := rng.randf() * TAU
		var q := pos + Vector2(cos(a), sin(a)) * rng.randf_range(0.0, r * 0.6)
		var s := rng.randf_range(r * 0.16, r * 0.3)
		xfs.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.25, 0.42), s)), Vector3(q.x, -0.8, q.y)))
	World.add_obstacle(pos, Vector2(1, 0), r * 0.9, r * 0.9)
	return xfs


# ------------------------------------------------------------------ mesh helpers
static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	# Stage 1.82: once only. It had been laid twice, once facing each way, in the same place; the toon material draws both
	# sides of everything anyway, so the two fought over every pixel and the deck flickered in stripes as the camera turned.
	var nrm := -(b - a).cross(d - a).normalized()      # Godot's front faces wind clockwise
	st.set_color(col)
	if nrm.y < -0.5:                                    # (what is walked on faces up, whichever way round it was given)
		nrm = -nrm
		var t := b
		b = d
		d = t
	st.set_normal(nrm)
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)


static func _post(st: SurfaceTool, p: Vector2, r: float, y0: float, y1: float, col: Color) -> void:
	var c := [p + Vector2(-r, -r), p + Vector2(r, -r), p + Vector2(r, r), p + Vector2(-r, r)]
	for i in 4:
		var a: Vector2 = c[i]
		var b: Vector2 = c[(i + 1) % 4]
		_quad(st, _v(a, y1), _v(b, y1), _v(b, y0), _v(a, y0), col)
	_quad(st, _v(c[0], y1), _v(c[1], y1), _v(c[2], y1), _v(c[3], y1), col)


static func _mesh(st: SurfaceTool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := st.commit()
	mi.mesh = m
	mi.material_override = material()
	# re-centre on its geometry so the town view distance culls it by where it really is
	var aabb := m.get_aabb()
	var c := aabb.get_center()
	var shifted := ArrayMesh.new()
	var arr := m.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i] -= Vector3(c.x, 0, c.z)
	arr[Mesh.ARRAY_VERTEX] = verts
	shifted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = shifted
	mi.position = Vector3(c.x, 0, c.z)
	return mi
