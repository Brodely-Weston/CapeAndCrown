class_name CombatFX
extends Node3D
## Draws the gunnery of the Combat autoload near the camera: a flash and a gout of white powder smoke at every
## muzzle, the boom (heard later the further off it is, like the thunder), each ball arcing to where it falls, a
## tall splash for a miss and splinters for a hit. Effects farther than FX_DIST from the camera are skipped.

const FX_DIST := 1600.0
const CANNON := [preload("res://assets/audio/cannon_0.wav"), preload("res://assets/audio/cannon_1.wav"), preload("res://assets/audio/cannon_2.wav")]
const SPLASH := preload("res://assets/audio/splash.wav")
const SOUND_SPEED := 340.0

var camera: Camera3D
var _balls: Array = []        # {node, from, to, t, T}
var _sounds: Array = []       # {t, stream, pos, db}
var _smoke_mat: StandardMaterial3D
var _ball_mesh: SphereMesh
var _flash_mat: StandardMaterial3D
# (Stage 1.90: kept for good. A material's shader is thrown away with the last material that uses it and must be built again for
# the next: the first shot and the first splash each stopped the game while it was)
var _splash_mesh: SphereMesh
var _flash_mesh: SphereMesh
var _smoke_mesh: QuadMesh
var _flame_t := 0.0
var _flame_mats: Array = []
var _soot_mat: StandardMaterial3D
var _lights: Array = []          # (lamps for the flashes, always there and dark: a scene's first lamp has its price too)


func _ready() -> void:
	Combat.fired.connect(_on_fired)
	Combat.ball.connect(_on_ball)
	Combat.landed.connect(_on_landed)
	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.render_priority = 6            # (after the sea, which is clear too and would cover it)
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.vertex_color_use_as_albedo = true
	_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_smoke_mat.billboard_keep_scale = true
	# a soft round puff, not a square
	var puff := GradientTexture2D.new()
	puff.width = 64
	puff.height = 64
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	var pg := Gradient.new()
	pg.set_color(0, Color(1, 1, 1, 1))
	pg.set_color(1, Color(1, 1, 1, 0))
	pg.add_point(0.55, Color(1, 1, 1, 0.55))
	puff.gradient = pg
	_smoke_mat.albedo_texture = puff
	_ball_mesh = SphereMesh.new()
	_ball_mesh.radius = 0.35
	_ball_mesh.height = 0.7
	_ball_mesh.radial_segments = 8
	_ball_mesh.rings = 4
	var bm := StandardMaterial3D.new()
	bm.render_priority = 6            # (after the sea, which is clear too and would cover it)
	bm.albedo_color = Color(0.08, 0.08, 0.08)
	_ball_mesh.material = bm
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.render_priority = 6            # (after the sea, which is clear too and would cover it)
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(1.0, 0.8, 0.4)
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for c in [Color(1.0, 0.45, 0.08), Color(1.0, 0.72, 0.18)]:
		var fm := _flash_mat.duplicate()
		fm.albedo_color = c
		_flame_mats.append(fm)
	_soot_mat = _smoke_mat.duplicate()
	_soot_mat.vertex_color_use_as_albedo = false
	_soot_mat.albedo_color = Color(0.16, 0.14, 0.13, 0.75)
	_flash_mesh = SphereMesh.new()
	_flash_mesh.radius = 0.9
	_flash_mesh.height = 1.8
	_smoke_mesh = QuadMesh.new()
	_smoke_mesh.size = Vector2(2.6, 2.6)
	_smoke_mesh.material = _smoke_mat
	_splash_mesh = SphereMesh.new()
	_splash_mesh.radius = 0.4
	_splash_mesh.height = 0.8
	_splash_mesh.radial_segments = 6
	_splash_mesh.rings = 3
	var wet := StandardMaterial3D.new()
	wet.render_priority = 6            # (after the sea, which is clear too and would cover it)
	wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.vertex_color_use_as_albedo = true
	_splash_mesh.material = wet
	for i in 6:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.75, 0.4)
		light.light_energy = 0.0
		light.omni_range = 18.0
		add_child(light)
		_lights.append(light)


