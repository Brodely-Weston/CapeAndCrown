class_name WeatherFX
extends Node3D
## What the weather looks and sounds like where the player is: rain around the camera, the dark clouds and grey
## rain curtains of every weather cell on the map (at sea), a low cloud deck overhead (in town), lightning bolts
## with flashes, thunder that arrives late from distant strikes, and the hiss of rain and the moan of wind.
## The scene reads `flash` (0..1) into SkyCycle.apply() and sets `indoors` when the player is under a roof.

const CURTAIN := preload("res://shaders/rain_curtain.gdshader")
const RAIN_SND := preload("res://assets/audio/rain_loop.wav")
const WIND_SND := preload("res://assets/audio/wind_loop.wav")
const THUNDER := [preload("res://assets/audio/thunder_0.wav"), preload("res://assets/audio/thunder_1.wav"), preload("res://assets/audio/thunder_2.wav")]
const CLOUD_BASE := 240.0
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

var _rain: GPUParticles3D
var _rain_mat: ParticleProcessMaterial
var _rain_snd: AudioStreamPlayer
var _wind_snd: AudioStreamPlayer
var _cells := {}                  # id -> {root, clouds, curtain, mat, cmat}
var _deck: MultiMeshInstance3D
var _deck_mat: ShaderMaterial
var _bolts: Array = []            # {node, t}
var _flashes: Array = []          # {t, power}
var _thunder: Array = []          # {t, power, dist}
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _puff := SphereMesh.new()


func setup(cam: Camera3D, in_town: bool, world_origin := Vector2.ZERO) -> void:
	camera = cam
	town_mode = in_town
	origin = world_origin
	_rng.randomize()
	_puff.radial_segments = 10
	_puff.rings = 5
	_make_rain()
	splash = RainSplash.new()
	add_child(splash)
	_rain_snd = _loop(RAIN_SND)
	_wind_snd = _loop(WIND_SND)
	if town_mode:
		_make_deck()
	Weather.lightning.connect(_on_lightning)


func _loop(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Ambience"
	p.stream = Looping.loop(stream)
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p


func _make_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.amount = 7000
	_rain.lifetime = 1.3
	_rain.preprocess = 1.0
	_rain.local_coords = false
	_rain.visibility_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	_rain_mat = ParticleProcessMaterial.new()
	_rain_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_rain_mat.emission_box_extents = Vector3(34, 6, 34)
	_rain_mat.direction = Vector3(0, -1, 0)
	_rain_mat.spread = 3.0
	_rain_mat.initial_velocity_min = 20.0
	_rain_mat.initial_velocity_max = 26.0
	_rain_mat.gravity = Vector3(0, -6, 0)
	_rain.process_material = _rain_mat
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.75)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.8, 0.86, 0.94, 0.45)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.disable_receive_shadows = true
	q.material = m
	_rain.draw_pass_1 = q
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.emitting = false
	add_child(_rain)


## A low ceiling of cloud over a town; grows from nothing on a clear day to a solid grey lid in a storm.
func _make_deck() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _puff
	mm.instance_count = 70
	for k in 70:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * 520.0
		var s := _rng.randf_range(55.0, 110.0)
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(s * 1.4, s * 0.45, s)), Vector3(cos(a) * r, _rng.randf_range(0, 25), sin(a) * r)))
	_deck = MultiMeshInstance3D.new()
	_deck.multimesh = mm
	_deck_mat = ToonMaterials.make(Color(0.6, 0.62, 0.66))
	_deck.material_override = _deck_mat
	_deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_deck)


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
	_rain.global_position = cam + Vector3(wv.x * 6.0, 16.0, wv.y * 6.0)
	_rain_mat.direction = Vector3(wv.x * 0.18, -1.0, wv.y * 0.18).normalized()
	var show := rain > 0.01 and not (indoors and town_mode)
	_rain.emitting = show
	_rain.amount_ratio = clampf(rain, 0.05, 1.0) * Settings.weather_particles()
	_rain_snd.volume_db = linear_to_db(maxf(0.0001, rain * (0.35 if indoors else 1.0))) - 4.0
	if level.is_valid(): splash.falls(delta, rain if show else 0.0, day, splash_at, splash_reach, clampf(cam.distance_to(splash_at) * 0.0085, 0.10, 0.42), level, ships_near)
	wind_level = wind.y
	var gale := smoothstep(0.9, 1.9, wind.y)
	_wind_snd.volume_db = linear_to_db(maxf(0.0001, 0.05 + gale * 0.9) * (0.4 if indoors else 1.0)) - 8.0
	_wind_snd.pitch_scale = 0.9 + gale * 0.25
	if town_mode:
		_update_deck(cam, w)
	else:
		_update_cells(cam)
	_update_lightning(delta, cam)


func _update_deck(cam: Vector3, w: float) -> void:
	var cover := smoothstep(0.08, 0.5, w)
	_deck.visible = false                                            # (Stage 2.68: the town's own sky has the clouds: town_sky.gd)
	return
	_deck.global_position = Vector3(cam.x, 150.0, cam.z)
	_deck.scale = Vector3(1.0, 1.0, 1.0) * maxf(0.01, cover)
	var c := Color(0.86, 0.87, 0.9).lerp(Color(0.24, 0.26, 0.3), smoothstep(0.3, 0.95, w))
	_deck_mat.set_shader_parameter("albedo", c)
	_deck_mat.set_shader_parameter("emission", c * 0.35 * day)


