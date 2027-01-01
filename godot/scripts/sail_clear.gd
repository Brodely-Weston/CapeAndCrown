class_name SailClear
## Stage 2.59: canvas, masts and ropes out of each other's way. A sail is held to its own side of whatever stands beside it: a mast, a shroud, a stay. Where the cloth would go through,
## it lies against it in a fold, as canvas does that is pressed on a shroud, and not only at that one point but a little way to either side, so that no rope shows through between two
## corners of the cloth. (Till now each corner of the canvas was pushed out of the nearest side of a rope, one this way and the next that way.) The graphics card does it
## (shaders/toon_sail.gdshader); here is only which ropes and masts are near, worked out when a yard has swung or a sail been taken in. The running ropes give way to the canvas: ship_ropes.gd.

const MOST := 16
const STEEP := 0.8          # how steeply the cloth falls away from what it lies against
const PUSH := 1.4           # and no farther than this

static var _of := {}        # path of a model -> its lines
static var _flat := {}      # mesh -> how far apart the corners of the cloth are


## The masts, shrouds and stays of a ship (Line_<n>_<radius mm>_<group>_A/_B in her model): [{A, B (in her own space), r, group}].
static func lines(model: Node3D, path := "") -> Array:
	if path != "" and _of.has(path): return _of[path]
	var ends := {}
	for e: Node3D in model.find_children("Line_*", "", true, false):
		var parts := String(e.name).split("_")
		if parts.size() < 5: continue
		var key := "_".join(parts.slice(0, 4))
		var d: Dictionary = ends.get(key, {"r": float(parts[2]) / 1000.0, "group": parts[3]})
		d[parts[4]] = _in(model, e)
		ends[key] = d
	var out: Array = ends.values().filter(func(d: Dictionary) -> bool: return d.has("A") and d.has("B"))
	if path != "": _of[path] = out
	return out


static func _in(model: Node3D, e: Node3D) -> Vector3:
	var t := e.transform
	var p: Node = e.get_parent()
	while p != model and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t.origin


static func spacing(mesh: Mesh) -> float:
	if not _flat.has(mesh):
		var b := mesh.get_aabb().size
		var n := maxi(1, mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 6)
		_flat[mesh] = clampf(sqrt(maxf(b.x, b.z) * b.y / n) * 1.05, 0.15, 0.9)
	return _flat[mesh]


## What this sail has to be kept off: [[a, b (in the sail's space), how far, which side it is on (1: the side the sail bellies to)], ...], the nearest first.
## s: {sail, square, aabb}; to_sail: from the ship's space to the sail's. gone: groups of shrouds that are cast off ("MainL").
static func near(s: Dictionary, all: Array, to_sail: Transform3D, gone := {}) -> Array:
	var bb: AABB = s.aabb
	var ax := 2 if s.square else 0
	var u := 0 if s.square else 2
	var fwd := -1.0 if s.square else 1.0                              # (billow_axis: -z for a square sail, +x for a fore-and-aft one)
	var deep := maxf(maxf(absf(bb.position[ax]), absf(bb.end[ax])), 0.5) + 0.5
	var room := bb
	room.position[ax] = -deep
	room.size[ax] = deep * 2.0
	var mid := bb.get_center()
	var out: Array = []
	var sides: Dictionary = s.get_or_add("sides", {})
	for i in all.size():
		var ln: Dictionary = all[i]
		if gone.has(ln.group): continue
		if s.get("sprit", false) and ln.group == "sprit": continue                    # (Stage 2.76: a spritsail hangs under the bowsprit and before it. That had been taken for a post in its way: it poked a spike into the canvas as soon as the yard was braced round)
		var a: Vector3 = to_sail * (ln.A as Vector3)
		var b: Vector3 = to_sail * (ln.B as Vector3)
		if not room.grow(float(ln.r) + 0.3).intersects_segment(a, b): continue
		if ln.group == "top" and (a.y < bb.position.y + 0.6 or a.y > bb.end.y - 0.6): continue          # (a top that the foot of the topsail stands just over)
		# which side of the canvas it passes on, over the part of it that is beside the sail
		var sum := 0.0
		var n := 0
		for k in 13:
			var p := a.lerp(b, k / 12.0)
			if p[u] > bb.position[u] and p[u] < bb.end[u] and p.y > bb.position.y and p.y < bb.end.y:
				sum += p[ax] * fwd
				n += 1
		var m := sum / maxf(1.0, n) if n > 0 else (a.lerp(b, 0.5))[ax] * fwd
		var side: float = sides.get(i, 0.0)
		if s.square:
			if side == 0.0: side = _side(s, ln, u, ax, fwd)                # (however far her yards are braced round, the shrouds stay behind the sail and the stays before it)
			if absf(side) != 1.0:
				sides[i] = side
				side = 1.0 if m > 0.0 else -1.0
		elif side == 0.0 or absf(m) > 0.35: side = 1.0 if m > 0.0 else -1.0
		if absf(sides.get(i, 1.0)) == 1.0: sides[i] = side
		if s.square and side > 0.0 and (_beside(bb, a, u) or _beside(bb, b, u)): continue          # (a stay made fast to the mast behind the very middle of a sail: it can only go through)
		if Vector2(a[u] - b[u], a.y - b.y).length() < 0.4 and absf(a[ax] - b[ax]) > 0.4:          # (it points at the canvas: what counts is the end that is nearest)
			var tip := (minf(a[ax] * fwd, b[ax] * fwd) if side > 0.0 else maxf(a[ax] * fwd, b[ax] * fwd)) * fwd
			a[ax] = tip
			b[ax] = tip
		var d := absf(m) + Vector2(mid[u], mid.y).distance_to(Vector2(a.lerp(b, 0.5)[u], a.lerp(b, 0.5).y)) * 0.05
		out.append([d, a, b, float(ln.r) + 0.05, side])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return out.slice(0, MOST)


