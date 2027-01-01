// Sail cloth. The mesh is built with its full belly; this shader sets how full it is (fill: 1 = as built,
// 0 = slack and flat, -1 = blown through to the other side, e.g. a square sail taken aback), adds wind ripples
// that grow with the wind, and flapping when the sail luffs. UV2 (from tools/blender/ship_rig.py) says where the
// cloth may move: x = belly/ripple weight (0 on every edge), y = freedom to flap (0 along the yard, 0 at the
// corners where ropes are made fast). Finally the cloth is held to one side of up to 16 shrouds, stays
// and masts, given in the sail's own space by scripts/sail_clear.gd, so ropes never pass through the canvas.
shader_type spatial;
render_mode cull_disabled;

uniform float fill = 1.0;
uniform float flutter = 0.0;
uniform float wind = 1.0;
uniform float phase = 0.0;
uniform vec3 billow_axis = vec3(1.0, 0.0, 0.0);
uniform vec4 cap_a[16];          // xyz = capsule start, w = radius
uniform vec4 cap_b[16];          // xyz = its end, w = which side of the canvas it stands on (1: the side it bellies to, -1: the other)
uniform int cap_count = 0;
uniform float skin = 0.0;         // Stage 2.68: 1: its weights are reckoned one by one (scripts/rig_sim.gd): how far each stands off from where it would hang; as it was, and as it is
uniform sampler2D skin_map : filter_nearest, repeat_disable;
uniform vec4 skin_box = vec4(0.0, 0.0, 1.0, 1.0);
uniform float skin_mix = 1.0;
uniform vec4 pins[4];             // Stage 2.65: where ropes are made fast to it (xyz; w: 1 if there is one): there it does not flap
uniform float cap_flat = 0.4;    // how far apart the corners of the cloth are
uniform vec2 cap_head = vec2(0.0, 1.0);   // a square sail's head: how high it is, and how deep the sail
// Stage 1.94: shot holes and rents. wear_map: how badly torn the sail must be (tear, 0..1) for the cloth to be gone at each point (white: never).
uniform float tear = 0.0;
uniform sampler2D wear_map : hint_default_white, filter_linear_mipmap, repeat_enable;
// Stage 2.12: another sailcloth (scripts/shipwright.gd)
uniform bool cloth = false;
uniform sampler2D cloth_map : filter_linear_mipmap_anisotropic, repeat_enable;
// Stage 2.46: a bonnet: a strip of other canvas laced to the foot of the sail (scripts/ship_gear.gd). foot: where the sail's lowest point is, and how high it is
uniform bool bonnet = false;
uniform sampler2D bonnet_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 bonnet_tint : source_color = vec4(1.0);
uniform vec3 foot = vec3(0.0, 1.0, 0.0);   // (z: how the foot rises along it)
varying vec2 sail_at;             // metres along the foot, and what share of the way up
#define TW_TORN

float weight(ivec2 c) {
	c = clamp(c, ivec2(0), ivec2(8));
	return mix(texelFetch(skin_map, c, 0).r, texelFetch(skin_map, c + ivec2(0, 9), 0).r, skin_mix);
}

vec4 spline(float t) {                 // (a cubic between the weights: no creases in the canvas)
	float t2 = t * t, t3 = t2 * t;
	return vec4(-0.5 * t3 + t2 - 0.5 * t, 1.5 * t3 - 2.5 * t2 + 1.0, -1.5 * t3 + 2.0 * t2 + 0.5 * t, 0.5 * t3 - 0.5 * t2);
}

vec4 slope(float t) { return vec4(-1.5 * t * t + 2.0 * t - 0.5, 4.5 * t * t - 5.0 * t, -4.5 * t * t + 4.0 * t + 0.5, 1.5 * t * t - t); }

vec3 stands_off(vec2 at) {             // how far, and how that changes along the plane
	vec2 g = clamp((at - skin_box.xy) * skin_box.zw, vec2(0.0), vec2(7.9999));
	ivec2 c = ivec2(g);
	g -= vec2(c);
	vec4 wx = spline(g.x), wy = spline(g.y), sx = slope(g.x), sy = slope(g.y);
	vec3 o = vec3(0.0);
	for (int j = 0; j < 4; j++) {
		vec4 row = vec4(weight(c + ivec2(-1, j - 1)), weight(c + ivec2(0, j - 1)), weight(c + ivec2(1, j - 1)), weight(c + ivec2(2, j - 1)));
		float r = dot(row, wx);
		o += vec3(r * wy[j], dot(row, sx) * wy[j] * skin_box.z, r * sy[j] * skin_box.w);
	}
	return o;
}

