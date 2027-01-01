class_name TownSky
extends MeshInstance3D
## Stage 2.68: the sky, to look at: what the weather is, the hour (Game.minutes) and the wind say. One ball about the eye, one picture of clouds; the shader does the rest (shaders/town_sky.gdshader).
## Stage 2.82: at sea too, where every cloud had been five or six balls of 170 triangles. The clouds hang over the map where Weather has them: they go by as one sails under them, and throw their shadows.

const WIDE := 100.0

var _mat: ShaderMaterial
var _given := {}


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
	_mat.render_priority = -100
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16000.0


func _give(k: String, v: Variant) -> void:
	if _given.get(k) == v: return
	_given[k] = v
	_mat.set_shader_parameter(k, Vector3(v.r, v.g, v.b) if v is Color else v)


## L: what SkyCycle.apply gave; w: Weather.local; origin: what the scene's (0, 0) is in the world; minutes: the time of day (the game's own, if none is given).
func update(eye: Vector3, sun: DirectionalLight3D, L: Dictionary, w: float, flash: float, origin := Vector2.ZERO, minutes := -1.0) -> void:
	global_transform = Transform3D(Basis.from_scale(Vector3.ONE * WIDE), eye)
	var elev := SkyCycle.elevation(Game.minutes if minutes < 0.0 else minutes)
	var z := sun.global_transform.basis.z
	var dir := Vector3(0, -1, 0)
	if elev > -6.0:                                                   # (the light is never let down to the very horizon; the sun itself is)
		var flat := Vector2(z.x, z.z).normalized() * cos(deg_to_rad(elev))
		dir = Vector3(flat.x, sin(deg_to_rad(elev)), flat.y)
	_give("eye", Vector2(eye.x, eye.z) + origin)
	_give("top", L.top)
	_give("horizon", L.horizon)
	_give("day", L.day)
	_give("dusk", L.dusk)
	_give("gloom", smoothstep(0.25, 0.95, w))
	_give("sun_dir", dir)
	_give("moon_dir", z if elev < -8.0 else Vector3(0, -1, 0))
	_give("sun_colour", L.sun_colour)
	_give("flash", flash)