static func _beside(bb: AABB, p: Vector3, u: int) -> bool:
	return p[u] > bb.position[u] and p[u] < bb.end[u] and p.y > bb.position.y + bb.size.y * 0.1 and p.y < bb.end.y - bb.size.y * 0.1


static func _side(s: Dictionary, ln: Dictionary, u: int, ax: int, fwd: float) -> float:
	var piv: Node3D = s.pivot
	var t := Transform3D(Basis(Vector3.RIGHT, piv.rotation.x).scaled(piv.scale), piv.position) * Transform3D(Basis.IDENTITY, Vector3((s.sail as Node3D).position.x, (s.sail as Node3D).position.y, 0.0))
	var p: Node = piv.get_parent()
	while p is Node3D and not (p as Node3D).has_meta("ship_model") and p.find_child("Hull", false, false) == null:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	var inv := t.affine_inverse()
	var a: Vector3 = inv * (ln.A as Vector3)
	var b: Vector3 = inv * (ln.B as Vector3)
	var bb: AABB = s.aabb
	var sum := 0.0
	var n := 0
	for k in 25:
		var q := a.lerp(b, k / 24.0)
		if q.y > bb.position.y and q.y < bb.end.y:
			sum += q[ax] * fwd
			n += 1
	var m: float = sum / n if n > 0 else a.lerp(b, 0.5)[ax] * fwd
	return 0.5 if absf(m) < 0.12 else (1.0 if m > 0.0 else -1.0)


## How far the yard has to hang off for its head, which is laced to it, to clear what stands beside it (the parrel gives so much): along the way the sail bellies, metres.
static func hang_off(s: Dictionary, picked: Array) -> float:
	var bb: AABB = s.aabb
	var ax := 2 if s.square else 0
	var u := 0 if s.square else 2
	var fwd := -1.0 if s.square else 1.0
	var most := 0.0
	var least := 0.0
	for p: Array in picked:
		var a: Vector3 = p[1]
		var b: Vector3 = p[2]
		for k in 5:
			var y := bb.end.y - 0.12 * k * bb.size.y * 0.5
			if absf(b.y - a.y) < 0.01: continue
			var h := (y - a.y) / (b.y - a.y)
			if h < 0.0 or h > 1.0: continue
			var q := a.lerp(b, h)
			if q[u] < bb.position[u] - 0.1 or q[u] > bb.end[u] + 0.1: continue
			var over: float = -(q[ax] * fwd - p[4] * p[3]) * p[4] * (1.0 - 0.2 * k)
			if over > 0.0:
				if p[4] < 0.0: most = maxf(most, over)
				else: least = maxf(least, over)
	return clampf(most - least, -0.3, 0.45)


## ... told to its material.
static func tell(s: Dictionary, picked: Array) -> void:
	var ca := PackedVector4Array()
	var cb := PackedVector4Array()
	ca.resize(MOST)
	cb.resize(MOST)
	for i in picked.size():
		var p: Array = picked[i]
		ca[i] = Vector4(p[1].x, p[1].y, p[1].z, p[3])
		cb[i] = Vector4(p[2].x, p[2].y, p[2].z, p[4])
	var m: ShaderMaterial = s.mat
	m.set_shader_parameter("cap_a", ca)
	m.set_shader_parameter("cap_b", cb)
	m.set_shader_parameter("cap_count", picked.size())
	var bb: AABB = s.aabb
	m.set_shader_parameter("cap_head", Vector2(bb.end.y, bb.size.y))
	m.set_shader_parameter("cap_flat", spacing((s.sail as MeshInstance3D).mesh))


