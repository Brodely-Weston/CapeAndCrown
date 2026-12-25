extends MeshInstance3D
## Ocean surface: a grid that is dense near the camera (≈2.4 m) and coarse at the horizon (≈38 m),
## snapped to the camera so waves never swim. All wave shapes are in shaders/ocean.gdshader.

const N := 320
const RADIUS := 3200.0
const CENTER_DENSITY := 0.12
const SNAP := RADIUS * CENTER_DENSITY * 2.0 / N


func _ready() -> void:
	mesh = _build_grid()
	custom_aabb = AABB(Vector3(-RADIUS, -20, -RADIUS), Vector3(RADIUS * 2, 40, RADIUS * 2))
	var m: ShaderMaterial = material_override
	m.set_shader_parameter("height_map", World.height_texture)
	m.set_shader_parameter("terrain_rect", World.height_window_rect)   # Stage 1.34: a window round the camera
	m.set_shader_parameter("ripple_normal", load("res://assets/textures/ocean_normal.png"))
	m.set_shader_parameter("foam_tex", load("res://assets/textures/foam_noise.png"))
	m.set_shader_parameter("sea_map", World.sea_texture)
	m.set_shader_parameter("sea_rect", World.sea_rect())
	m.set_shader_parameter("sea_period", World.wrap_w)
	m.set_shader_parameter("sea_size", Vector2(World.sea_w, World.sea_h))


func set_light(level: float, sky: Color, glint: float) -> void:
	var m: ShaderMaterial = material_override
	m.set_shader_parameter("light_level", level)
	m.set_shader_parameter("sky_color", sky)
	m.set_shader_parameter("glint", glint)


func follow(cam_pos: Vector3, sun_dir: Vector3) -> void:
	global_position = Vector3(snappedf(cam_pos.x, SNAP), 0.0, snappedf(cam_pos.z, SNAP))
	var m: ShaderMaterial = material_override
	if World.update_height_window(Vector2(cam_pos.x, cam_pos.z)):
		m.set_shader_parameter("terrain_rect", World.height_window_rect)
	m.set_shader_parameter("wave_time", World.time)
	m.set_shader_parameter("storm", World.storm)
	m.set_shader_parameter("sea_wind", World.sea_wind)
	m.set_shader_parameter("sun_dir", sun_dir)


## The hulls the sea must not show through: [[Vector4, Vector2], ...] (Ship.hull_masks, NpcShips.hull_masks).
func set_hulls(hulls: Array) -> void:
	var a := PackedVector4Array()
	var b := PackedVector2Array()
	var c := PackedVector4Array()
	a.resize(8)
	b.resize(8)
	c.resize(8)
	var n := mini(8, hulls.size())
	for i in n:
		a[i] = hulls[i][0]
		b[i] = hulls[i][1]
		c[i] = hulls[i][2]
	var m: ShaderMaterial = material_override
	m.set_shader_parameter("hull_n", n)
	m.set_shader_parameter("hull_a", a)
	m.set_shader_parameter("hull_b", b)
	m.set_shader_parameter("hull_c", c)


func _map(u: float) -> float:
	return RADIUS * u * (CENTER_DENSITY + (1.0 - CENTER_DENSITY) * absf(u))


func _build_grid() -> ArrayMesh:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize((N + 1) * (N + 1))
	for j in N + 1:
		var z := _map(j * 2.0 / N - 1.0)
		for i in N + 1:
			verts[j * (N + 1) + i] = Vector3(_map(i * 2.0 / N - 1.0), 0.0, z)
	for j in N:
		for i in N:
			var a := j * (N + 1) + i
			idx.append_array([a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
