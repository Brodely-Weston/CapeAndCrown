// Sail cloth. The mesh is built with its full belly; this shader sets how full it is (fill: 1 = as built,
// 0 = slack and flat, -1 = blown through to the other side, e.g. a square sail taken aback), adds wind ripples
// that grow with the wind, and flapping when the sail luffs. UV2 (from tools/blender/ship_rig.py) says where the
// cloth may move: x = belly/ripple weight (0 on every edge), y = freedom to flap (0 along the yard, 0 at the
// corners where ropes are made fast). Finally every vertex is pushed out of up to 16 capsules — shrouds, stays,
// masts — given in the sail's own space by scripts/ship.gd, so ropes never pass through the canvas.
shader_type spatial;
render_mode cull_disabled;

uniform float fill = 1.0;
uniform float flutter = 0.0;
uniform float wind = 1.0;
uniform float phase = 0.0;
uniform vec3 billow_axis = vec3(1.0, 0.0, 0.0);
uniform vec4 cap_a[16];          // xyz = capsule start, w = radius
uniform vec4 cap_b[16];          // xyz = capsule end
uniform int cap_count = 0;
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

void vertex() {
	vec3 A = billow_axis;
	vec3 v = VERTEX;
	sail_at = vec2(abs(A.x) > 0.5 ? v.z : v.x, (v.y - foot.x - foot.z * (abs(A.x) > 0.5 ? v.z : v.x)) / foot.y);
	// belly: scale the built shape along the billow axis
	float s = dot(v, A);
	v += A * s * (fill - 1.0);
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
	float sp = 1.6 + wind * 2.4;
	float ra = (0.03 + 0.05 * wind) * UV2.x * abs(fill);
	float fa = flutter * (0.05 + 0.32 * UV2.y);
	float a1 = pu * 0.9 + pw * 0.6 - t * sp;
	float a2 = pu * 0.4 - pw * 1.7 - t * sp * 1.3;
	float a3 = pu * 0.85 + pw * 0.55 - t * 7.0;
	float a4 = pu * 1.6 - pw * 0.45 - t * 11.0;
	v += A * (ra * (sin(a1) + 0.5 * sin(a2)) + fa * (sin(a3) + 0.6 * sin(a4)));
	float du = ra * (0.9 * cos(a1) + 0.2 * cos(a2)) + fa * (0.85 * cos(a3) + 0.96 * cos(a4));
	float dw = ra * (0.6 * cos(a1) - 0.85 * cos(a2)) + fa * (0.55 * cos(a3) - 0.27 * cos(a4));
	n = normalize(n - (U * du + W * dw) * 0.7 * sign(dot(n, A) + 1e-4));
	// out of the way of the rigging
	for (int i = 0; i < cap_count; i++) {
		vec3 a = cap_a[i].xyz;
		vec3 ba = cap_b[i].xyz - a;
		float h = clamp(dot(v - a, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
		vec3 c = a + ba * h;
		vec3 d = v - c;
		float dist = length(d);
		float r = cap_a[i].w;
		if (dist < r) {
			v = c + (dist > 1e-4 ? d / dist : A) * r;
		}
	}
	}
	VERTEX = v;
	NORMAL = n;
}

#include "res://shaders/toon.gdshaderinc"