void vertex() {
	vec3 A = billow_axis;
	vec3 v = VERTEX;
	sail_at = vec2(abs(A.x) > 0.5 ? v.z : v.x, (v.y - foot.x - foot.z * (abs(A.x) > 0.5 ? v.z : v.x)) / foot.y);
	// belly: scale the built shape along the billow axis
	float s = dot(v, A);
	v += A * s * (fill - 1.0);
	// Stage 2.65: how free it is to flap. (The models' second UV map comes in upside down, as glTF has it: until now the head of a sail and its corners, which are laced and made fast,
	// had flapped the most and its middle the least, and they swung clear of yard and sheets.)
	float slack = 1.0 - UV2.y;
	for (int i = 0; i < 4; i++) { slack *= mix(1.0, smoothstep(0.0, 1.1, distance(VERTEX, pins[i].xyz)), pins[i].w); }
	// and the head of a square sail lies along its yard, however full the rest of it is
	if (abs(A.z) > 0.5 && cap_head.y > 1.5) {
		float up = smoothstep(0.90, 1.0, 1.0 - (cap_head.x - VERTEX.y) / cap_head.y);
		v.z = mix(v.z, -0.02, up);
		v.y += 0.05 * up;
	}
	vec3 n = NORMAL;
	float np = dot(n, A);
	n = normalize(A * np + (n - A * np) * fill);
	// in-plane coordinates for the waves
	vec3 U = abs(A.x) > 0.5 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 W = normalize(cross(A, U));
	float pu = dot(v, U);
	float pw = dot(v, W);
	// Stage 2.36: what cannot be seen from afar is not worked out there: neither the ripples nor the ropes in the way
	bool near = distance(CAMERA_POSITION_WORLD, NODE_POSITION_WORLD) < 260.0;
	if (near) {
	float t = mod(TIME, 3600.0) + phase;          // (the same clock as scripts/sail_cloth.gd)
	const float sp = 2.8;                        // (Stage 2.76: the same in every wind. It had gone with the wind, and as it is multiplied by all the time gone by, each breath of air threw the ripples somewhere else)
	float ra = (0.03 + 0.05 * wind) * UV2.x * abs(fill);
	float fa = flutter * 0.37 * slack * (1.0 - skin);
	float a1 = pu * 0.9 + pw * 0.6 - t * sp;
	float a2 = pu * 0.4 - pw * 1.7 - t * sp * 1.3;
	float a3 = pu * 0.85 + pw * 0.55 - t * 7.0;
	float a4 = pu * 1.6 - pw * 0.45 - t * 11.0;
	v += A * (ra * (sin(a1) + 0.5 * sin(a2)) + fa * (sin(a3) + 0.6 * sin(a4)));
	vec3 sk = vec3(0.0);
	if (skin > 0.5) {
		sk = stands_off(vec2(abs(A.x) > 0.5 ? VERTEX.z : VERTEX.x, VERTEX.y));
		v += A * sk.x;
		vec3 P = abs(A.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		n = normalize(n - (P * sk.y + vec3(0.0, 1.0, 0.0) * sk.z) * sign(dot(n, A) + 1e-4));
	}
	float du = ra * (0.9 * cos(a1) + 0.2 * cos(a2)) + fa * (0.85 * cos(a3) + 0.96 * cos(a4));
	float dw = ra * (0.6 * cos(a1) - 0.85 * cos(a2)) + fa * (0.55 * cos(a3) - 0.27 * cos(a4));
	n = normalize(n - (U * du + W * dw) * 0.7 * sign(dot(n, A) + 1e-4));
	// Stage 2.59: held to its own side of masts, shrouds and stays (scripts/sail_clear.gd held(): the same sum)
	if (cap_count > 0) {
		bool sq = abs(A.z) > 0.5;
		float give = sq ? smoothstep(0.0, 0.07 * cap_head.y, cap_head.x - VERTEX.y) : clamp(max(UV2.x, 1.0 - UV2.y) * 8.0, 0.0, 1.0);
		float s1 = dot(v, A);
		float s0 = s1;
		vec2 q = vec2(dot(v, W), dot(v, U));
		vec2 lean = vec2(0.0);
		for (int i = 0; i < cap_count; i++) {
			vec2 a = vec2(dot(cap_a[i].xyz, W), dot(cap_a[i].xyz, U));
			vec2 ba = vec2(dot(cap_b[i].xyz, W), dot(cap_b[i].xyz, U)) - a;
			float h = clamp(dot(q - a, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
			vec2 off = q - a - ba * h;
			float o = length(off);
			float r = cap_a[i].w;
			float side = cap_b[i].w;
			float at = mix(dot(cap_a[i].xyz, A), dot(cap_b[i].xyz, A), h);
			float beyond = max(0.0, o - cap_flat - r);
			float over = (s1 - at) * side + r - 0.8 * beyond;
			if (over > 0.0 && over < 2.1) {
				s1 -= side * min(over, 1.4) * give;
				lean = beyond > 0.0 ? side * 0.8 * off / max(o, 1e-4) * give : vec2(0.0);
			}
		}
		v += A * (s1 - s0);
		n = normalize(n - (W * lean.x + U * lean.y) * 0.8 * sign(dot(n, A) + 1e-4));
	}
	}
	VERTEX = v;
	NORMAL = n;
}

#include "res://shaders/toon.gdshaderinc"