## Everything a cannonade draws, drawn once behind the loading screen where the camera looks (main.gd: _prewarm_fx), so that the
## first real one costs what the tenth does. Returns what it made, to be cleared away.
func rehearse(at: Vector3, right: Vector3) -> Array:
	var before := get_children()
	_muzzle(at - right * 4.0, -right)
	_splash(at + right * 8.0)
	ImpactFX.spawn(self, at + right * 2.0, 5.0)
	_puff(at + right * 5.0, 0.0, 2.0, 2.0)
	for k in 3:
		var b := MeshInstance3D.new()
		b.mesh = _ball_mesh
		add_child(b)
		b.global_position = at + right * (k - 1.0) + Vector3.UP
	var pl := AudioStreamPlayer3D.new()          # (and a gun nobody hears)
	pl.bus = "SFX"
	pl.stream = CANNON[0]
	pl.volume_db = -80.0
	add_child(pl)
	pl.play()
	return get_children().filter(func(n: Node) -> bool: return not n in before)


func _near(p: Vector3) -> float:
	if camera == null:
		return 0.0
	return camera.global_position.distance_to(p)


func _on_fired(muzzles: PackedVector3Array, dir: Vector3, _by_player: bool) -> void:
	if muzzles.is_empty():
		return
	var mid := Vector3.ZERO
	for m in muzzles: mid += m
	mid /= muzzles.size()
	var d := _near(mid)
	if d > FX_DIST:
		return
	for m in muzzles:
		_muzzle(m, dir)
	_play_later(CANNON[randi() % CANNON.size()], mid, d, 4.0 + minf(6.0, muzzles.size() * 0.8))


func _muzzle(at: Vector3, dir: Vector3) -> void:
	# flash
	var flash := MeshInstance3D.new()
	flash.mesh = _flash_mesh
	flash.material_override = _flash_mat
	add_child(flash)
	flash.global_position = at + dir * 1.0
	var tw := flash.create_tween()
	tw.tween_property(flash, "scale", Vector3.ONE * 2.2, 0.12)
	tw.parallel().tween_property(flash, "transparency", 1.0, 0.12)
	tw.tween_callback(flash.queue_free)
	var light: OmniLight3D = _lights.pop_front()
	_lights.append(light)
	light.light_energy = 6.0
	light.global_position = at + dir * 2.0
	var lt := light.create_tween()
	lt.tween_property(light, "light_energy", 0.0, 0.18)
	# powder smoke: a white cloud blown out from the gun port, drifting and spreading
	var p := CPUParticles3D.new()
	p.amount = 22
	p.lifetime = 4.5
	p.one_shot = true
	p.explosiveness = 0.85
	p.direction = dir + Vector3(0, 0.25, 0)
	p.spread = 18.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 11.0
	p.damping_min = 2.5
	p.damping_max = 4.0
	p.gravity = Vector3(0, 0.35, 0)
	p.mesh = _smoke_mesh
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.6
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.6))
	sc.add_point(Vector2(1, 2.6))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.set_color(0, Color(0.95, 0.94, 0.9, 0.85))
	g.set_color(1, Color(0.85, 0.85, 0.85, 0.0))
	p.color_ramp = g
	p.emitting = true
	add_child(p)
	p.global_position = at
	get_tree().create_timer(5.0).timeout.connect(p.queue_free)


func _on_ball(from: Vector3, to: Vector3, time: float, weight := 6.0, burning := false) -> void:
	if _near(from) > FX_DIST and _near(to) > FX_DIST:
		return
	var b := MeshInstance3D.new()
	b.mesh = _ball_mesh
	if burning: b.material_override = _flash_mat
	b.scale = Vector3.ONE * clampf(pow(weight / 6.0, 1.0 / 3.0), 0.55, 1.7)
	b.visible = false
	add_child(b)
	_balls.append({"node": b, "from": from, "to": to, "t": 0.0, "T": maxf(0.05, time), "delay": 0.0})


func _on_landed(at: Vector3, hit: bool, _on_player: bool, _damage: float) -> void:
	var d := _near(at)
	if d > FX_DIST:
		return
	if hit:
		ImpactFX.spawn(self, at, 5.0)
	else:
		_splash(at)
		if d < 500.0:
			_play_later(SPLASH, at, d, 0.0)


