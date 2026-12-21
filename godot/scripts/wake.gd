extends MeshInstance3D
## Foam wake trailing behind a ship: a ribbon that widens and fades as it ages, riding the waves.

@export var ship_path: NodePath
@export var lifetime := 7.0
var ship: Ship
var _pts: Array = []
var _t := 0.0
var _imm := ImmediateMesh.new()
const ACROSS := 4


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
	# (Stage 1.70) ACROSS vertices on each row, not just its two edges, so the ribbon follows a sea running across
	# it instead of bridging flat from edge to edge (with the wave's crest coming up through the middle)
	var rows: Array = []
	var dist := 0.0
	for i in _pts.size():
		var q: Dictionary = _pts[i]
		if i > 0:
			dist += (q.p as Vector2).distance_to(_pts[i - 1].p)
		var dir: Vector2 = q.d
		var side := Vector2(-dir.y, dir.x)
		var w: float = q.w + q.age * 1.4
		var a: float = minf(1.0, q.s * 1.4) * (1.0 - q.age / lifetime)
		var row: Array = []
		for k in ACROSS:
			var u := float(k) / (ACROSS - 1)
			var p: Vector2 = q.p + side * w * (u * 2.0 - 1.0)
			row.append([Vector3(p.x, World.wave_height(p.x, p.y) + 0.1, p.y), Vector2(u, dist / 10.0), a])
		rows.append(row)
	_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, rows.size()):
		var r0: Array = rows[i - 1]
		var r1: Array = rows[i]
		for k in range(1, ACROSS):
			for v in [r0[k - 1], r1[k - 1], r1[k], r0[k - 1], r1[k], r0[k]]:
				_imm.surface_set_color(Color(1, 1, 1, v[2]))
				_imm.surface_set_uv(v[1])
				_imm.surface_add_vertex(v[0])
	_imm.surface_end()
