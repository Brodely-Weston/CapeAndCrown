// Very thin inverted-hull outline (a soft ink line), used as a next_pass on ships and buildings.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.24, 0.17, 0.12, 1.0);
uniform float outline_width = 0.018;

void vertex() {
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * outline_width * clamp(d / 45.0, 0.6, 3.0);
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
