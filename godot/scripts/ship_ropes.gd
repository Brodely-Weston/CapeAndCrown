class_name ShipRopes
extends MeshInstance3D
## A ship's running rigging, drawn live: every Rope_<n>_<slack‰>_<radius mm>_A/_B marker pair in the model
## (see tools/blender/ship_rig.py) becomes a rope from one end to the other. The ends may sit on yards that brace
## round or sails that furl, so ropes always stay made fast. A rope slackens when its ends come closer than its
## working length (the lee brace and sheet hang in a curve, the weather ones pull straight), and slack rope
## sags under gravity, is pushed downwind and sways in the wind. Drawn as camera-facing ribbons in one mesh.
## Stage 2.27: the ribbons are shaped by shaders/rope.gdshader; only where the ends are made fast is worked out here, and only when a yard, a sail or
## whatever else carries them has moved (every rope of every ship near by was built anew each frame).

const SEG := 8
const HEMP := Color(0.46, 0.37, 0.24)

var _ropes: Array = []        # {a: Node3D, b: Node3D, rest: float, r: float, phase: float}
var _img: Image               # the ends, for the shader
var _tex: ImageTexture
var _movers: Array = []       # the nodes between the ropes' ends and the ship that may move
var _stood: Array = []        # where they stood when the ends were last worked out
var _mat: ShaderMaterial
var _model: Node3D
var _t := 0.0
var _frame := 0
var wind_dir := Vector3.ZERO  # world direction the wind blows toward, scaled by strength (set by the ship)
var static_mode := false      # moored ships in town: no sway, refreshed every few frames


func setup(model: Node3D, still := false) -> void:
	_model = model
	static_mode = still
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/rope.gdshader")
	_mat.set_shader_parameter("albedo", HEMP)
	material_override = _mat
	var ends := {}
	for n: Node3D in model.find_children("Rope_*", "", true, false):
		var nm := String(n.name)
		var parts := nm.split("_")
		if parts.size() < 5:
			continue
		var key := "_".join(parts.slice(0, 4))
		var e: Dictionary = ends.get(key, {"slack": float(parts[2]) / 1000.0, "r": float(parts[3]) / 1000.0})
		e[parts[4]] = n
		ends[key] = e
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for key in ends:
		var e: Dictionary = ends[key]
		if not (e.has("A") and e.has("B")):
			continue
		var d := (e.A as Node3D).global_position.distance_to((e.B as Node3D).global_position)
		# the marker's slack (‰ of length) is scaled down: a few tenths of a percent already hangs a visible curve
		_ropes.append({"a": e.A, "b": e.B, "rest": d * (1.0 + float(e.slack) * 0.2), "r": maxf(0.018, float(e.r)), "phase": rng.randf() * TAU})
	if _ropes.is_empty(): return
	var known := {}
	for rp in _ropes:
		for e: Node3D in [rp.a, rp.b]:
			var n: Node = e
			while n is Node3D and n != model:
				if not known.has(n):
					known[n] = true
					_movers.append(n)
					_stood.append(Transform3D())
				n = n.get_parent()
	_img = Image.create_empty(_ropes.size(), 3, false, Image.FORMAT_RGBAF)
	for i in _ropes.size(): _img.set_pixel(i, 2, Color(float(_ropes[i].phase), 0, 0, 0))
	_mat.set_shader_parameter("swaying", 0.0 if static_mode else 1.0)
	mesh = _ribbons(_ropes.size())
	rebuild()


static var _shared := {}      # number of ropes -> the ribbons, which are the same for every ship with so many

static func _ribbons(n: int) -> ArrayMesh:
	if _shared.has(n): return _shared[n]
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for i in n:
		for k in SEG + 1:
			var at := v.size()
			v.append(Vector3(i, float(k) / SEG, -1.0))
			v.append(Vector3(i, float(k) / SEG, 1.0))
			if k < SEG: ix.append_array([at, at + 3, at + 1, at, at + 2, at + 3])          # (clockwise as seen from the camera: Godot's front face)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_shared[n] = m
	return m


func colour(c: Color) -> void: _mat.set_shader_parameter("albedo", c)


func rope_count() -> int:
	return _ropes.size()


func _process(delta: float) -> void:
	if _model == null:
		return
	_t += delta
	_frame += 1
	if not static_mode or _frame % 8 == 0:
		for i in _movers.size():
			if not (_movers[i] as Node3D).transform.is_equal_approx(_stood[i]):
				rebuild()
				break
	# which way is down, and downwind, in the ship's own space
	var inv := global_basis.inverse()
	_mat.set_shader_parameter("down", inv * Vector3.DOWN)
	if static_mode: return
	_mat.set_shader_parameter("wind_l", inv * wind_dir)
	_mat.set_shader_parameter("rope_t", _t)


## Where the ends are now.
func rebuild() -> void:
	if _ropes.is_empty():
		return
	for i in _movers.size(): _stood[i] = (_movers[i] as Node3D).transform
	var inv := global_transform.affine_inverse()
	var box := AABB()
	for i in _ropes.size():
		var rp: Dictionary = _ropes[i]
		var a: Vector3 = inv * (rp.a as Node3D).global_position
		var b: Vector3 = inv * (rp.b as Node3D).global_position
		_img.set_pixel(i, 0, Color(a.x, a.y, a.z, rp.rest))
		_img.set_pixel(i, 1, Color(b.x, b.y, b.z, rp.r))
		if i == 0: box = AABB(a, Vector3.ZERO)
		box = box.expand(a).expand(b)
	if _tex == null:
		_tex = ImageTexture.create_from_image(_img)
		_mat.set_shader_parameter("ends", _tex)
	else: _tex.update(_img)
	custom_aabb = box.grow(3.0)
