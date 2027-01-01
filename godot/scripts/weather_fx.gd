class_name WeatherFX
extends Node3D
## What the weather looks and sounds like where the player is: rain around the camera, the rain clouds on the
## horizon with the rain that hangs under them (at sea), lightning bolts with flashes, thunder that arrives late
## from distant strikes, and the hiss of rain and the moan of wind. The clouds overhead are the sky's: town_sky.gd.
## The scene reads `flash` (0..1) into SkyCycle.apply() and sets `indoors` when the player is under a roof.

const FRONT := preload("res://shaders/storm_front.gdshader")
const FALL := preload("res://shaders/rain_fall.gdshader")
const RAIN_SND := preload("res://assets/audio/rain_loop.wav")
const WIND_SND := preload("res://assets/audio/wind_loop.wav")
const THUNDER := [preload("res://assets/audio/thunder_0.wav"), preload("res://assets/audio/thunder_1.wav"), preload("res://assets/audio/thunder_2.wav")]
const CLOUD_BASE := 320.0
const DROPS := 5200
const THUNDER_RANGE := 6000.0     # metres: strikes farther off are seen but not heard

var camera: Camera3D
var town_mode := false
var origin := Vector2.ZERO        # world (x, z) that this scene's (0, 0) stands for (a town's port)
var indoors := false
var flash := 0.0
var wind_level := 1.0             # wind strength at the player, for the wind sound
var day := 1.0

# Stage 2.76: where the rain is seen to fall (scripts/rain_splash.gd), as the scene sets it
var splash: RainSplash
var splash_at := Vector3.ZERO     # round about what
var splash_reach := 24.0
var level := Callable()           # (Vector2) -> how high it is there
var ships_near: Array = []        # [[model, type]]

var _rain: MeshInstance3D
var _rain_mat: ShaderMaterial
var _fallen := Vector3.ZERO
var light := {}                   # what SkyCycle.apply gave, for the clouds
var _rain_snd: AudioStreamPlayer
var _wind_snd: AudioStreamPlayer
var _cells := {}                  # id -> {node, mat, strike}
var _bolts: Array = []            # {node, t}
var _flashes: Array = []          # {t, power}
var _thunder: Array = []          # {t, power, dist}
var _t := 0.0
var _rng := RandomNumberGenerator.new()
static var _rain_mesh: ArrayMesh
static var _quad: QuadMesh
static var _bolt_mat: StandardMaterial3D


func setup(cam: Camera3D, in_town: bool, world_origin := Vector2.ZERO) -> void:
	camera = cam
	town_mode = in_town
	origin = world_origin
	_rng.randomize()
	_make_rain()
	splash = RainSplash.new()
	add_child(splash)
	_rain_snd = _loop(RAIN_SND)
	_wind_snd = _loop(WIND_SND)
	Weather.lightning.connect(_on_lightning)


