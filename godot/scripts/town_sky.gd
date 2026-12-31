class_name TownSky
extends MeshInstance3D
## Stage 2.68: the sky over a town, to look at: what the weather there is (Weather.local), the hour (Game.minutes) and the wind say. One ball about the eye, one picture of clouds; the shader does the rest
## (shaders/town_sky.gdshader).

const FAR := 1850.0

var _mat: ShaderMaterial
var _at := Vector2.ZERO


func _init() -> void:
	name = "TownSky"
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 32
	s.rings = 16
	mesh = s
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/town_sky.gdshader")
	_mat.set_shader_parameter("clouds", preload("res://assets/textures/sky/clouds.png"))
	_mat.render_priority = -100
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16000.0
	_at = Vector2(randf(), randf())


## L: what SkyCycle.apply gave; w: Weather.local; wind: World.wind_at's (which way it blows, how hard).
func update(delta: float, eye: Vector3, sun: DirectionalLight3D, L: Dictionary, w: float, wind: Vector2, flash: float) -> void:
	global_transform = Transform3D(Basis.from_scale(Vector3.ONE * FAR), eye)
	_at += Vector2(-sin(wind.x), -cos(wind.x)) * -clampf(wind.y, 0.2, 2.0) * delta * 0.0011
	var elev := SkyCycle.elevation(Game.minutes)
	var gloom := Weather.gloom(w)
	var z := sun.global_transform.basis.z
	var up: bool = elev > -6.0
	var dir := z
	if up:                                                            # (the light is never let down to the very horizon; the sun itself is)
		var flat := Vector2(z.x, z.z).normalized() * cos(deg_to_rad(elev))
		dir = Vector3(flat.x, sin(deg_to_rad(elev)), flat.y)
	else: dir = Vector3(0, -1, 0)
	for e: Array in [["top", L.top], ["horizon", L.horizon], ["day", L.day], ["dusk", L.dusk], ["gloom", smoothstep(0.25, 0.95, w)], ["sun_dir", dir], ["flash", flash], ["drift", _at],
			["moon_dir", z if elev < -8.0 else Vector3(0, -1, 0)], ["sun_colour", Color(1.0, 0.95, 0.84).lerp(Color(1.0, 0.56, 0.30), L.dusk)],
			["cover", lerpf(0.16, 0.42, smoothstep(0.0, 0.25, w)) + 0.70 * smoothstep(0.25, 0.62, w)]]:
		_mat.set_shader_parameter(e[0], e[1])
	visible = gloom >= 0.0
