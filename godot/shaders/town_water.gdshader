// Harbour water for town scenes: a calm river surface with drifting ripples and a sky-tinted sheen.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 deep_color : source_color = vec3(0.10, 0.36, 0.48);
uniform vec3 sky_color : source_color = vec3(0.62, 0.80, 0.92);

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = wp.xz * 0.045;
	vec3 n1 = texture(normal_tex, uv + TIME * vec2(0.012, 0.007)).rgb;
	vec3 n2 = texture(normal_tex, uv * 1.9 + TIME * vec2(-0.009, 0.013)).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 0.55;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(deep_color, sky_color, fres * 0.7);
	ROUGHNESS = 0.12;
	SPECULAR = 0.55;
}