## Clouds and rain curtains for every cell, created as cells form and freed when they disperse.
func _update_cells(cam: Vector3) -> void:
	var seen := {}
	for c in Weather.cells:
		seen[c.id] = true
		if not _cells.has(c.id):
			_cells[c.id] = _make_cell(c)
		var v: Dictionary = _cells[c.id]
		# (Stage 2.27: one beyond the horizon needs nothing done to it)
		var far: bool = ((c.pos as Vector2) - origin).distance_to(Vector2(cam.x, cam.z)) - float(c.radius) * 1.2 > camera.far
		(v.root as Node3D).visible = not far
		if far: continue
		var e := Weather.envelope(c)
		var s := Weather.strength(c)
		var p: Vector2 = (c.pos as Vector2) - origin
		(v.root as Node3D).global_position = Vector3(p.x, 0.0, p.y)
		var grow := 0.25 + 0.75 * e
		(v.clouds as Node3D).scale = Vector3(grow, lerpf(0.4, 1.0, e), grow)
		(v.clouds as Node3D).visible = e > 0.01
		var col := Color(0.88, 0.89, 0.91).lerp(Color(0.2, 0.22, 0.26), smoothstep(0.25, 0.95, s))
		(v.mat as ShaderMaterial).set_shader_parameter("albedo", col)
		(v.mat as ShaderMaterial).set_shader_parameter("emission", col * 0.32 * day)
		var amt := Weather.rain_amount(s)
		(v.curtain as Node3D).visible = amt > 0.02
		(v.curtain as Node3D).scale = Vector3(grow, 1.0, grow)
		(v.cmat as ShaderMaterial).set_shader_parameter("amount", amt)
		(v.cmat as ShaderMaterial).set_shader_parameter("time", _t)
	for id in _cells.keys():
		if not seen.has(id):
			(_cells[id].root as Node3D).queue_free()
			_cells.erase(id)


func _make_cell(c: Dictionary) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var r: float = c.radius
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.id) * 7919 + 13
	var xf := []
	var n := clampi(int(r / 11.0), 40, 120)
	for k in n:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r * 0.78
		var edge := d / (r * 0.78)
		var s := rng.randf_range(120.0, 230.0) * lerpf(1.0, 0.6, edge)
		xf.append(Transform3D(Basis().scaled(Vector3(s * 1.2, s * lerpf(0.75, 0.45, edge), s)), Vector3(cos(a) * d, rng.randf_range(10, 70) * (1.0 - edge * 0.6), sin(a) * d)))
	# a flat, dark base under the heap, so it reads as one cloud from below and from afar
	for k in 14:
		var a3 := rng.randf() * TAU
		var d3 := sqrt(rng.randf()) * r * 0.5
		xf.append(Transform3D(Basis().scaled(Vector3(r * 0.42, 22.0, r * 0.42)), Vector3(cos(a3) * d3, -8.0, sin(a3) * d3)))
	if float(c.peak) > 0.78:
		# a thunderhead: a tower of cloud rising from the middle, flattening into an anvil
		for k in 14:
			var hgt := 60.0 + k * 40.0
			var s2 := lerpf(240.0, 150.0, k / 13.0) * (1.7 if k > 11 else 1.0)
			xf.append(Transform3D(Basis().scaled(Vector3(s2, s2 * 0.7, s2)), Vector3(rng.randf_range(-60, 60), hgt, rng.randf_range(-60, 60))))
		for k in 10:
			var a2 := k / 10.0 * TAU
			xf.append(Transform3D(Basis().scaled(Vector3(260, 70, 220)), Vector3(cos(a2) * 280.0 + 160.0, 590.0, sin(a2) * 240.0)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _puff
	mm.instance_count = xf.size()
	for k in xf.size():
		mm.set_instance_transform(k, xf[k])
	var clouds := MultiMeshInstance3D.new()
	clouds.multimesh = mm
	var mat := ToonMaterials.make(Color(0.6, 0.62, 0.66))
	mat.set_shader_parameter("shade_softness", 0.4)
	clouds.material_override = mat
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.position.y = CLOUD_BASE
	root.add_child(clouds)
	var cyl := CylinderMesh.new()
	cyl.top_radius = r * 0.42
	cyl.bottom_radius = r * 0.5
	cyl.height = CLOUD_BASE + 20.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	cyl.radial_segments = 40
	var curtain := MeshInstance3D.new()
	curtain.mesh = cyl
	var cmat := ShaderMaterial.new()
	cmat.shader = CURTAIN
	curtain.material_override = cmat
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	curtain.position.y = (CLOUD_BASE + 20.0) * 0.5 - 1.0
	root.add_child(curtain)
	return {"root": root, "clouds": clouds, "curtain": curtain, "mat": mat, "cmat": cmat}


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
	_flashes.append({"t": 0.0, "power": clampf(power * att * 1.1, 0.0, 1.0)})
	if dist < 9000.0:
		_bolts.append({"node": _make_bolt(at, (220.0 if town_mode else CLOUD_BASE + 10.0)), "t": 0.0})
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
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.85, 0.9, 1.0, 1.0)
	m.disable_fog = true
	mi.material_override = m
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
		(node.material_override as StandardMaterial3D).albedo_color.a = 1.0 if t2 < 0.11 else maxf(0.0, 1.0 - (t2 - 0.15) / 0.15)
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