func _loop(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Ambience"
	p.stream = Looping.loop(stream)
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p


static func rain_mesh() -> ArrayMesh:
	if _rain_mesh: return _rain_mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 1502
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for i in DROPS:
		var p := Vector3(rng.randf(), rng.randf(), rng.randf())
		var k := Color(rng.randf(), rng.randf(), 1.0 if i % 2 else 0.0)
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(p); uv.append(q); c.append(k)
		for q: int in [0, 1, 2, 0, 2, 3]: idx.append(i * 4 + q)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = idx
	_rain_mesh = ArrayMesh.new()
	_rain_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_rain_mesh.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	return _rain_mesh


func _make_rain() -> void:
	_rain = MeshInstance3D.new()
	_rain.mesh = rain_mesh()
	_rain_mat = ShaderMaterial.new()
	_rain_mat.shader = FALL
	_rain_mat.render_priority = 2
	_rain.material_override = _rain_mat
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.visible = false
	add_child(_rain)


func _process(delta: float) -> void:
	if camera == null:
		return
	_t += delta
	var cam := camera.global_position
	var w := Weather.local
	var rain := Weather.rain_amount(w)
	# rain falls round the camera, slanting with the wind
	var wind := World.wind_at(origin.x + cam.x, origin.y + cam.z) if not town_mode else Vector2(World.wind_base, 0.9 + w * 0.8)
	var wv := Vector2(-sin(wind.x), -cos(wind.x)) * wind.y
	var show := rain > 0.01 and not (indoors and town_mode)
	_rain.visible = show
	if show:
		var fall := Vector3(wv.x * 5.0, -23.0, wv.y * 5.0)
		_fallen += fall * delta
		_fallen = Vector3(fposmod(_fallen.x, 28800.0), fposmod(_fallen.y, 28800.0), fposmod(_fallen.z, 28800.0))          # (20 x 1440: whole blocks at every speed)
		_rain.global_position = cam
		_rain_mat.set_shader_parameter("fallen", _fallen)
		_rain_mat.set_shader_parameter("fall", fall)
		_rain_mat.set_shader_parameter("eye", Vector3(fposmod(cam.x, 1440.0), fposmod(cam.y, 1440.0), fposmod(cam.z, 1440.0)))
		_rain_mat.set_shader_parameter("amount", clampf(rain, 0.05, 1.0) * Settings.weather_particles())
		_rain_mat.set_shader_parameter("day", day)
	_rain_snd.volume_db = linear_to_db(maxf(0.0001, rain * (0.35 if indoors else 1.0))) - 4.0
	if level.is_valid(): splash.falls(delta, rain if show else 0.0, day, splash_at, splash_reach, clampf(cam.distance_to(splash_at) * 0.0085, 0.10, 0.42), level, ships_near)
	wind_level = wind.y
	var gale := smoothstep(0.9, 1.9, wind.y)
	_wind_snd.volume_db = linear_to_db(maxf(0.0001, 0.05 + gale * 0.9) * (0.4 if indoors else 1.0)) - 8.0
	_wind_snd.pitch_scale = 0.9 + gale * 0.25
	if not town_mode: _update_cells(delta, cam)
	_update_lightning(delta, cam)


## The rain clouds one sees from afar, made as they form and freed when they disperse. Close to, a cloud is overhead, and the sky has it.
func _update_cells(delta: float, cam: Vector3) -> void:
	var seen := {}
	for c in Weather.cells:
		var r: float = c.radius
		var to := (c.pos as Vector2) - origin - Vector2(cam.x, cam.z)
		var dist := to.length()
		var e := Weather.envelope(c)
		var near := smoothstep(r * 0.80, r * 1.30, dist) * smoothstep(0.02, 0.25, e)
		if near <= 0.0 or dist > 13000.0 or light.is_empty(): continue
		if not _cells.has(c.id): _cells[c.id] = _make_cell(c)
		seen[c.id] = true
		var v: Dictionary = _cells[c.id]
		v.strike = Vector2(v.strike.x, maxf(0.0, v.strike.y - delta * 3.5))
		var s := Weather.strength(c)
		var size: Vector2 = Vector2(r * 2.5 * (0.45 + 0.55 * e), CLOUD_BASE + (float(v.tall) - CLOUD_BASE) * (0.35 + 0.65 * e))
		var dir := to / dist
		# (one beyond the far plane stands nearer, and is the smaller for it)
		var k := minf(1.0, camera.far * 0.9 / dist)
		var node: MeshInstance3D = v.node
		node.global_transform = Transform3D(Basis(Vector3(-dir.y, 0, dir.x) * size.x * k, Vector3.UP * size.y * k, Vector3(-dir.x, 0, -dir.y)), Vector3(cam.x + to.x * k, cam.y * (1.0 - k) + size.y * 0.5 * k, cam.z + to.y * k))
		var m: ShaderMaterial = v.mat
		var sun: Vector3 = light.sun_dir
		m.set_shader_parameter("size", size)
		m.set_shader_parameter("dark", smoothstep(0.25, 0.95, s))
		m.set_shader_parameter("amount", Weather.rain_amount(s))
		m.set_shader_parameter("time", _t)
		m.set_shader_parameter("fade", near * (1.0 - smoothstep(10000.0, 13000.0, dist)) * (1.0 - 0.85 * smoothstep(0.35, 0.8, Weather.local)))
		m.set_shader_parameter("far", smoothstep(1500.0, 12000.0, dist) * 0.72)
		m.set_shader_parameter("sun", Vector2(sun.x * -dir.y + sun.z * dir.x, sun.y))
		m.set_shader_parameter("horizon", Vector3(light.horizon.r, light.horizon.g, light.horizon.b))
		m.set_shader_parameter("sun_colour", Vector3(light.sun_colour.r, light.sun_colour.g, light.sun_colour.b))
		m.set_shader_parameter("day", light.day)
		m.set_shader_parameter("dusk", light.dusk)
		m.set_shader_parameter("strike", v.strike)
	for id in _cells.keys():
		if not seen.has(id):
			(_cells[id].node as Node3D).queue_free()
			_cells.erase(id)


func _make_cell(c: Dictionary) -> Dictionary:
	if _quad == null: _quad = QuadMesh.new()
	var node := MeshInstance3D.new()
	node.mesh = _quad
	var mat := ShaderMaterial.new()
	mat.shader = FRONT
	mat.render_priority = -50                                          # (over the sky, under the sea and all that is on it)
	mat.set_shader_parameter("foot", CLOUD_BASE)
	mat.set_shader_parameter("peak", float(c.peak))
	mat.set_shader_parameter("seed", fposmod(int(c.id) * 0.6180340, 1.0) * 7.0)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return {"node": node, "mat": mat, "strike": Vector2.ZERO, "tall": lerpf(680.0, 1150.0, inverse_lerp(0.34, 0.8, float(c.peak))) if float(c.peak) < 0.8 else 1400.0}


# ------------------------------------------------------------------ lightning and thunder
func _on_lightning(pos: Vector2, power: float) -> void:
	if camera == null:
		return
	var p := pos - origin
	var cam := camera.global_position
	var at := Vector3(p.x, 0.0, p.y)
	var dist := Vector2(cam.x, cam.z).distance_to(p)
	if dist > 12000.0:
		return
	if town_mode:
		# over a town, only storms right overhead are seen; strikes land somewhere out over the river or hills
		if Weather.local < Weather.BANDS[5] - 0.05:
			return
		var a := _rng.randf() * TAU
		dist = _rng.randf_range(300.0, 1800.0)
		at = Vector3(cam.x + cos(a) * dist, 0.0, cam.z + sin(a) * dist)
	var att := 1.0 / (1.0 + pow(dist / 1500.0, 2.0))
	for c in Weather.cells:                                                # (the cloud it comes from is lit up from within)
		if _cells.has(c.id) and pos.distance_to(c.pos) < float(c.radius): _cells[c.id].strike = Vector2(_rng.randf_range(-1.0, 1.0), 1.0)
	_flashes.append({"t": 0.0, "power": clampf(power * att * 1.1, 0.0, 1.0)})
	if dist < 9000.0:
		_bolts.append({"node": _make_bolt(at, (CLOUD_BASE + 10.0)), "t": 0.0})
	# thunder carries only so far: loud close by, a low grumble a few kilometres off, silent beyond THUNDER_RANGE
	if dist < THUNDER_RANGE:
		var loud := 1.0 / (1.0 + pow(dist / 700.0, 2.0)) * (1.0 - smoothstep(THUNDER_RANGE * 0.6, THUNDER_RANGE, dist))
		if loud > 0.01:
			_thunder.append({"t": dist / 343.0, "power": minf(1.0, loud * 1.3), "dist": dist})


func _make_bolt(at: Vector3, top: float) -> MeshInstance3D:
	var pts: Array = [at + Vector3(_rng.randf_range(-40, 40), top, _rng.randf_range(-40, 40))]
	var steps := 14
	for k in range(1, steps + 1):
		var f := float(k) / steps
		var base: Vector3 = pts[0].lerp(at, f)
		pts.append(base + Vector3(_rng.randf_range(-18, 18), _rng.randf_range(-4, 4), _rng.randf_range(-18, 18)) * (1.0 - f * 0.7))
	pts[-1] = at
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bolt_strip(st, pts, 3.2)
	# a couple of forks
	for b in 2:
		var i0 := _rng.randi_range(3, steps - 5)
		var fork: Array = [pts[i0]]
		var dir := Vector3(_rng.randf_range(-1, 1), -1.2, _rng.randf_range(-1, 1)).normalized()
		for k in 5:
			fork.append(fork[-1] + dir * _rng.randf_range(14, 26) + Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-8, 8)))
		_bolt_strip(st, fork, 1.6)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	if _bolt_mat == null:                                                  # (one for all: a new one had its shader made ready at the first stroke)
		_bolt_mat = StandardMaterial3D.new()
		_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bolt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bolt_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_bolt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bolt_mat.albedo_color = Color(0.85, 0.9, 1.0, 1.0)
		_bolt_mat.disable_fog = true
	mi.material_override = _bolt_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _bolt_strip(st: SurfaceTool, pts: Array, w: float) -> void:
	# two crossed ribbons so the bolt reads from any side
	for side: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
		for k in pts.size() - 1:
			var a: Vector3 = pts[k]
			var b: Vector3 = pts[k + 1]
			var o := side * w * (1.0 - float(k) / pts.size() * 0.5)
			st.add_vertex(a - o); st.add_vertex(a + o); st.add_vertex(b + o)
			st.add_vertex(a - o); st.add_vertex(b + o); st.add_vertex(b - o)


