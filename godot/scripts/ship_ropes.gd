class_name ShipRopes
extends MeshInstance3D
## A ship's running rigging, drawn live: every Rope_<n>_<slack‰>_<radius mm>_A/_B marker pair in the model
## (see tools/blender/ship_rig.py) becomes a rope from one end to the other. The ends may sit on yards that brace
## round or sails that furl, so ropes always stay made fast. A rope slackens when its ends come closer than its
## working length (the lee brace and sheet hang in a curve, the weather ones pull straight), and slack rope
## sags under gravity, is pushed downwind and sways in the wind. Drawn as camera-facing ribbons in one mesh.

const SEG := 8
const HEMP := Color(0.46, 0.37, 0.24)

var _ropes: Array = []        # {a: Node3D, b: Node3D, rest: float, r: float, phase: float}
var _imm := ImmediateMesh.new()
var _mat: ShaderMaterial
var _model: Node3D
var _t := 0.0
var _frame := 0
var wind_dir := Vector3.ZERO  # world direction the wind blows toward, scaled by strength (set by the ship)
var static_mode := false      # moored ships in town: no sway, refreshed every few frames


func setup(model: Node3D, still := false) -> void:
	_model = model
	static_mode = still
	mesh = _imm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ToonMaterials.make(HEMP)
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
	if static_mode:
		rebuild()


func colour(c: Color) -> void: _mat.set_shader_parameter("albedo", c)


func rope_count() -> int:
	return _ropes.size()


func _process(delta: float) -> void:
	if _model == null:
		return
	_t += delta
	_frame += 1
	if static_mode and _frame % 8 != 0:
		return                 # moored ships: ropes hang still; only re-face them to the camera now and then
	rebuild()


func rebuild() -> void:
	_imm.clear_surfaces()
	if _ropes.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var inv := global_transform.affine_inverse()
	var basis_inv := global_basis.inverse()
	var down := basis_inv * Vector3.DOWN
	var wind_l := basis_inv * wind_dir
	var cam_l := inv * (cam.global_position if cam else global_position + Vector3(0, 50, 0))
	var gust := 0.6 + 0.4 * sin(_t * 0.7)
	var swaying := 0.0 if static_mode else 1.0
	_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := PackedVector3Array()
	pts.resize(SEG + 1)
	for rp in _ropes:
		var a: Vector3 = inv * (rp.a as Node3D).global_position
		var b: Vector3 = inv * (rp.b as Node3D).global_position
		var d := a.distance_to(b)
		var rest: float = rp.rest
		# slack: the sag of a rope of length `rest` hanging between ends `d` apart (parabola: rest ≈ d + 8 s² / 3 d)
		var sag := sqrt(maxf(0.0, 3.0 * d * (rest - d) / 8.0))
		sag = minf(sag, rest * 0.3) + d * 0.004
		var ph: float = rp.phase
		var sway := (sin(_t * 1.6 + ph) * 0.18 + sin(_t * 2.9 + ph * 1.7) * 0.07) * swaying
		var off := down * sag + wind_l * sag * 0.45 * gust + wind_l.cross(down).normalized() * sag * sway
		var c := (a + b) * 0.5 + off * 2.0
		for k in SEG + 1:
			var u := float(k) / SEG
			pts[k] = a * (1.0 - u) * (1.0 - u) + c * 2.0 * (1.0 - u) * u + b * u * u
		var w: float = rp.r * 1.1
		for k in SEG:
			var p0 := pts[k]
			var p1 := pts[k + 1]
			var along := p1 - p0
			var to_cam := cam_l - (p0 + p1) * 0.5
			var side := along.cross(to_cam).normalized() * w
			var nrm := to_cam.normalized()
			_imm.surface_set_normal(nrm)
			# clockwise as seen from the camera (Godot's front face)
			_imm.surface_add_vertex(p0 - side)
			_imm.surface_add_vertex(p1 + side)
			_imm.surface_add_vertex(p0 + side)
			_imm.surface_add_vertex(p0 - side)
			_imm.surface_add_vertex(p1 - side)
			_imm.surface_add_vertex(p1 + side)
	_imm.surface_end()
