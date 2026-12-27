// Stage 2.39: the animals of the sea and the birds (scripts/wildlife.gd): painted in vertex colours, moved here, lit like everything else.
// A MultiMesh of each kind; INSTANCE_CUSTOM = (phase, how hard it swims, wings, the height of the water where it is).
// UV as tools/wildlife/build_wildlife.py writes it: x along the body, y how far out along a wing or flipper (metres / 10).
// What is under the water is seen through it: the sea is drawn before (render_priority) and hides nothing that is less deep than a glance goes; to that end a point below the surface is given
// the depth of the place where the look at it enters the water, and fades with the water it is seen through.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_always;

#include "res://shaders/toon_light.gdshaderinc"

uniform int kind = 0;                 // 0: tail up and down (whales, seals), 1: from side to side (fish), 2: flies
uniform float size = 2.0;             // metres long
uniform float bend = 0.10;            // how far the tail swings, as a share of that
uniform vec3 water : source_color = vec3(0.02, 0.15, 0.32);
uniform float murk = 0.55;            // how soon the water swallows it, a metre
uniform float light_level = 1.0;

varying float under;

void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	float u = UV.x;
	float s = UV.y * 10.0;
	vec3 v = VERTEX;
	if (s > 0.001) {
		// a wing or a flipper turns about its root, its end more than its beginning
		float sg = sign(v.x);
		float root = abs(v.x) - s;
		float fold = kind == 2 ? max(0.0, INSTANCE_CUSTOM.y) : 0.0;       // (birds: how far the wings are laid back)
		float a = INSTANCE_CUSTOM.z * sin(ph - s * 1.1 / size) + (kind == 2 ? 0.10 : -0.12);
		float reach = s * (1.0 - fold * 0.72);
		v.x = sg * (root + reach * cos(a));
		v.y += reach * sin(a) * (kind == 2 ? 1.0 - 0.25 * s / size : 1.0);
		v.z += s * fold * 0.62;
		NORMAL = normalize(vec3(NORMAL.x - sg * sin(a) * NORMAL.y, NORMAL.y * cos(a), NORMAL.z));
	}
	if (kind != 2) {
		float w = bend * size * INSTANCE_CUSTOM.y * u * u * sin(ph - u * 2.4);
		float w0 = bend * size * INSTANCE_CUSTOM.y * 0.10 * sin(ph + 0.6) * (1.0 - u);
		if (kind == 0) v.y += w + w0; else v.x += w - w0;
	} else if (UV.y <= 0.0) v.y -= 0.06 * size * INSTANCE_CUSTOM.z * sin(ph) * 0.5;      // (the body rises as the wings go down)
	VERTEX = v;
	vec3 W = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	float level = INSTANCE_CUSTOM.w;
	under = level - W.y;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(v, 1.0);
	vec3 C = CAMERA_POSITION_WORLD;
	if (kind != 2 && under > -0.4 && C.y > level + 0.6) {
		// Stage 2.41: just beneath the place where the look enters the water, and still in its right order: what is farther off a little farther. (All of it had been
		// put on that one plane, where near side and far side, back and belly, fought for every pixel.)
		float t = clamp((level + 0.4 - C.y) / min(-0.05, W.y - C.y), 0.0, 1.0);
		vec4 p = PROJECTION_MATRIX * VIEW_MATRIX * vec4(mix(C, W, t + (1.0 - t) * 0.06), 1.0);
		clip.z = p.z / p.w * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	// (Stage 2.41: kept within bounds -- smoothed edges are sampled a little outside a triangle, where a dark colour can come out below nothing, and a power of that is no
	// number at all, which the glow then spreads -- and no whiter than a whitewashed wall, or a white bird glows)
	vec3 c = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.0)) * 0.72;
	float d = max(0.0, under);
	ALBEDO = mix(c, water * 0.7, kind == 2 ? 0.0 : 1.0 - exp(-d * 0.9));
	ALPHA = kind == 2 ? 1.0 : clamp(exp(-max(0.0, d - 0.1) * murk), 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (kind != 2 && ALPHA < 0.03) discard;
}
