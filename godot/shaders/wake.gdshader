// Foam wake ribbon behind a moving ship (scripts/wake.gd). UV.x runs across the ribbon, UV.y along it (metres / 10).
// Stage 2.27: the ribbon is laid on the waves here, by the same formula as the sea itself, and widens and fades by its age; it used to be worked out
// anew every frame by the processor, a wave height for each of its corners.
// VERTEX.xz = the middle of the ribbon, metres from the node; NORMAL.xz = to its right; UV2 = when it was made, how broad; COLOR.a = how strong; COLOR.g = how fast it widens; COLOR.b = how much sooner than a ship's it is gone;
// COLOR.r = 1 on the first row, which stays at the ship's stern.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

#include "res://shaders/waves.gdshaderinc"

uniform float now = 0.0;
uniform float lifetime = 7.0;
instance uniform vec2 from_origin = vec2(0.0);      // the node, metres from the origin of the waves
instance uniform vec4 head = vec4(0.0);             // the stern: x, z from the node; metres / 10 along; strength

// Stage 1.70: drawn a little toward the eye (PULL metres along the line of sight), so the sea's own surface cannot
// cover it. The ocean is drawn as a mesh of straight-sided triangles a few metres across, and between its vertices
// it sags below a wave's true crest and bridges above its true trough by a few tenths of a metre in a heavy sea --
// more than the ribbon's own lift above the exact wave height -- so a sea running across the wake hid it in bands.
varying float fine;
const float PULL = 0.45;

void vertex() {
	bool first = COLOR.r > 0.5;
	float age = first ? 0.0 : now - UV2.x;
	vec2 p = first ? head.xy : VERTEX.xz;
	p += NORMAL.xz * (UV2.y + age * COLOR.g * 4.0) * (UV.x * 2.0 - 1.0);
	COLOR.a = (first ? head.w : COLOR.a) * clamp(1.0 - age * (1.0 + 3.0 * COLOR.b) / lifetime, 0.0, 1.0);
	fine = COLOR.b > 0.01 ? clamp((UV2.y + age * COLOR.g * 4.0) / 3.0, 0.15, 1.0) : 1.0;          // (a narrow one has no wider flakes of foam, only fewer)
	if (first) { UV.y = head.z; }
	VERTEX = vec3(p.x, waves(p + from_origin, 1.0).x + 0.1, p.y);
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
	float d = length(VERTEX);
	VERTEX -= VERTEX / max(d, 0.001) * min(PULL, d * 0.5);
}

uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float f = texture(foam_tex, vec2(UV.x * 1.5 * fine, UV.y)).r;
	float edges = smoothstep(0.55, 1.0, across) * 0.8 + 0.35;
	float a = COLOR.a * smoothstep(0.18, 0.5, f * edges + (1.0 - across) * 0.2) * (1.0 - smoothstep(0.85, 1.0, across));
	ALBEDO = vec3(0.97, 0.99, 1.0);
	ALPHA = clamp(a, 0.0, 1.0);
}