func _update_lightning(delta: float, _cam: Vector3) -> void:
	flash = 0.0
	for f in _flashes:
		var t: float = f.t                 # evaluated before advancing, so the first frame always shows the flash
		f.t += delta
		var k := 0.0
		if t < 0.1: k = 1.0
		elif t < 0.14: k = 0.15
		elif t < 0.22: k = 0.7
		elif t < 0.4: k = 0.7 * (1.0 - (t - 0.22) / 0.18)
		flash = maxf(flash, k * float(f.power))
	_flashes = _flashes.filter(func(f: Dictionary) -> bool: return f.t < 0.4)
	for b in _bolts:
		var node: MeshInstance3D = b.node
		var t2: float = b.t
		b.t += delta
		node.visible = t2 < 0.11 or (t2 > 0.15 and t2 < 0.3)
		node.transparency = 0.0 if t2 < 0.11 else clampf((t2 - 0.15) / 0.15, 0.0, 1.0)
		if b.t > 0.32:
			node.queue_free()
	_bolts = _bolts.filter(func(b: Dictionary) -> bool: return b.t <= 0.32)
	for th in _thunder:
		th.t -= delta
		if th.t <= 0.0:
			var p := AudioStreamPlayer.new()
			p.bus = "SFX"
			var far: float = float(th.dist)
			# a sharp crack only close by; distant thunder is the soft rolling rumble, deeper in pitch
			p.stream = THUNDER[_rng.randi() % 2] if far < 1500.0 else THUNDER[2]
			p.volume_db = linear_to_db(float(th.power) * (0.5 if indoors else 1.0))
			p.pitch_scale = _rng.randf_range(0.9, 1.05) * lerpf(1.0, 0.7, smoothstep(800.0, 4000.0, far))
			add_child(p)
			p.play()
			p.finished.connect(p.queue_free)
	_thunder = _thunder.filter(func(th: Dictionary) -> bool: return th.t > 0.0)