func _splash(at: Vector3) -> void:
	var y := World.wave_height(at.x, at.z)
	var p := CPUParticles3D.new()
	p.amount = 26
	p.lifetime = 1.4
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 12.0
	p.gravity = Vector3(0, -9.8, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	p.mesh = _splash_mesh
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.95))
	g.set_color(1, Color(0.85, 0.92, 1, 0.0))
	p.color_ramp = g
	p.emitting = true
	add_child(p)
	p.global_position = Vector3(at.x, y + 0.2, at.z)
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


## Sound from `pos`, arriving after the time sound takes to cross the distance.
func _play_later(stream: AudioStream, pos: Vector3, dist: float, loud: float) -> void:
	_sounds.append({"t": dist / SOUND_SPEED, "stream": stream, "pos": pos, "db": loud})


## Stage 1.93: smoke and flame from a ship that is burning, a puff at a time.
func _flames(delta: float) -> void:
	_flame_t -= delta
	if _flame_t > 0.0: return
	_flame_t = 0.12
	for s: Dictionary in Combat._burning:
		if float(s.get("burn", 0.0)) > 0.0: _puff(Vector3(s.pos.x, 0, s.pos.y), float(s.heading), float(s.L), float(s.B))
	var ship: Node3D = Merchants.player
	if Combat.player_burning() and ship and is_instance_valid(ship): _puff(ship.position, float(ship.heading), float(ship.length), float(ship.beam))


func _puff(at: Vector3, heading: float, L: float, B: float) -> void:
	if _near(at) > FX_DIST * 0.6: return
	var fwd := Vector3(-sin(heading), 0, -cos(heading))
	at += fwd * randf_range(-0.3, 0.3) * L + fwd.cross(Vector3.UP) * randf_range(-0.3, 0.3) * B + Vector3(0, 1.6 + L * 0.13, 0)
	for k in 2:
		var n := MeshInstance3D.new()
		n.mesh = _flash_mesh if k == 0 else _smoke_mesh
		n.material_override = _flame_mats[randi() % 2] if k == 0 else _soot_mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		n.global_position = at
		n.scale = Vector3.ONE * (randf_range(0.7, 1.4) if k == 0 else 1.2)
		n.transparency = 0.1 if k == 0 else 0.35
		var life := 0.55 if k == 0 else 3.0
		var tw := n.create_tween()
		tw.tween_property(n, "global_position", at + Vector3(randf_range(-0.6, 0.6), 3.0 if k == 0 else 13.0, randf_range(-0.6, 0.6)), life)
		tw.parallel().tween_property(n, "scale", Vector3.ONE * (0.15 if k == 0 else 3.2), life)
		tw.parallel().tween_property(n, "transparency", 1.0, life)
		tw.tween_callback(n.queue_free)


func _process(delta: float) -> void:
	_flames(delta)
	for k in range(_balls.size() - 1, -1, -1):
		var b: Dictionary = _balls[k]
		b.t = float(b.t) + delta
		var u := float(b.t) / float(b.T)
		var n: MeshInstance3D = b.node
		if u >= 1.0:
			n.queue_free()
			_balls.remove_at(k)
			continue
		var from: Vector3 = b.from
		var to: Vector3 = b.to
		var p := from.lerp(to, u)
		p.y += sin(u * PI) * from.distance_to(to) * 0.04
		n.global_position = p
		n.visible = true
	for k in range(_sounds.size() - 1, -1, -1):
		var s: Dictionary = _sounds[k]
		s.t = float(s.t) - delta
		if float(s.t) <= 0.0:
			_sounds.remove_at(k)
			var pl := AudioStreamPlayer3D.new()
			pl.bus = "SFX"
			pl.stream = s.stream
			pl.unit_size = 45.0
			pl.max_distance = FX_DIST + 400.0
			pl.volume_db = float(s.db)
			pl.pitch_scale = randf_range(0.9, 1.08)
			add_child(pl)
			pl.global_position = s.pos
			pl.play()
			pl.finished.connect(pl.queue_free)
