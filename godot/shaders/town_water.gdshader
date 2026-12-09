// Harbour water for town scenes: a calm river surface with drifting ripples and a sky-tinted sheen.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 deep_color : source_color = vec3(0.10, 0.36, 0.48);
uniform vec3 sky_color : source_color = vec3(0.62, 0.80, 0.92);
uniform float chop = 0.0;             // weather: 0 calm ... 1 storm-whipped
global uniform float daylight;

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = wp.xz * 0.045;
	float sp = 1.0 + chop * 2.5;
	vec3 n1 = texture(normal_tex, uv + TIME * vec2(0.012, 0.007) * sp).rgb;
	vec3 n2 = texture(normal_tex, uv * (1.9 + chop) + TIME * vec2(-0.009, 0.013) * sp).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 0.55 + chop * 0.9;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 sky = mix(sky_color, vec3(0.5, 0.53, 0.56), chop);
	vec3 deep = mix(deep_color, vec3(0.16, 0.24, 0.28), chop);
	ALBEDO = mix(deep, sky, fres * 0.7) * mix(0.22, 1.0, daylight);
	ROUGHNESS = 0.12;
	SPECULAR = 0.55;
}
