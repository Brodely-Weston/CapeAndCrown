class_name BowSpray
extends MultiMeshInstance3D
## Stage 2.84: the splash under a ship's forefoot when her bow comes down after going over a wave. Ships say when (Ship._slam, NpcShips); this keeps the last few blows and the
## graphics card does the rest (shaders/bow_spray.gdshader). With no blow going on nothing is drawn, and nothing reckoned. One of these to the sea.

const SLOTS := 6
const EACH := 260
const LASTS := 3.4
const SEEN := 320.0
const FALL := 0.62                # m/s at which bow and water have to meet for a splash

static var at_sea: BowSpray
static var day := 1.0
var mat := ShaderMaterial.new()
var blows := 0                    # (tests)
var _a := PackedVector4Array()
var _b := PackedVector4Array()
var _y := PackedFloat32Array()
var _at: Array = []               # where, in the world
var _next := 0
var _left := 0.0


func _ready() -> void:
	at_sea = self
	mat.shader = preload("res://shaders/bow_spray.gdshader")
	World.set_wave_maps(mat)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = q
	multimesh.instance_count = SLOTS * EACH
	for i in SLOTS * EACH: multimesh.set_instance_transform(i, Transform3D())
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-400, -20, -400), Vector3(800, 60, 800))
	_a.resize(SLOTS)
	_b.resize(SLOTS)
	_y.resize(SLOTS)
	_at.resize(SLOTS)
	_at.fill(Vector2.ZERO)
	visible = false


func _exit_tree() -> void:
	if at_sea == self: at_sea = null


## Her stem strikes the water there, going that way so fast. hard: 0..1.5
static func burst(stem: Vector3, fwd: Vector3, half: float, speed: float, hard: float) -> void:
	if at_sea == null or not at_sea.is_inside_tree(): return
	var cam := at_sea.get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(stem) > SEEN: return
	at_sea._add(stem, fwd, half, speed, hard)


## Has her bow come down on the water just now? deep: how far the sea stands over where her forefoot rides; s: what was known of her a moment ago (kept here between calls).
## Returns how hard, or 0. It is at its hardest when the sea comes up at her fastest: that is when the sheets fly.
static func slam(s: Dictionary, deep: float, speed: float, delta: float) -> float:
	var rate: float = (deep - float(s.get("deep", deep))) / maxf(delta, 0.001)
	s.deep = deep
	var was: float = s.get("rate", 0.0)
	rate = lerpf(was, clampf(rate, -8.0, 8.0), minf(1.0, delta * 10.0))
	s.rate = rate
	s.rest = float(s.get("rest", 1.0)) - delta
	s.peak = maxf(float(s.get("peak", 0.0)) * exp(-delta * 0.5), rate)
	if rate >= was or was < FALL or float(s.rest) > 0.0 or speed < 1.5 or rate < float(s.peak) * 0.7: return 0.0
	s.rest = 1.1
	return clampf((was - FALL) * 0.36 + 0.24, 0.0, 1.5) * clampf(0.45 + speed * 0.06, 0.0, 1.2)


func _add(stem: Vector3, fwd: Vector3, half: float, speed: float, hard: float) -> void:
	_at[_next] = Vector2(stem.x, stem.z)
	_y[_next] = stem.y
	var f := Vector2(fwd.x, fwd.z).normalized()
	_a[_next] = Vector4(0, 0, f.x, f.y)
	_b[_next] = Vector4(0.0, clampf(hard, 0.1, 1.5), half, clampf(speed, 0.0, 16.0))
	_next = (_next + 1) % SLOTS
	_left = LASTS
	blows += 1


func _process(delta: float) -> void:
	visible = _left > 0.0
	if not visible: return
	_left -= delta
	var cam := get_viewport().get_camera_3d()
	var o := cam.global_position.snapped(Vector3.ONE * 8.0) if cam else Vector3.ZERO
	global_position = Vector3(o.x, 0.0, o.z)
	for i in SLOTS:
		_b[i].x += delta
		if _b[i].x > LASTS: _b[i].y = 0.0
		_a[i].x = _at[i].x - o.x
		_a[i].y = _at[i].y - o.z
	mat.set_shader_parameter("blow_a", _a)
	mat.set_shader_parameter("blow_b", _b)
	mat.set_shader_parameter("blow_y", _y)
	mat.set_shader_parameter("day", day)
	World.set_waves(mat, o.x, o.z)
