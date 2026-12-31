// Running rigging (scripts/ship_ropes.gd). Stage 2.27: a rope's curve, its sway and its turning to face the eye are worked out here; the processor only
// says where its ends are made fast (`ends`), when they move. One column to a rope: row 0 = one end and the rope's length, row 1 = the other and its radius,
// row 2 = its own beat, and (Stage 2.56) where its belly hangs just now, swinging: ship_ropes.gd _swing. VERTEX.x = which rope, VERTEX.y = how far along (0..1), VERTEX.z = which edge (-1, 1).
shader_type spatial;

uniform sampler2D ends : filter_nearest, repeat_disable;
uniform vec3 down = vec3(0.0, -1.0, 0.0);          // in the ship's own space
uniform vec3 wind_l = vec3(0.0);
uniform float rope_t = 0.0;
uniform float swaying = 1.0;
uniform sampler2D chains : filter_nearest, repeat_disable;          // Stage 2.68: every rope as a chain of eight links (scripts/rig_sim.gd): how far each joint is from the straight line; as it was, and as it is
uniform float chained = 0.0;
uniform float sim_mix = 1.0;
uniform float swings = 0.0;                         // 1: the bellies are worked out one by one

vec3 joint(int i, int k) {
	k = clamp(k, 0, 8);
	return mix(texelFetch(chains, ivec2(i, k), 0).xyz, texelFetch(chains, ivec2(i, k + 9), 0).xyz, sim_mix);
}

void vertex() {
	int i = int(VERTEX.x + 0.5);
	vec4 A = texelFetch(ends, ivec2(i, 0), 0);
	vec4 B = texelFetch(ends, ivec2(i, 1), 0);
	vec4 own = texelFetch(ends, ivec2(i, 2), 0);
	float ph = own.x;
	vec3 a = A.xyz;
	vec3 b = B.xyz;
	float d = distance(a, b);
	float rest = A.w;
	// slack: the sag of a rope of length `rest` hanging between ends `d` apart (parabola: rest = d + 8 s^2 / 3 d)
	float sag = min(sqrt(max(0.0, 3.0 * d * (rest - d) / 8.0)), rest * 0.3) + d * 0.004;
	float gust = 0.6 + 0.4 * sin(rope_t * 0.7);
	float sway = (sin(rope_t * 1.6 + ph) * 0.18 + sin(rope_t * 2.9 + ph * 1.7) * 0.07) * swaying;
	vec3 across = cross(wind_l, down);
	float al = length(across);
	vec3 off = down * sag + wind_l * sag * 0.45 * gust + (al > 0.0001 ? across / al : vec3(0.0)) * sag * sway;
	if (swings > 0.5) off = own.yzw + texelFetch(ends, ivec2(i, 3), 0).xyz;          // (row 3, Stage 2.59: how far it stands off from the canvas it lies against)
	vec3 c = (a + b) * 0.5 + off * 2.0;
	float u = VERTEX.y;
	float edge = VERTEX.z;
	vec3 p = a * (1.0 - u) * (1.0 - u) + c * 2.0 * (1.0 - u) * u + b * u * u;
	vec3 along = (c - a) * (1.0 - u) + (b - c) * u;
	if (chained > 0.5) {
		float f = min(u * 8.0, 7.999);
		int k = int(f);
		f -= float(k);
		vec3 q0 = joint(i, k - 1), q1 = joint(i, k), q2 = joint(i, k + 1), q3 = joint(i, k + 2);
		if (k == 0) q0 = q1 * 2.0 - q2;
		if (k == 7) q3 = q2 * 2.0 - q1;
		vec3 m1 = (q2 - q0) * 0.5, m2 = (q3 - q1) * 0.5;
		float f2 = f * f, f3 = f2 * f;
		p = mix(a, b, u) + q1 * (2.0 * f3 - 3.0 * f2 + 1.0) + m1 * (f3 - 2.0 * f2 + f) + q2 * (3.0 * f2 - 2.0 * f3) + m2 * (f3 - f2);
		along = (b - a) / 8.0 + (q1 - q2) * (6.0 * f2 - 6.0 * f) + m1 * (3.0 * f2 - 4.0 * f + 1.0) + m2 * (3.0 * f2 - 2.0 * f);
	}
	mat3 mv = mat3(MODELVIEW_MATRIX);
	vec3 eye = -(transpose(mv) * MODELVIEW_MATRIX[3].xyz) / max(dot(mv[0], mv[0]), 1e-6);
	vec3 to_eye = eye - p;
	vec3 side = cross(along, to_eye);
	VERTEX = p + side / max(length(side), 1e-5) * (B.w * 1.1 * edge);
	NORMAL = normalize(to_eye);
}

#include "res://shaders/toon.gdshaderinc"
