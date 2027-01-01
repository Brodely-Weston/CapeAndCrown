// Stage 2.26: the ground of a town on foot, laid over the country's own (town_terrain.gdshader). What is paved with what comes from two
// maps (scripts/town_streets.gd), half a metre to the pixel, which hold not colours but distances: how far inside (+) or outside (-) the edge
// of a paving a place is, so that the edge stays sharp however near one looks.
//   street_map_a   r slab, g cobbles, b flags, a trodden earth: metres from the edge, -4 .. 4 (half floats)
//   street_map_b   r how green the open ground is, g metres from the middle of a street with a gutter (0 .. 3), b metres inside a building (-4 .. 4), a cover
// streets / streets_n: five layers (tools/towns/build_ground.py): 0 cobbles 1 slab 2 flags 3 earth 4 grass; the height of each in the colour's alpha.

uniform sampler2D street_map_a : filter_linear, repeat_disable;
uniform sampler2D street_map_b : filter_linear, repeat_disable;
uniform float lush = -1.0;        // Stage 2.76: (from the sea) how green the country is, where the map was made before that was asked (scripts/town_streets.gd WET); -1: as the map has it
uniform sampler2DArray streets : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray streets_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);     // x, z of the maps' corner, and what they cover
uniform float turn = 0.0;                              // the courses run along the quay
uniform int only = -1;                                 // one paving and nothing else: 0 cobbles .. (steps)
uniform bool packed_map = false;                      // the first map in bytes, 0 .. 1 for -4 .. 4 metres (the town as seen from the sea: scripts/sea_town.gd)
uniform float sand : hint_range(0.0, 1.0) = 0.0;       // (Stage 2.74: bare ground of a desert coast: sand)
uniform float brightness = 0.80;
uniform float relief = 0.85;
uniform float wet : hint_range(0.0, 1.0) = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = NORMAL;
}

const vec3 STONE_TINT = vec3(1.0, 0.97, 0.92);

struct Layer { vec3 c; float h; vec2 n; };

mat2 rot(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }

Layer pick(float i, vec2 p, float metres, float a) {
	vec2 q = rot(a) * p / metres;
	vec4 t = texture(streets, vec3(q, i));
	vec3 n = texture(streets_n, vec3(q, i)).xyz * 2.0 - 1.0;
	Layer l;
	l.c = t.rgb; l.h = t.a;
	l.n = vec2(n.x, -n.y) * rot(a);                    // (back into the world's x, z)
	return l;
}

// The upper of two: by how far in one is, and near the edge by which stands higher.
Layer over(Layer a, Layer b, float w, float soft) {
	float k = clamp((w - 0.5) * 2.0, -1.0, 1.0);
	float m = smoothstep(-soft, soft, k + (b.h - a.h) * (1.0 - abs(k)) * 0.8);
	Layer o;
	o.c = mix(a.c, b.c, m); o.h = mix(a.h, b.h, m); o.n = mix(a.n, b.n, m);
	return o;
}

