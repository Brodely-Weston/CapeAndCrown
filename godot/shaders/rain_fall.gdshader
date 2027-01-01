// Stage 2.82: falling rain (scripts/weather_fx.gd). Every drop has a place of its own in a block of air that repeats in all directions, and falls through it; only the block round the eye is drawn. So nothing is reckoned
// for it from frame to frame, the drops stay where they are in the world however fast the eye moves, and they slant as they fall. (It was 7,000 particles, upright whatever the wind did, some of them right before the eye.)
// VERTEX: a drop's place in the block (0 to 1); UV: which corner of its streak; COLOR: r its rank (it falls when it rains harder than that), g how fast, b 0 near, 1 in the great block farther off.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;

#include "res://shaders/screen_colour.gdshaderinc"

uniform vec3 fallen = vec3(0.0);        // how far drops have come so far, within 1440 m (all blocks go into that, at each of the speeds)
uniform vec3 eye = vec3(0.0);           // where the eye is, within 1440 m
uniform vec3 fall = vec3(0.0, -24.0, 0.0);
uniform float amount = 0.5;
uniform float day = 1.0;

varying float a;

void vertex() {
	vec3 block = COLOR.b > 0.5 ? vec3(72.0, 48.0, 72.0) : vec3(24.0, 16.0, 24.0);
	float fast = (17.0 + floor(COLOR.g * 3.999) * 2.0) / 20.0;
	vec3 r = mod(VERTEX * block + fallen * fast - eye, block) - block * 0.5;
	float dist = length(r);
	vec3 e = abs(r) / (block * 0.5);
	a = COLOR.r < amount ? smoothstep(1.6, 4.5, dist) * (1.0 - smoothstep(0.75, 1.0, max(e.x, max(e.y, e.z)))) : 0.0;
	if (COLOR.b > 0.5) { a *= smoothstep(9.0, 13.0, dist); }
	if (a <= 0.0) { POSITION = vec4(0.0, 0.0, -9.0, 1.0); }
	else {
		vec3 along = normalize(fall);
		vec3 side = normalize(cross(along, r));
		vec3 v = r + along * (UV.y - 0.5) * mix(0.75, 1.9, COLOR.b) * fast + side * (UV.x - 0.5) * (0.010 + dist * 0.0011);
		VERTEX = mat3(VIEW_MATRIX) * v;
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	ALBEDO = to_light(vec3(0.80, 0.86, 0.94) * mix(0.30, 1.0, day));
	ALPHA = a * 0.42 * (1.0 - abs(UV.x * 2.0 - 1.0) * 0.6) * smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.9, UV.y);
}
