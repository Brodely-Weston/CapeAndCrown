extends MeshInstance3D
## Ocean surface: a grid that is dense near the camera (≈2.4 m) and coarse at the horizon (≈38 m),
## snapped to the camera so waves never swim. All wave shapes are in shaders/waves.gdshaderinc.
## Stage 2.27: in BLOCKS x BLOCKS pieces, so that the sea behind the camera isn't worked out (it was one mesh, always drawn whole).

const N := 320
const BLOCKS := 8
const RADIUS := 3200.0
const CENTER_DENSITY := 0.12
const SNAP := RADIUS * CENTER_DENSITY * 2.0 / N
const TILE := 14280.0                    # metres after which every texture laid on the sea repeats (24, 8.5, 7, 5 and 3 m)
const HIGH := 9.0                        # no wave stands higher or lower

var _rain := -1.0
var splashes: ShaderMaterial              # Stage 2.82: of the rain on the sea (RainSplash.at_sea)


func _ready() -> void:
	mesh = null
	var m: ShaderMaterial = material_override
	m.render_priority = -5                    # (before the rain, wakes and splashes, which are over it: the rain used to end at the horizon)
	for j in BLOCKS:
		for i in BLOCKS:
			var b := MeshInstance3D.new()
			b.name = "Sea_%d_%d" % [i, j]
			b.mesh = _build_block(i, j)
			b.material_override = m
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(b)
	m.set_shader_parameter("ripple_normal", load("res://assets/textures/ocean_normal.png"))
	m.set_shader_parameter("foam_tex", load("res://assets/textures/foam_noise.png"))
	m.set_shader_parameter("hull_shape", HullShape.texture())
	World.set_wave_maps(m)
	World.set_wave_maps(Wake.material())


func set_light(level: float, sky: Color, glint: float, moon := 0.0, shine := Color(1.0, 0.97, 0.9)) -> void:
	var m: ShaderMaterial = material_override
	m.set_shader_parameter("light_level", level)
	m.set_shader_parameter("sky_color", sky)
	m.set_shader_parameter("glint", glint)
	m.set_shader_parameter("moon", moon)
	m.set_shader_parameter("glint_color", shine)


func follow(cam_pos: Vector3, sun_dir: Vector3) -> void:
	global_position = Vector3(snappedf(cam_pos.x, SNAP), 0.0, snappedf(cam_pos.z, SNAP))
	World.update_height_window(Vector2(cam_pos.x, cam_pos.z))
	var ox := global_position.x
	var oz := global_position.z
	var m: ShaderMaterial = material_override
	World.set_waves(m, ox, oz)
	m.set_shader_parameter("wave_time", World.time)
	m.set_shader_parameter("eye_from", Vector2(ox, oz))
	m.set_shader_parameter("sea_wind", World.sea_wind)
	m.set_shader_parameter("sun_dir", sun_dir)
	m.set_shader_parameter("tile_off", Vector2(fposmod(ox, TILE), fposmod(oz, TILE)))
	var rain := snappedf(Weather.rain_amount(Weather.local), 0.01)
	if rain != _rain:
		_rain = rain
		m.set_shader_parameter("rain", rain)
	Wake.follow(ox, oz)
	if splashes and rain > 0.0:
		World.set_waves(splashes, ox, oz)
		splashes.set_shader_parameter("eye_from", Vector2(ox, oz))


## The hulls the sea must not show through: [[Vector4, Vector2], ...] (Ship.hull_masks, NpcShips.hull_masks).
func set_hulls(hulls: Array) -> void:
	var a := PackedVector4Array()
	var b := PackedVector2Array()
	var c := PackedVector4Array()
	var d := PackedVector4Array()
	d.resize(8)
	a.resize(8)
	b.resize(8)
	c.resize(8)
	var n := mini(8, hulls.size())
	for i in n:
		a[i] = hulls[i][0] - Vector4(global_position.x, global_position.z, 0.0, 0.0)
		b[i] = hulls[i][1]
		c[i] = hulls[i][2]
		d[i] = hulls[i][3]
	var m: ShaderMaterial = material_override
	for to: ShaderMaterial in ([m, splashes] if splashes else [m]):
		to.set_shader_parameter("hull_n", n)
		to.set_shader_parameter("hull_a", a)
		to.set_shader_parameter("hull_b", b)
	m.set_shader_parameter("hull_c", c)
	m.set_shader_parameter("hull_d", d)


func _map(u: float) -> float:
	return RADIUS * u * (CENTER_DENSITY + (1.0 - CENTER_DENSITY) * absf(u))


func _build_block(bi: int, bj: int) -> ArrayMesh:
	var n := N / BLOCKS
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize((n + 1) * (n + 1))
	for j in n + 1:
		var z := _map((bj * n + j) * 2.0 / N - 1.0)
		for i in n + 1:
			verts[j * (n + 1) + i] = Vector3(_map((bi * n + i) * 2.0 / N - 1.0), 0.0, z)
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var box := AABB(verts[0], verts[-1] - verts[0])
	box.position.y = -HIGH
	box.size.y = HIGH * 2.0
	m.custom_aabb = box
	return m
