extends SceneTree
## Stage 2.27: the sea as it is drawn and as ships ride it are one and the same (shaders/waves.gdshaderinc and World.wave_height), in every weather, off
## shore and on, and as exactly at the far end of the map as at Lisbon. Needs a renderer:  xvfb-run godot --rendering-driver opengl3 -s tests/waves_test.gd
## Without one (--headless) only what the processor does is looked at.

const N := 64
var bad := 0


func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool, more := "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["ok  " if yes else "FAIL", what, ("  --  " + more) if more != "" else ""])


func _run() -> void:
	await process_frame
	var W: Node = root.get_node("World")
	W.set_process(false)
	W.time = 5000.0
	# a hull's five heights are five wave heights
	var worst := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var places: Array = [Vector2(16193, -3797)]
	while places.size() < 40:
		var q := Vector2(W.x0 + rng.randf() * W.tw * W.cell, W.z0 + (0.2 + 0.6 * rng.randf()) * W.th * W.cell)
		if W.coast_distance(q.x, q.y) > 20.0: places.append(q)
	for st: float in [0.0, 0.5, 1.0]:
		W.storm = st
		for q: Vector2 in places:
			W.sea_wind = Vector2.from_angle(rng.randf() * TAU)
			var h := rng.randf() * TAU
			var f := Vector2(-sin(h), -cos(h))
			var got: PackedFloat32Array = W.hull_heights(q.x, q.y, f.x, f.y, 12.0, 5.0)
			var l := Vector2(-cos(h), sin(h)) * 5.0
			var at: Array = [q, q + f * 12.0, q - f * 12.0, q + l, q - l]
			for i in 5: worst = maxf(worst, absf(got[i] - W.wave_height(at[i].x, at[i].y)))
	ok("a hull's five heights are those of the sea", worst < 0.25, "%.3f m at most" % worst)
	# the seas come in sets: the highest crest in a minute is not the same from minute to minute
	W.storm = 0.4
	var tops: Array = []
	for m in 10:
		var top := 0.0
		for k in 30: top = maxf(top, W.wave_height(-12000.0, -2000.0, 1000.0 + m * 30.0 + k))
		tops.append(top)
	ok("the seas come in sets", tops.max() > tops.min() * 1.35, "highest crest in each half minute %.2f .. %.2f m" % [tops.min(), tops.max()])
	if DisplayServer.get_name() == "headless":
		print("WAVES TEST ", "PASSED (processor only)" if bad == 0 else "FAILED (%d)" % bad)
		quit(1 if bad else 0)
		return
	# the shader's heights, read back from a picture: a flat square of N x N places, one to a pixel, its height as a colour
	var vp := SubViewport.new()
	vp.size = Vector2i(N, N)
	vp.use_hdr_2d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://shaders/waves.gdshaderinc"
uniform float span = 1.0;
uniform int what = 0;
void fragment() {
	vec4 w = waves((UV - 0.5) * span, 1.0);
	float v = what == 0 ? w.x / 16.0 : (what == 1 ? w.y : w.z);
	v = clamp(v * 0.5 + 0.5, 0.0, 1.0) * 255.0;
	COLOR = vec4(floor(v) / 255.0, fract(v), 0.0, 1.0);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	W.set_wave_maps(mat)
	var r := ColorRect.new()
	r.size = Vector2(N, N)
	r.material = mat
	vp.add_child(r)
	vp.use_hdr_2d = false
	for c: Array in [["off Lisbon, calm", Vector2(16193, -3797), 0.0], ["the open Atlantic, a gale", Vector2(-12000, -2000), 1.0], ["a beach", places[0], 0.6], ["the far side of the world", Vector2(W.x0 + W.tw * W.cell * 0.97, 9000), 0.7], ["the Pacific", Vector2(W.x0 + W.tw * W.cell * 0.9, 12000), 1.0]]:
		W.storm = c[2]
		W.sea_wind = Vector2(0.6, -0.8)
		var o: Vector2 = c[1]
		if c[0] == "a beach":
			for k in 4000:
				var q := o + Vector2.from_angle(k * 0.37) * k * 2.0
				if W.coast_distance(q.x, q.y) > 60.0 and W.coast_distance(q.x, q.y) < 75.0: o = q; break
		W.update_height_window(o, true)
		W.set_waves(mat, o.x, o.y)
		var span := 120.0
		mat.set_shader_parameter("span", span)
		var im: Array = []
		for w in 3:
			mat.set_shader_parameter("what", w)
			await process_frame
			await RenderingServer.frame_post_draw
			im.append(vp.get_texture().get_image())
		var off := 0.0
		var slope := 0.0
		var high := 0.0
		for j in range(0, N, 3):
			for i in range(0, N, 3):
				var x: float = o.x + ((i + 0.5) / N - 0.5) * span
				var z: float = o.y + ((j + 0.5) / N - 0.5) * span
				var v: Array = im.map(func(m: Image) -> float:
					var p := m.get_pixel(i, j)
					return (roundf(p.r * 255.0) + p.g) / 255.0 * 2.0 - 1.0)
				var h: float = W.wave_height(x, z)
				high = maxf(high, absf(h))
				off = maxf(off, absf(h - v[0] * 16.0))
				slope = maxf(slope, maxf(absf(v[1] - (W.wave_height(x + 0.5, z) - W.wave_height(x - 0.5, z))), absf(v[2] - (W.wave_height(x, z + 0.5) - W.wave_height(x, z - 0.5)))))
		ok("%s: drawn as it is ridden" % c[0], off < 0.06, "off by %.3f m at most, of seas %.2f m high" % [off, high])
		ok("%s: and its slopes too" % c[0], slope < 0.06, "%.3f at most" % slope)
	print("WAVES TEST ", "PASSED" if bad == 0 else "FAILED (%d)" % bad)
	quit(1 if bad else 0)
