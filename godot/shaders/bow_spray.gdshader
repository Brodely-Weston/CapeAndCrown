// Stage 2.84: the water a bow throws up as it comes down off a wave (scripts/bow_spray.gd): two sheets of it, one to each side, torn into drops, and the white water they leave on the sea.
// Every drop is reckoned here from its number and the moment of the blow; the processor says only where, when, which way and how hard, once to a blow.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;

#include "res://shaders/waves.gdshaderinc"
#include "res://shaders/screen_colour.gdshaderinc"

const int SLOTS = 6;
const float EACH = 260.0;                       // drops to a blow
const float FLAT = 26.0;                        // of them, patches of foam on the water
uniform vec4 blow_a[6];                         // where the stem is, metres from the node (x, z); which way she goes (x, z)
uniform vec4 blow_b[6];                         // seconds since; how hard (0: nothing); her half breadth there; how fast she goes
uniform float blow_y[6];
uniform float day = 1.0;
varying float age;
varying float flatness;
varying float seed;

// half her breadth so far abaft the stem: nothing of it is ever inside her
float side_at(float back, float half_) { return half_ * sqrt(clamp(back / (half_ * 2.6), 0.0, 1.0)) * 1.06 + 0.10; }

float rnd(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	int s = INSTANCE_ID / int(EACH);
	float i = float(INSTANCE_ID) - float(s) * EACH;
	vec4 A = blow_a[s], B = blow_b[s];
	float k = B.y;
	float n = float(INSTANCE_ID) * 1.37 + 3.0;
	float r1 = rnd(n), r2 = rnd(n + 11.1), r3 = rnd(n + 23.7), r4 = rnd(n + 37.3);
	seed = r4;
	flatness = i < FLAT ? 1.0 : 0.0;
	float life = flatness > 0.5 ? 1.8 + 1.4 * r1 : (0.55 + 0.75 * r1) * (0.75 + 0.45 * k);
	float t = B.x - (flatness > 0.5 ? 0.12 + 0.3 * r2 : 0.22 * r2 * r2);
	age = t / life;
	if (k <= 0.0 || t <= 0.0 || age >= 1.0) { POSITION = vec4(0.0, 0.0, -9.0, 1.0); }
	else {
		float side = mod(i, 2.0) < 0.5 ? -1.0 : 1.0;
		vec2 f = A.zw, l = vec2(-A.w, A.z) * side;
		float back = r3 * (0.8 + B.z * 1.2);                                   // along the bow, from the stem aft
		vec2 stem = A.xy - f * back;
		if (flatness > 0.5) {
			float on = B.w * 0.45 * (1.0 - exp(-t));
			vec2 p = stem + f * on + l * (side_at(back + B.w * t - on, B.z) + (0.3 + 2.4 * k * r1) * (0.3 + sqrt(age)));
			float y = waves(p, 1.0).x;
			float size = (0.7 + 1.5 * k) * (0.35 + 0.9 * sqrt(age)) * (0.7 + 0.6 * r4);
			float ca = cos(r2 * 6.28), sa = sin(r2 * 6.28);
			vec2 v = mat2(vec2(ca, sa), vec2(-sa, ca)) * (UV * 2.0 - 1.0) * size;
			VERTEX = (VIEW_MATRIX * vec4((MODEL_MATRIX * vec4(p.x + v.x, 0.0, p.y + v.y, 1.0)).xyz + vec3(0.0, y + 0.06, 0.0), 1.0)).xyz;
		} else {
			float out_ = (1.3 + 3.6 * r1) * (0.55 + 0.75 * k);
			float up = (2.0 + 4.6 * r2 * (1.0 - 0.35 * r1)) * (0.5 + 0.75 * k);
			float drag = 1.0 - exp(-t * 1.1);
			float on = B.w * (0.70 + 0.28 * r4) * (1.0 - exp(-t * 0.45)) / 0.45;
			vec2 p = stem + f * on + l * (side_at(max(0.0, back + B.w * t - on), B.z) + out_ * drag / 1.1);
			float y = blow_y[s] + 0.15 + up * t - 4.6 * t * t;
			float size = (0.07 + 0.19 * r4 * r4 + 0.07 * k) * (0.55 + 1.2 * age);
			vec3 at = (VIEW_MATRIX * vec4((MODEL_MATRIX * vec4(p.x, 0.0, p.y, 1.0)).xyz + vec3(0.0, y, 0.0), 1.0)).xyz;
			vec3 v = mat3(VIEW_MATRIX) * vec3(l.x * out_ * 0.5, up - 9.2 * t, l.y * out_ * 0.5);          // (drawn out the way it flies)
			vec2 d = length(v.xy) > 0.05 ? normalize(v.xy) : vec2(0.0, 1.0);
			vec2 q = UV * 2.0 - 1.0;
			float longer = 1.0 + 0.16 * min(length(v), 7.0);
			VERTEX = at + vec3((d * q.y * longer + vec2(d.y, -d.x) * q.x) * size, 0.0);
		}
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float ang = atan(p.y, p.x);
	float a;
	if (flatness > 0.5) {
		float edge = 0.78 + 0.13 * sin(ang * 5.0 + seed * 40.0) + 0.07 * sin(ang * 11.0 + seed * 90.0);
		float holes = 0.5 + 0.5 * sin(p.x * 9.0 + seed * 31.0) * sin(p.y * 8.0 + seed * 17.0);
		a = (1.0 - smoothstep(edge - 0.16, edge, d)) * mix(1.0, smoothstep(0.25, 0.6, holes), smoothstep(0.1, 0.7, age)) * (1.0 - age) * 0.62;
	} else {
		float edge = 0.80 + 0.14 * sin(ang * 3.0 + seed * 50.0);
		a = (1.0 - smoothstep(edge - 0.25, edge, d)) * (1.0 - smoothstep(0.55, 1.0, age)) * 0.86;
	}
	vec3 c = mix(vec3(0.97, 0.99, 1.0), vec3(0.78, 0.88, 0.94), clamp(p.y * 0.4 + 0.3, 0.0, 1.0));
	ALBEDO = to_light(c * mix(0.26, 1.0, day));
	ALPHA = a;
}
