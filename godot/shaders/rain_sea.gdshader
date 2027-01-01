// Stage 2.82: where raindrops strike the sea round the ship: as rain_splash.gdshader draws them, but each finds its own place here, on the very waves the sea is drawn with. (1,800 places a third of a second had been worked
// out by the processor: 0.7 ms of every frame in a storm.)
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;

#include "res://shaders/waves.gdshaderinc"
#include "res://shaders/screen_colour.gdshaderinc"

uniform float now = 0.0;
uniform float day = 1.0;
uniform float amount = 0.5;
uniform float size = 0.2;
uniform float reach = 36.0;
uniform float wide = 150.0;                     // Stage 2.84: .. and out to here, more thinly, in bigger splashes: they are seen from farther off
const float NEAR = 1800.0;                      // so many of them within reach
uniform vec2 about = vec2(0.0);                 // the ship, metres from the origin
uniform vec2 eye_from = vec2(0.0);              // the origin, in the world
uniform int hull_n = 0;
uniform vec4 hull_a[8];
uniform vec2 hull_b[8];
varying float age;
varying float up;

vec3 hash3(vec2 p) {
	vec3 q = vec3(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)), dot(p, vec2(419.2, 371.9)));
	return fract(sin(q) * 43758.5453);
}

void vertex() {
	float i = float(INSTANCE_ID);
	float life = 0.26 + 0.12 * fract(i * 0.6180340);
	float t = now / life + fract(i * 0.7548777);
	vec3 h = hash3(vec2(i * 0.137, mod(floor(t), 977.0)));
	age = fract(t);
	up = COLOR.r;
	vec2 p = about + vec2(cos(h.x * 6.2831853), sin(h.x * 6.2831853)) * (i < NEAR ? pow(h.y, 0.62) * reach : mix(reach * 0.7, wide, pow(h.y, 0.72)));
	bool dry = h.z > amount;
	for (int k = 0; k < hull_n && !dry; k++) {
		vec2 dd = p - hull_a[k].xy;
		vec2 q = vec2(dot(dd, hull_a[k].zw), dd.x * hull_a[k].w - dd.y * hull_a[k].z) / (hull_b[k] + 0.3);
		dry = dot(q, q) < 1.0;
	}
	if (dry) { POSITION = vec4(0.0, 0.0, -9.0, 1.0); }
	else {
		float y = waves(p, 1.0).x;
		vec2 m = map_uv(p);
		if (m.x > 0.0 && m.y > 0.0 && m.x < 1.0 && m.y < 1.0) { y = max(y, textureLod(height_map, m, 0.0).r); }
		float s = size * (0.6 + 0.55 * fract(h.z * 37.0)) * (i < NEAR ? 1.0 - 0.45 * smoothstep(0.7, 1.0, h.y) : (1.25 + 1.5 * h.y) * (1.0 - 0.6 * smoothstep(0.8, 1.0, h.y)));
		float ca = cos(h.y * 40.0), sa = sin(h.y * 40.0);
		vec3 v = VERTEX;
		v.xz = mat2(vec2(ca, sa), vec2(-sa, ca)) * v.xz * s * mix(mix(0.35, 1.0, sqrt(age)), 0.55, up);
		v.y *= s * sin(min(1.0, age * 1.25) * PI) * 0.65;
		VERTEX = (VIEW_MATRIX * vec4(vec3(p.x + eye_from.x, y + 0.03, p.y + eye_from.y) + v, 1.0)).xyz;
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a;
	if (up < 0.5) {
		float d = length(p);
		a = smoothstep(0.62, 0.80, d) * (1.0 - smoothstep(0.84, 1.0, d)) * (1.0 - age) * 0.85;
	} else {
		float x = p.x, y = 1.0 - UV.y;                       // three drops on their threads
		float t = 0.0;
		for (int i = -1; i < 2; i++) {
			float c = float(i) * (0.16 + 0.45 * y), h = i == 0 ? 1.0 : 0.68;
			t = max(t, (1.0 - smoothstep(0.03, 0.13, abs(x - c))) * step(y, h));
		}
		a = t * (1.0 - age * age) * 0.95;
	}
	ALBEDO = to_light(vec3(0.93, 0.97, 1.0) * mix(0.30, 1.0, day));
	ALPHA = a;
}
