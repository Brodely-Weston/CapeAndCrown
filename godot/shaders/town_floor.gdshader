// Stage 2.37: the ground of a walkable town, built beforehand (scripts/town_floor.gd). What each place is made of and how it lies comes with the mesh:
//   UV    paved: metres across and along the way it is laid (so the courses follow a street round its bend); open ground: x, z
//   UV2   x which: 0 cobbles 1 slab 2 flags 3 earth 4 open ground 5 edging stones 6 the quay's coping; y which way "along" is
//   COLOR open: r how green, g how trodden (0.5 at the edge of a path), b how near a wall, a metres / 2 from the paving; paved: r the gutter, b, a likewise from its edge
shader_type spatial;
render_mode cull_back;

uniform sampler2DArray streets : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray streets_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform float sand : hint_range(0.0, 1.0) = 0.0;       // (Stage 2.74: bare ground of a desert coast: sand)
uniform float lush = -1.0;        // Stage 2.76: how green the country is, for ground built before that was asked (scripts/town_streets.gd WET); -1: as it was built
uniform float brightness = 0.80;
uniform float relief = 0.85;
uniform float wet : hint_range(0.0, 1.0) = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = NORMAL;
}

struct Layer { vec3 c; float h; vec2 n; };

mat2 rot(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }

// p: metres, in a frame whose second axis points the way `a` in the world
Layer pick(float i, vec2 p, float metres, float a) {
	vec2 q = p / metres;
	vec4 t = texture(streets, vec3(q, i));
	vec3 n = texture(streets_n, vec3(q, i)).xyz * 2.0 - 1.0;
	Layer l;
	l.c = t.rgb; l.h = t.a;
	l.n = -n.x * vec2(-sin(a), cos(a)) + n.y * vec2(cos(a), sin(a));
	l.n = -l.n;
	return l;
}

Layer over(Layer a, Layer b, float w, float soft) {
	float k = clamp((w - 0.5) * 2.0, -1.0, 1.0);
	float m = smoothstep(-soft, soft, k + (b.h - a.h) * (1.0 - abs(k)) * 0.8);
	Layer o;
	o.c = mix(a.c, b.c, m); o.h = mix(a.h, b.h, m); o.n = mix(a.n, b.n, m);
	return o;
}

float hash1(float x) { return fract(sin(x * 12.9898) * 43758.5453); }

void fragment() {
	vec2 p = wpos.xz;
	int L = int(UV2.x + 0.5);
	float n1 = texture(tex_noise, p / 21.0).r;
	float n2 = texture(tex_noise, p / 5.3).r;
	float n3 = texture(tex_noise, p.yx / 1.9 + 0.37).r;
	float wall = COLOR.b;
	float edge = COLOR.a * 2.0;
	Layer g;
	if (L == 4) {
		vec2 q = rot(0.4) * p;
		Layer earth = pick(3.0, q, 4.2, 0.4);
		earth.c *= mix(vec3(1.0), vec3(0.88, 0.80, 0.70), n1);
		earth.c = mix(earth.c, vec3(0.80, 0.70, 0.54) * (0.55 + 1.1 * dot(earth.c, vec3(0.33))) * (0.90 + 0.16 * n1), sand);
		Layer grass = pick(4.0, rot(1.1) * p, 2.6, 1.1);
		float gl = dot(grass.c, vec3(0.30, 0.55, 0.15));
		grass.c = mix(grass.c, gl * mix(vec3(0.74, 1.20, 0.40), vec3(1.12, 1.12, 0.56), smoothstep(0.35, 0.75, n1)), 0.62) * (0.86 + 0.34 * n1);
		float r = lush < 0.0 ? COLOR.r : sqrt(min(1.0, COLOR.r * 1.7)) * lush;
		float green = r + (n2 - 0.5) * 0.75 + (n3 - 0.5) * 0.45 - 0.30 * (1.0 - smoothstep(0.0, 0.9, edge)) - 0.35 * wall * (1.0 - 0.6 * r);
		g = over(earth, grass, clamp(green, 0.0, 1.0), 0.45);
		float e = (COLOR.g - 0.5) * 2.0 + (n2 - 0.5) * 0.9 + (n3 - 0.5) * 0.5;
		if (COLOR.g > 0.01 && e > -0.6) {
			Layer tr = pick(3.0, p, 3.4, 0.0);
			tr.c *= vec3(1.10, 1.04, 0.94) * (0.84 + 0.30 * n2);
			tr.c = mix(tr.c, vec3(0.74, 0.64, 0.49) * (0.55 + 1.1 * dot(tr.c, vec3(0.33))), sand);
			g = over(g, tr, smoothstep(-0.5, 0.5, e), 0.4);
		}
	} else if (L <= 2) {
		g = pick(float(L), UV, L == 0 ? 2.7 : (L == 1 ? 4.8 : 4.6), UV2.y);
		if (L == 0) g.c = mix(g.c, vec3(dot(g.c, vec3(0.33))) * vec3(1.12, 1.04, 0.93), 0.62) * (0.92 + 0.36 * n1) * mix(1.0, 0.90 + 0.2 * n2, 0.7);
		else g.c = mix(g.c, vec3(dot(g.c, vec3(0.33))) * vec3(1.10, 1.03, 0.93), 0.45) * (0.98 + 0.26 * n1);
		// the gutter, where the rain and everything else runs off; and green in the joints where nobody treads
		g.c *= mix(vec3(1.0), vec3(0.70, 0.68, 0.63), smoothstep(0.62, 0.95, COLOR.r));
		float moss = (1.0 - smoothstep(0.05, 0.75, edge + (n2 - 0.5) * 0.7)) * (1.0 - g.h) * smoothstep(0.35, 0.65, n1 + (n3 - 0.5) * 0.4);
		g.c = mix(g.c, vec3(0.20, 0.27, 0.09), moss * 0.75);
	} else {
		// dressed stones end to end
		float len = L == 5 ? 0.72 : 1.45;
		float x = UV.y / len + (L == 5 ? 0.0 : 0.3);
		float id = floor(x);
		float f = min(fract(x), 1.0 - fract(x)) * len;
		float joint = smoothstep(0.004, 0.016 + fwidth(UV.y), f);
		float hue = hash1(id + float(L) * 7.0);
		g = pick(1.0, vec2(UV.x + hue * 3.0, UV.y + hue * 5.0) * 0.6, 4.8, UV2.y);
		vec3 stone = (L == 5 ? vec3(0.66, 0.62, 0.54) : vec3(0.74, 0.70, 0.62)) * (0.84 + 0.24 * hue) * (0.84 + 0.30 * n3);
		g.c = mix(vec3(0.24, 0.20, 0.15), mix(stone, g.c * stone * 1.7, 0.35), joint);
		g.n *= 0.35;
		if (L == 5) g.c = mix(g.c, g.c * vec3(0.72, 0.78, 0.55), smoothstep(0.45, 0.8, n1) * 0.5);
	}
	float grime = wall * 0.55 + smoothstep(0.55, 0.85, n1) * 0.20;
	g.c = mix(g.c, g.c * vec3(0.66, 0.60, 0.50), grime * (0.6 + 0.6 * n2));
	ALBEDO = g.c * mix(1.0, 0.66, wet) * brightness;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wnrm + vec3(g.n.x, 0.0, g.n.y) * relief), 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

#include "res://shaders/toon_light.gdshaderinc"
