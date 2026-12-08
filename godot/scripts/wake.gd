extends MeshInstance3D
## Foam wake trailing behind a ship: a ribbon that widens and fades as it ages, riding the waves.

@export var ship_path: NodePath
@export var lifetime := 7.0
var ship: Ship
var _pts: Array = []
var _t := 0.0
var _imm := ImmediateMesh.new()


func _ready() -> void:
	ship = get_node(ship_path) as Ship
	mesh = _imm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/wake.gdshader")
	m.set_shader_parameter("foam_tex", load("res://assets/textures/foam_noise.png"))
	m.render_priority = 2
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0


func _process(delta: float) -> void:
	_t += delta
	for q in _pts:
		q.age += delta
	while not _pts.is_empty() and _pts[-1].age > lifetime:
		_pts.pop_back()
	if absf(ship.speed) > 1.0 and _t > 0.12:
		_t = 0.0
		var f := ship.forward()
		var stern := ship.position - f * ship.length * 0.45
		_pts.push_front({"p": Vector2(stern.x, stern.z), "age": 0.0, "w": ship.beam * 0.45, "s": clampf(ship.speed / 18.0, 0.15, 1.0), "d": Vector2(f.x, f.z)})
	_rebuild()


func _rebuild() -> void:
	_imm.clear_surfaces()
	if _pts.size() < 2:
		return
	_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var dist := 0.0
	for i in _pts.size():
		var q: Dictionary = _pts[i]
		if i > 0:
			dist += (q.p as Vector2).distance_to(_pts[i - 1].p)
		var dir: Vector2 = q.d
		var side := Vector2(-dir.y, dir.x)
		var w: float = q.w + q.age * 1.4
		var a: float = minf(1.0, q.s * 1.4) * (1.0 - q.age / lifetime)
		for s: float in [-1.0, 1.0]:
			var p: Vector2 = q.p + side * w * s
			_imm.surface_set_color(Color(1, 1, 1, a))
			_imm.surface_set_uv(Vector2(0.0 if s < 0.0 else 1.0, dist / 10.0))
			_imm.surface_add_vertex(Vector3(p.x, World.wave_height(p.x, p.y) + 0.06, p.y))
	_imm.surface_end()
