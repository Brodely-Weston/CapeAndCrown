class_name ImpactFX
extends Node3D
## A one-off crash effect where hulls meet each other or the shore: flying splinters and planking, a burst of
## spray (or sand and grit against land), and a ring of churned foam. `strength` is the closing speed (m/s);
## a gentle brush makes a puff of spray, a ram at speed throws timber everywhere. Frees itself when done.

static var _mats := {}


static func spawn(parent: Node, at: Vector3, strength: float, land := false) -> void:
	var fx := ImpactFX.new()
	parent.add_child(fx)
	fx.global_position = at
	fx._build(strength, land)


func _build(strength: float, land: bool) -> void:
	var k := clampf(strength / 10.0, 0.08, 1.6)
	# spray: white water thrown up along the contact
	var spray := _burst(int(14 + 50 * k), 1.1 + 0.5 * k, Vector3.UP, 55.0, 2.0 + 3.0 * k, 3.5 + 9.0 * k, 7.0)
	spray.mesh = _sphere(0.35 + 0.25 * k)
	spray.color_ramp = _ramp(Color(1, 1, 1, 0.95), Color(0.85, 0.93, 1.0, 0.0))
	spray.scale_amount_min = 0.6
	spray.scale_amount_max = 1.6 + k
	if land:
		# grit and spray off the rocks
		var grit := _burst(int(10 + 30 * k), 1.4, Vector3.UP, 70.0, 1.5 + 2.0 * k, 3.0 + 6.0 * k, 9.8)
		grit.mesh = _box(Vector3(0.18, 0.18, 0.18))
		grit.color_ramp = _ramp(Color(0.62, 0.55, 0.42, 1.0), Color(0.5, 0.45, 0.35, 0.0))
	if strength > 2.0:
		# splinters and stove planks, tumbling, falling back into the sea
		var n := int(clampf((strength - 2.0) * 5.0, 3.0, 70.0))
		var wood := _burst(n, 2.6, Vector3.UP, 75.0, 2.0 + strength * 0.25, 4.0 + strength * 0.9, 9.8)
		wood.mesh = _box(Vector3(0.14, 0.07, 0.9))
		wood.color_ramp = _ramp(Color(0.45, 0.3, 0.17, 1.0), Color(0.36, 0.24, 0.14, 1.0))
		wood.angular_velocity_min = -400.0
		wood.angular_velocity_max = 400.0
		wood.particle_flag_align_y = false
		wood.scale_amount_min = 0.5
		wood.scale_amount_max = 1.3 + k * 0.8
		if strength > 6.0:
			# whole planks and spars for a proper smash
			var planks := _burst(int(clampf(strength - 4.0, 2.0, 14.0)), 3.5, Vector3.UP, 60.0, 2.0, 3.0 + strength * 0.5, 9.8)
			planks.mesh = _box(Vector3(0.3, 0.1, 2.6))
			planks.color_ramp = _ramp(Color(0.5, 0.34, 0.2, 1.0), Color(0.4, 0.27, 0.15, 1.0))
			planks.angular_velocity_min = -160.0
			planks.angular_velocity_max = 160.0
	# a ring of foam spreading on the surface
	var foam := MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(2, 2)
	foam.mesh = disc
	var white: StandardMaterial3D = _mat("foam", Color(1, 1, 1, 0.55)).duplicate()          # (Stage 1.93: a soft ring; the plain white disc it was had never shown, being drawn before the sea)
	foam.material_override = white
	foam.position.y = -global_position.y + 0.15
	foam.scale = Vector3(0.5, 1, 0.5)
	add_child(foam)
	var r := 3.0 + 7.0 * k
	var tw := create_tween().set_parallel()
	tw.tween_property(foam, "scale", Vector3(r, 1, r), 2.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(white, "albedo_color:a", 0.0, 2.2)
	get_tree().create_timer(4.5).timeout.connect(queue_free)


func _burst(amount: int, life: float, dir: Vector3, spread: float, vmin: float, vmax: float, grav: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(1, amount)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92
	p.randomness = 0.6
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = Vector3(0, -grav, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.2
	p.damping_min = 0.3
	p.damping_max = 1.0
	p.emitting = true
	add_child(p)
	return p


static func _ramp(a: Color, b: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	return g


func _sphere(r: float) -> Mesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 8
	m.rings = 4
	m.material = _mat("particle", Color.WHITE)
	return m


func _box(size: Vector3) -> Mesh:
	var m := BoxMesh.new()
	m.size = size
	m.material = _mat("particle_solid", Color.WHITE)
	return m


static func _mat(key: String, c: Color) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.render_priority = 6            # (after the sea, which is clear too and would cover it)
	m.albedo_color = c
	m.vertex_color_use_as_albedo = key.begins_with("particle")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if key != "particle_solid" else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if key != "particle_solid":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if key == "foam":
		var t := GradientTexture2D.new()
		t.width = 64
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 0.78, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.20), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
		t.gradient = g
		m.albedo_texture = t
	_mats[key] = m
	return m
