// Stage 2.68: what is in a town's windows, to be looked through from near by, in at the rooms and out at the street: leaded glass, greenish and not quite clear, where people could pay for it (panes: its lead is
// drawn by its own picture); a thin oiled linen or horn in the houses that had none. From farther off than there are rooms furnished behind it (town_walk.gd NEAR_ROOMS) it is as it was: a pane one does
// not see into.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_opaque;

uniform vec4 albedo : source_color = vec4(0.93, 0.88, 0.72, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_texture = false;
uniform bool leaded = false;
uniform vec4 emission : source_color = vec4(0.0);
global uniform float daylight;

#include "res://shaders/cutaway.gdshaderinc"

void fragment() {
	if (tw_cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, -0.1)) { discard; }
	vec3 c = albedo.rgb;
	float lead = 0.0;
	if (use_texture) {
		vec3 t = texture(albedo_texture, UV).rgb;
		c *= t;
		lead = leaded ? 1.0 - smoothstep(0.08, 0.24, dot(t, vec3(0.3, 0.5, 0.2))) : 0.0;
	}
	float light = mix(0.16, 1.0, daylight);
	float far = smoothstep(9.0, 14.5, length(VERTEX));
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));                 // (seen aslant it mirrors the sky)
	float mirror = pow(edge, 3.0) * (leaded ? 0.75 : 0.25);
	vec3 sky = vec3(0.70, 0.82, 0.92) * light;
	vec3 body = c * light + emission.rgb * mix(0.06, 0.6, daylight);
	float a = leaded ? 0.24 : 0.36;
	ALBEDO = mix(mix(body, sky, mirror * (1.0 - lead)), body, far * 0.6);
	ALPHA = max(max(mix(a, 1.0, mirror), lead), far);
}