## How far a corner of the cloth may give way: not where it is laced to its yard.
static func give(v: Vector3, uv2: Vector2, square: bool, bb: AABB) -> float:
	return smoothstep(0.0, 0.07 * bb.size.y, bb.end.y - v.y) if square else clampf(maxf(uv2.x, 1.0 - uv2.y) * 8.0, 0.0, 1.0)


## All of it, for one sail of a ship: when her yard has swung, a sail been taken in or a shroud cast off (and else nothing is done). -> whether it was.
static func mind(s: Dictionary, model: Node3D, all: Array, gone := {}) -> bool:
	if s.mat == null: return false
	if not model.has_meta("ship_model"): model.set_meta("ship_model", true)          # (Stage 2.68: _side goes no farther up than this. It had taken in where the ship lay in the world and how she headed, and so a sail could find itself on the wrong side of its own mast)
	var node: MeshInstance3D = s.sail
	var piv: Node3D = s.pivot
	var stands := Vector4(piv.rotation.y, node.scale.y, node.position.x, hash(gone.keys()) % 9973)
	var had: Vector4 = s.get("stood", Vector4.INF)
	if absf(stands.x - had.x) < 0.004 and absf(stands.y - had.y) < 0.004 and absf(stands.z - had.z) < 0.01 and stands.w == had.w: return false
	s.stood = stands
	var ax := 2 if s.square else 0
	var fwd := -1.0 if s.square else 1.0
	var rest := node.position
	if s.square: rest.z = 0.0
	var to_sail := (piv.global_transform * Transform3D(node.basis, rest)).affine_inverse() * model.global_transform
	var picked := near(s, all, to_sail, gone)
	if s.square and s.get("hangs", true):
		var h := hang_off(s, picked)
		for p: Array in picked:
			p[1][ax] -= h * fwd
			p[2][ax] -= h * fwd
		node.position.z = h * fwd
		if s.yard: (s.yard as Node3D).position.z = float(s.get_or_add("yard_z", (s.yard as Node3D).position.z)) + h * fwd
	tell(s, picked)
	s.picked = picked
	_corners(s, picked)
	return true


## Stage 2.65: where the canvas is held off by a shroud its corners go with it, and so do the ropes made fast there; and there it does not flap.
static func _corners(s: Dictionary, picked: Array) -> void:
	var node: MeshInstance3D = s.sail
	if not s.has("corners"):
		s.corners = []
		for c in node.get_children():
			var n := String(c.name)
			if n.begins_with("Clew") or n.begins_with("Rope_"): s.corners.append([c, (c as Node3D).position])
	var flat := spacing(node.mesh)
	var pins := PackedVector4Array()
	for e: Array in s.corners:
		if not is_instance_valid(e[0]): continue
		var v: Vector3 = e[1]
		if String((e[0] as Node3D).name).begins_with("Clew") and pins.size() < 4: pins.append(Vector4(v.x, v.y, v.z, 1.0))
		(e[0] as Node3D).position = held(v, 1.0, s.square, picked, flat)
	pins.resize(4)
	(s.mat as ShaderMaterial).set_shader_parameter("pins", pins)


## (as in the shader: for the tests, and for whoever lays a hand on the canvas) A corner of the cloth, held to its side. free: how far it may move (0 along a yard).
static func held(v: Vector3, free: float, square: bool, picked: Array, flat: float) -> Vector3:
	var ax := 2 if square else 0
	var fwd := -1.0 if square else 1.0
	var u := 0 if square else 2
	var s := v[ax] * fwd
	var q := Vector2(v[u], v.y)
	for p: Array in picked:
		var a := Vector2(p[1][u], p[1].y)
		var ba := Vector2(p[2][u], p[2].y) - a
		var h := clampf((q - a).dot(ba) / maxf(ba.length_squared(), 1e-6), 0.0, 1.0)
		var off := q.distance_to(a + ba * h)
		var at: float = lerpf(p[1][ax], p[2][ax], h) * fwd
		var lim: float = at - p[4] * (p[3] - STEEP * maxf(0.0, off - flat - p[3]))
		var over: float = (s - lim) * p[4]
		if over > 0.0 and over < PUSH * 1.5: s -= p[4] * minf(over, PUSH) * free
	v[ax] = s * fwd
	return v
