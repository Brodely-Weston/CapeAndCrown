// Foam wake ribbon behind a moving ship. Vertex colour alpha fades with age; UV.x runs across the ribbon.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float f = texture(foam_tex, vec2(UV.x * 1.5, UV.y)).r;
	float edges = smoothstep(0.55, 1.0, across) * 0.8 + 0.35;
	float a = COLOR.a * smoothstep(0.18, 0.5, f * edges + (1.0 - across) * 0.2) * (1.0 - smoothstep(0.85, 1.0, across));
	ALBEDO = vec3(0.97, 0.99, 1.0);
	ALPHA = clamp(a, 0.0, 1.0);
}
