class_name SailCloth
extends RefCounted
## Stage 2.36: the canvas of one sail as something to hold on to. How it bellies, ripples and shakes is worked out by the graphics card (shaders/toon_sail.gdshader);
## here is the same sum for the few places where a man has his hands and feet, from the same mesh and the same settings, so that he goes with the cloth as it swings.

const CELL := 0.6

var node: MeshInstance3D               # the sail
var _axis := 0                         # which way it bellies: 0 x (fore-and-aft), 2 z (square)
var _u := 1                            # the two axes it lies in
var _w := 2
var _tris := []                        # [a, b, c (in the plane), [belly a, b, c], [uv2 a, b, c]]
var _cells := {}                       # Vector2i -> which triangles
var _mat: ShaderMaterial
var skin := {}                         # RigSim's, on the captain's own ship
static var _read := {}                 # mesh -> [tris, cells]: once for all ships of a kind


static func of(sail: MeshInstance3D, square: bool) -> SailCloth:
	var c := SailCloth.new()
	c.node = sail
	c._mat = sail.get_active_material(0) as ShaderMaterial
	c._axis = 2 if square else 0
	c._u = 0 if square else 2
	c._w = 1
	if not _read.has(sail.mesh):
		var a := sail.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var tris := []
		var cells := {}
		for i in range(0, ix.size(), 3):
			var p: Array = [v[ix[i]], v[ix[i + 1]], v[ix[i + 2]]]
			var q: Array = p.map(func(e: Vector3) -> Vector2: return Vector2(e[c._u], e[c._w]))
			if absf((q[1] - q[0]).cross(q[2] - q[0])) < 1e-5: continue
			var r := Rect2(q[0], Vector2.ZERO).expand(q[1]).expand(q[2])
			for x in range(floori(r.position.x / CELL), floori(r.end.x / CELL) + 1):
				for y in range(floori(r.position.y / CELL), floori(r.end.y / CELL) + 1): cells.get_or_add(Vector2i(x, y), PackedInt32Array()).append(tris.size())
			tris.append([q[0], q[1], q[2], [p[0][c._axis], p[1][c._axis], p[2][c._axis]], [uv[ix[i]], uv[ix[i + 1]], uv[ix[i + 2]]] if not uv.is_empty() else [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]])
		_read[sail.mesh] = [tris, cells]
	c._tris = _read[sail.mesh][0]
	c._cells = _read[sail.mesh][1]
	return c


## The canvas over this place of its plane (in the sail's own measure), as it stands now: how far it bellies, or INF where there is none.
func belly(q: Vector2) -> float:
	for i: int in _cells.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), PackedInt32Array()):
		var t: Array = _tris[i]
		var d: float = (t[1] - t[0]).cross(t[2] - t[0])
		var b: float = (q - t[0]).cross(t[2] - t[0]) / d
		var c: float = (t[1] - t[0]).cross(q - t[0]) / d
		if b < -0.001 or c < -0.001 or b + c > 1.001: continue
		var a := 1.0 - b - c
		var x: float = t[3][0] * a + t[3][1] * b + t[3][2] * c
		var uv: Vector2 = t[4][0] * a + t[4][1] * b + t[4][2] * c
		return _wave(x, uv, q)
	return INF


## As it was cut: how far it bellies there, and the second map (x: how much it ripples, y: how fast it is held). x INF where there is no canvas.
func raw(q: Vector2) -> Vector3:
	for i: int in _cells.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), PackedInt32Array()):
		var t: Array = _tris[i]
		var d: float = (t[1] - t[0]).cross(t[2] - t[0])
		var b: float = (q - t[0]).cross(t[2] - t[0]) / d
		var c: float = (t[1] - t[0]).cross(q - t[0]) / d
		if b < -0.02 or c < -0.02 or b + c > 1.02: continue
		var a := 1.0 - b - c
		var uv: Vector2 = t[4][0] * a + t[4][1] * b + t[4][2] * c
		return Vector3(t[3][0] * a + t[3][1] * b + t[3][2] * c, uv.x, uv.y)
	return Vector3(INF, 0, 0)


func _told(what: String, otherwise: float) -> float:
	var v: Variant = _mat.get_shader_parameter(what) if _mat else null
	return float(v) if v != null else otherwise


