class_name SkyCycle
## Day/night lighting shared by the sea and every town, driven by the one game clock (Game.minutes), so the
## sun, sky and ambient light match wherever the player is. `gloom` (0..1, from Weather) greys and darkens it all;
## `flash` (0..1) is a lightning flash.

const SKY_DAY := [Color(0.22, 0.48, 0.86), Color(0.74, 0.86, 0.95)]
const SKY_DUSK := [Color(0.28, 0.32, 0.60), Color(0.98, 0.62, 0.40)]
const SKY_NIGHT := [Color(0.02, 0.04, 0.10), Color(0.07, 0.10, 0.18)]
const SKY_STORM := [Color(0.30, 0.33, 0.37), Color(0.52, 0.55, 0.58)]


## Sun elevation in degrees for a clock time (negative = below the horizon).
## (Stage 1.70: the sun no longer drops from the horizon to 12 degrees below it in one instant at 20:24, nor jumps back
## at 05:36 -- the light went out at once. It goes on down at the pace it set, to 12 below, and comes up the same.)
static func elevation(minutes: float) -> float:
	var h := fposmod(minutes / 60.0, 24.0)
	if h > 5.6 and h < 20.4:
		return sin(PI * (h - 5.6) / 14.8) * 62.0
	var since := h - 20.4 if h >= 20.4 else h + 24.0 - 20.4          # hours since sunset
	var until := 5.6 - h if h <= 5.6 else 5.6 + 24.0 - h              # ...and to sunrise
	return -minf(12.0, 62.0 * PI / 14.8 * minf(since, until))


## Light the scene. `sun_yaw0` turns the sun's path to suit the scene's axes. Returns
## {day, dusk, horizon, top, sun_dir} for anything else that needs to follow the light (water, clouds, lamps).
static func apply(sun: DirectionalLight3D, env: Environment, minutes: float, gloom: float, flash: float, sky_update: bool,
		sun_yaw0 := 0.0, ambient_max := 0.95) -> Dictionary:
	var h := fposmod(minutes / 60.0, 24.0)
	var elev := elevation(minutes)
	var day := smoothstep(-4.0, 10.0, elev)
	var dusk := clampf(1.0 - absf(elev - 3.0) / 13.0, 0.0, 1.0) * (1.0 - gloom * 0.8)
	var cover := clampf(gloom, 0.0, 1.0)
	# the sun, and the moon after dusk: (Stage 1.70) handed over between 4 and 9 degrees below the horizon -- the
	# light swinging round to the moon's quarter and cooling -- instead of switched in one frame
	var hs := clampf(h if h > 3.0 else h + 24.0, 5.0, 21.0)            # (the sun's path held at its ends at night)
	var sun_rot := Vector3(-maxf(elev, 3.0), sun_yaw0 + lerpf(105.0, -105.0, (hs - 5.6) / 14.8), 0.0)
	var sun_col := Color(1.0, 0.97, 0.9).lerp(Color(1.0, 0.6, 0.36), dusk).lerp(Color(0.8, 0.84, 0.9), cover)
	var sun_en := lerpf(0.15, 1.1, day) * lerpf(1.0, 0.22, cover)
	var moon_rot := Vector3(-48.0, sun_yaw0 + 210.0, 0.0)
	var moon_col := Color(0.55, 0.66, 0.95)
	var moon_en := 0.16 * lerpf(1.0, 0.3, cover)
	var mw := smoothstep(-4.0, -9.0, elev)
	if mw <= 0.0:
		sun.rotation_degrees = sun_rot
	elif mw >= 1.0:
		sun.rotation_degrees = moon_rot
	else:
		var qa := Basis.from_euler(sun_rot * (PI / 180.0)).get_rotation_quaternion()
		var qb := Basis.from_euler(moon_rot * (PI / 180.0)).get_rotation_quaternion()
		sun.basis = Basis(qa.slerp(qb, mw))
	sun.light_color = sun_col.lerp(moon_col, mw)
	sun.light_energy = lerpf(sun_en, moon_en, mw)
	sun.shadow_opacity = lerpf(1.0, 0.25, cover)
	var amb := lerpf(0.34, ambient_max, day) * lerpf(1.0, 0.72, cover)
	env.ambient_light_energy = amb + flash * 1.1
	env.ambient_light_color = Color(0.36, 0.44, 0.66).lerp(Color(0.80, 0.80, 0.84), day).lerp(Color(0.62, 0.66, 0.72), cover * day).lerp(Color(0.85, 0.9, 1.0), flash)
	if flash > 0.0:
		sun.light_energy += flash * 0.7
		sun.light_color = sun.light_color.lerp(Color(0.85, 0.9, 1.0), flash)
	var storm_top: Color = SKY_STORM[0].lerp(SKY_NIGHT[0], 1.0 - day)
	var storm_hor: Color = SKY_STORM[1].lerp(SKY_NIGHT[1], 1.0 - day)
	var top: Color = SKY_NIGHT[0].lerp(SKY_DAY[0], day).lerp(SKY_DUSK[0], dusk * 0.6).lerp(storm_top, cover)
	var hor: Color = SKY_NIGHT[1].lerp(SKY_DAY[1], day).lerp(SKY_DUSK[1], dusk * 0.8).lerp(storm_hor, cover)
	if flash > 0.0:
		top = top.lerp(Color(0.75, 0.8, 0.95), flash * 0.7)
		hor = hor.lerp(Color(0.85, 0.88, 0.98), flash * 0.7)
	if sky_update:
		# (Stage 2.27: only when it has changed enough to see: every change has the whole sky drawn again, and the light it gives worked out from it)
		var sm := env.sky.sky_material as ProceduralSkyMaterial
		var was := sm.sky_top_color - top
		var was2 := sm.sky_horizon_color - hor
		if maxf(maxf(maxf(absf(was.r), absf(was.g)), absf(was.b)), maxf(maxf(absf(was2.r), absf(was2.g)), absf(was2.b))) > 0.003 \
				or absf(sm.sun_angle_max - lerpf(30.0, 0.0, cover)) > 0.3: _paint(sm, top, hor, lerpf(30.0, 0.0, cover))
	env.fog_light_color = hor
	RenderingServer.global_shader_parameter_set("daylight", day * lerpf(1.0, 0.6, cover))
	# (Stage 2.82: where the clouds' shadows lie, and how deep; shaders/sky_weather.gdshaderinc)
	var z := sun.global_transform.basis.z
	RenderingServer.global_shader_parameter_set("wx_sun", Vector4(z.x / maxf(z.y, 0.3) * 900.0, z.z / maxf(z.y, 0.3) * 900.0, 0.24 * (day if mw <= 0.0 else 0.4 * mw), 0.0))
	return {"day": day, "dusk": dusk, "horizon": hor, "top": top, "sun_dir": z, "moon": mw * (1.0 - cover), "sun_colour": Color(1.0, 0.95, 0.84).lerp(Color(1.0, 0.56, 0.30), dusk)}


static func _paint(sm: ProceduralSkyMaterial, top: Color, hor: Color, sun_angle: float) -> void:
	sm.sky_top_color = top
	sm.sky_horizon_color = hor
	sm.ground_horizon_color = hor
	sm.ground_bottom_color = top.darkened(0.3)
	sm.sun_angle_max = sun_angle