void fragment() {
	vec2 p = wpos.xz + (only >= 0 ? wpos.y * vec2(0.83, 0.55) : vec2(0.0));
	vec2 uv = (wpos.xz - map_rect.xy) / map_rect.zw;
	float n1 = texture(tex_noise, p / 21.0).r;
	float n2 = texture(tex_noise, p / 5.3).r;
	float n3 = texture(tex_noise, p.yx / 1.9 + 0.37).r;
	Layer g;
	float alpha = 1.0;
	float near_wall = 0.0;
	if (only >= 0) {
		// a tread: long stones side by side, worn in the middle (UV: metres across, metres along or up; UV2.x: which tread)
		float x = UV.x / 0.95 + UV2.x * 0.37;
		float id = floor(x);
		float fw_ = fwidth(UV.x);
		float joint = smoothstep(0.004, 0.014 + fw_, min(fract(x), 1.0 - fract(x)) * 0.95);
		float hue = fract(sin((id + UV2.x * 7.0) * 12.9898) * 43758.5453);
		vec3 grain = pick(3.0, UV * 0.9 + hue * 3.0, 3.0, 0.0).c;
		g.c = vec3(0.88, 0.845, 0.765) * (0.86 + 0.20 * hue) * (0.80 + 0.34 * n3) * mix(vec3(1.0), grain * 2.0, 0.18);
		g.c = mix(vec3(0.36, 0.31, 0.25), g.c, joint);
		g.c *= wnrm.y > 0.5 ? 1.0 - 0.22 * (1.0 - smoothstep(0.0, 0.10, UV.y)) : 0.80;      // (dirt in the corner under the next riser)
		g.n = vec2(0.0); g.h = 1.0;
	} else {
		vec4 b = texture(street_map_b, uv);
		if (lush >= 0.0) b.r = sqrt(min(1.0, b.r * 1.7)) * lush;
		float inside = b.b * 8.0 - 4.0;
		if (inside > 0.13) discard;
		vec4 d = texture(street_map_a, uv);
		float metres = packed_map ? 8.0 : 1.0;
		if (packed_map) d = d * 8.0 - 4.0;
		near_wall = smoothstep(-0.9, 0.0, inside);
		// open ground: grass where it is let alone, bare earth where feet, hens and carts go
		Layer earth = pick(3.0, p, 4.2, 0.4);
		earth.c *= mix(vec3(1.0), vec3(0.88, 0.80, 0.70), n1);
		earth.c = mix(earth.c, vec3(0.80, 0.70, 0.54) * (0.55 + 1.1 * dot(earth.c, vec3(0.33))) * (0.90 + 0.16 * n1), sand);
		Layer grass = pick(4.0, p, 2.6, 1.1);
		// (Stage 2.36: greener, and in patches: fresh where the ground is damp, drier on the rises)
		float gl = dot(grass.c, vec3(0.30, 0.55, 0.15));
		grass.c = mix(grass.c, gl * mix(vec3(0.74, 1.20, 0.40), vec3(1.12, 1.12, 0.56), smoothstep(0.35, 0.75, n1)), 0.62) * (0.86 + 0.34 * n1);
		float road = max(max(d.r, d.g), max(d.b, d.a));
		float green = b.r + (n2 - 0.5) * 0.75 + (n3 - 0.5) * 0.45 - 0.5 * smoothstep(-1.6, 0.0, road) * (1.0 - b.r) - 0.35 * near_wall * (1.0 - 0.6 * b.r);
		g = over(earth, grass, clamp(green, 0.0, 1.0), 0.45);
		// trodden earth: streets out of the middle of town, yards, the great squares
		float e = d.a + (n2 - 0.5) * 0.9 + (n3 - 0.5) * 0.5;
		if (e > -0.6) {
			Layer tr = pick(3.0, p, 3.4, 0.0);
			tr.c *= vec3(1.10, 1.04, 0.94) * (0.84 + 0.30 * n2);
			tr.c = mix(tr.c, vec3(0.74, 0.64, 0.49) * (0.55 + 1.1 * dot(tr.c, vec3(0.33))), sand);
			g = over(g, tr, smoothstep(-0.5, 0.5, e), 0.4);
		}
		float c = d.g + (n3 - 0.5) * 0.22;
		if (c > -0.35) {
			Layer s = pick(0.0, p, 2.7, 0.0);
			s.c = mix(s.c, vec3(dot(s.c, vec3(0.33))) * vec3(1.12, 1.04, 0.93), 0.62) * (0.92 + 0.36 * n1) * mix(1.0, 0.90 + 0.2 * n2, 0.7);
			g = over(g, s, smoothstep(-0.16, 0.16, c), 0.35);
		}
		if (d.b > -0.2) {
			Layer s = pick(2.0, p, 4.6, turn);
			s.c *= (0.88 + 0.22 * n1);
			g = over(g, s, smoothstep(-0.03, 0.03, d.b), 0.6);
		}
		if (d.r > -0.2) {
			Layer s = pick(1.0, p, 4.8, turn);
			s.c *= STONE_TINT * (0.88 + 0.24 * n1);
			g = over(g, s, smoothstep(-0.03, 0.03, d.r), 0.6);
		}
		// a course of edging stones where a paving ends
		float fw = max(fwidth(p.x), fwidth(p.y));
		vec2 px = vec2(0.55) / map_rect.zw;
		vec4 gx = texture(street_map_a, uv + vec2(px.x, 0.0)) - texture(street_map_a, uv - vec2(px.x, 0.0));
		vec4 gz = texture(street_map_a, uv + vec2(0.0, px.y)) - texture(street_map_a, uv - vec2(0.0, px.y));
		float k = max(d.r, max(d.g, d.b));
		bool by_r = d.r >= k, by_g = !by_r && d.g >= k;
		gx *= metres; gz *= metres;
		vec2 grad = by_r ? vec2(gx.r, gz.r) : (by_g ? vec2(gx.g, gz.g) : vec2(gx.b, gz.b));
		float strip = smoothstep(-0.02, 0.02, k) * (1.0 - smoothstep(0.24, 0.27, k));
		float next = by_r ? max(d.g, d.b) : (by_g ? max(d.r, d.b) : max(d.r, d.g));
		strip *= 1.0 - smoothstep(-0.45, -0.3, next);                    // (none between one paving and another)
		if (strip > 0.0 && length(grad) > 0.15) {
			float ang = round(atan(grad.x, -grad.y) / 0.2618) * 0.2618;      // (by fifteens of degrees: on a bend the joints would swim)
			vec2 t = vec2(cos(ang), sin(ang));
			float along = dot(p, t) / 0.62;
			float id = floor(along);
			float joint = smoothstep(0.02, 0.05 + fw, min(fract(along), 1.0 - fract(along)) * 0.62) * smoothstep(0.0, 0.035 + fw, k) * smoothstep(0.0, 0.03 + fw, 0.255 - k);
			vec3 col = vec3(0.70, 0.66, 0.58) * (0.84 + 0.20 * fract(sin(id * 12.9898) * 43758.5453)) * (0.86 + 0.26 * n3);
			g.c = mix(g.c, mix(vec3(0.24, 0.20, 0.15), col, joint), strip);
			g.n = mix(g.n, vec2(0.0), strip * joint);
		}
		// the gutter down the middle, where the rain and everything else runs off
		float gd = b.g * 3.0;
		float paved = smoothstep(0.0, 0.1, max(d.r, d.g));
		float gut = (1.0 - smoothstep(0.16, 0.46, gd + (n3 - 0.5) * 0.10)) * paved;
		g.c = mix(g.c, g.c * vec3(0.76, 0.74, 0.70), gut);
		// dirt: thick at the foot of walls and in the corners, worn off where most people walk
		float grime = near_wall * 0.55 + smoothstep(0.55, 0.85, n1) * 0.20;
		g.c = mix(g.c, g.c * vec3(0.66, 0.60, 0.50), grime * (0.6 + 0.6 * n2));
		alpha = b.a;
		alpha = clamp(alpha * (0.7 + 0.6 * n2) * 1.2 - (1.0 - alpha) * 0.3, 0.0, 1.0);
	}
	vec3 col = g.c * mix(1.0, 0.66, wet);
	ALBEDO = col * brightness;
#ifndef STEPS
	ALPHA = alpha;
#endif
	vec3 nw = normalize(wnrm + vec3(g.n.x, 0.0, g.n.y) * relief);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

#include "res://shaders/toon_light.gdshaderinc"
