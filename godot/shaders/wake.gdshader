// Foam wake ribbon behind a moving ship. Vertex colour alpha fades with age; UV.x runs across the ribbon.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

// Stage 1.70: drawn a little toward the eye (PULL metres along the line of sight), so the sea's own surface cannot
// cover it. The ocean is drawn as a mesh of straight-sided triangles a few metres across, and between its vertices
// it sags below a wave's true crest and bridges above its true trough by a few tenths of a metre in a heavy sea --
// more than the ribbon's own lift above the exact wave height -- so a sea running across the wake hid it in bands.
const float PULL = 0.45;

void vertex() {
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(VERTEX);
	VERTEX -= VERTEX / max(d, 0.001) * min(PULL, d * 0.5);
}

uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float f = texture(foam_tex, vec2(UV.x * 1.5, UV.y)).r;
	float edges = smoothstep(0.55, 1.0, across) * 0.8 + 0.35;
	float a = COLOR.a * smoothstep(0.18, 0.5, f * edges + (1.0 - across) * 0.2) * (1.0 - smoothstep(0.85, 1.0, across));
	ALBEDO = vec3(0.97, 0.99, 1.0);
	ALPHA = clamp(a, 0.0, 1.0);
}