## (as in the shader's vertex())
func _wave(x: float, uv: Vector2, q: Vector2) -> float:
	var fill := _told("fill", 1.0)
	var wind := _told("wind", 1.0)
	var flutter := _told("flutter", 0.0)
	var t := fposmod(Time.get_ticks_msec() / 1000.0, 3600.0) + _told("phase", 0.0)
	var pu := q.y if _axis == 0 else q.x                      # (U is up for a fore-and-aft sail, across for a square one)
	var pw := q.x if _axis == 0 else -q.y
	var sp := 2.8                       # (as in the shader)
	var ra := (0.03 + 0.05 * wind) * uv.x * absf(fill)
	var out := x * fill + (1.0 if _axis == 0 else -1.0) * ra * (sin(pu * 0.9 + pw * 0.6 - t * sp) + 0.5 * sin(pu * 0.4 - pw * 1.7 - t * sp * 1.3))
	if _axis == 2:                                            # (Stage 2.65: its head along the yard)
		var ch: Variant = _mat.get_shader_parameter("cap_head") if _mat else null
		if ch is Vector2 and ch.y > 1.5: out = lerpf(out, -0.02, smoothstep(0.90, 1.0, 1.0 - (ch.x - q.y) / ch.y))
	if skin.is_empty() and node.has_meta("skin"): skin = node.get_meta("skin")
	if not skin.is_empty(): out += (1.0 if _axis == 0 else -1.0) * RigSim.stands_off(skin, q)          # (Stage 2.68: where the weights of it are: rig_sim.gd)
	elif flutter > 0.01:
		var fa := flutter * 0.37 * (1.0 - uv.y)
		var pins: Variant = _mat.get_shader_parameter("pins") if _mat else null
		if pins is PackedVector4Array:
			for p: Vector4 in pins:
				if p.w > 0.5: fa *= smoothstep(0.0, 1.1, Vector2(p.x if _axis == 2 else p.z, p.y).distance_to(q))
		out += (1.0 if _axis == 0 else -1.0) * fa * (sin(pu * 0.85 + pw * 0.55 - t * 7.0) + 0.6 * sin(pu * 1.6 - pw * 0.45 - t * 11.0))
	return out


## The canvas nearest to a place, seen from `side`: [where, out from it, up along it], in the space of `to` (the ship's model); [] if there is none at that height.
## p: a place in the same space. The canvas is looked for straight through from it, and else inward along the sail at the same height.
func at(p: Vector3, to: Node3D, side: Vector3) -> Array:
	var x: Transform3D = to.global_transform.affine_inverse() * node.global_transform
	var l := x.affine_inverse() * p
	var q := Vector2(l[_u], l[_w])
	var b := belly(q)
	if b == INF:
		var mid := node.mesh.get_aabb().get_center()[_u]
		for k in range(1, 25):
			var e := Vector2(move_toward(q.x, mid, k * 0.25), q.y)
			b = belly(e)
			if b != INF:
				var out := move_toward(q.x, mid, (k - 1) * 0.25)          # (its very edge, or he would go down a slanting leech in steps)
				var in_ := e.x
				for j in 5:
					var half := (out + in_) * 0.5
					if belly(Vector2(half, q.y)) == INF: out = half
					else: in_ = half
				q = Vector2(move_toward(in_, mid, 0.12), q.y)
				if belly(q) == INF: q.x = in_
				b = belly(q)
				break
		if b == INF: return []
	var here := x * _v(q, b)
	const D := 0.18
	var bu := belly(q + Vector2(D, 0))
	var su := 1.0
	if bu == INF: bu = belly(q - Vector2(D, 0)); su = -1.0
	var bw := belly(q + Vector2(0, D))
	var sw := 1.0
	if bw == INF: bw = belly(q - Vector2(0, D)); sw = -1.0
	var du := (x * _v(q + Vector2(D * su, 0), bu if bu != INF else b) - here) * su
	var up := (x * _v(q + Vector2(0, D * sw), bw if bw != INF else b) - here) * sw
	var n := du.cross(up).normalized()
	if n.dot(side) < 0.0: n = -n
	return [here, n, up.normalized()]


func _v(q: Vector2, b: float) -> Vector3:
	var o := Vector3.ZERO
	o[_u] = q.x
	o[_w] = q.y
	o[_axis] = b
	return o
