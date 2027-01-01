// Cape & Crown ocean.
// Waves depend on geography: the sea map (World.sea_texture, tools/terrain/build_sea.py) gives the direction the
// swell runs and how exposed the water is; a wind sea runs with the player's wind; `storm` builds both up.
// Toward the coast the swell dies away into shoaling waves that break into foam on the beach. Their shape: waves.gdshaderinc.
// Shallows are see-through (screen/depth textures) with refraction, caustics and depth absorption.
// Stage 2.27: whatever a pixel doesn't need isn't looked up: over deep water, away from shore and in fair weather, some four textures in ten.
shader_type spatial;
render_mode cull_back, unshaded, depth_draw_always;

#include "res://shaders/waves.gdshaderinc"
#include "res://shaders/sky_weather.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;      // (no mipmaps: asking for them has the whole picture blurred down six times a frame)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D ripple_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 sea_wind = vec2(0.0, 1.0);                         // which way the wind sea runs
uniform vec2 eye_from = vec2(0.0);                              // the origin, in the world
uniform vec2 tile_off = vec2(0.0);                              // the origin within TILE metres (for textures laid over the world)

// Stage 1.28: the sea is not drawn inside the hulls near the camera (so a wave never shows through a deck):
// hull_a = centre x, z (from the origin) and forward x, z; hull_b = half length, half beam of the waterline footprint;
// hull_c = the plane of her rail (height at the centre, slope in x and z). Near a hull the sea is held down below
// her rail: a long galley can't ride every short storm wave, and the sea must not come over a low gunwale.
uniform int hull_n = 0;
uniform vec4 hull_a[8];
uniform vec2 hull_b[8];
uniform vec4 hull_c[8];
// Stage 2.59: just how broad she is there, at the height the water stands at (scripts/hull_shape.gd): hull_d = which hull in the picture, half her
// length, its lowest and highest height. The oval above is only for holding the sea down now: it stood off a hull that narrows toward the water, and
// from above one saw a dry gap all round her.
uniform vec4 hull_d[8];
uniform sampler2D hull_shape : filter_linear, repeat_disable;

// how far p (at the height y) is outside her planks: less than 0, inside her
float off_hull(int i, vec2 p, float y, float up) {
	float h = y - (hull_c[i].x - hull_c[i].y * (p.x - hull_a[i].x) - hull_c[i].z * (p.y - hull_a[i].y)) + hull_c[i].w;         // height above her own waterline
	vec2 dd = p - hull_a[i].xy - hull_c[i].yz * h;
	vec2 f = hull_a[i].zw;
	float along = -dot(dd, f) / hull_d[i].y;
	if (abs(along) > 1.0) { return 100.0; }
	float k = clamp((h + up - hull_d[i].z) / (hull_d[i].w - hull_d[i].z), 0.0, 1.0);
	vec2 n = vec2(textureSize(hull_shape, 0));
	float w = textureLod(hull_shape, vec2(((along * 0.5 + 0.5) * (n.x - 1.0) + 0.5) / n.x, (hull_d[i].x * 12.0 + k * 11.0 + 0.5) / n.y), 0.0).r;
	return w < 0.02 ? 100.0 : abs(dd.x * f.y - dd.y * f.x) - w;
}

// is p within `grow` metres of the circle round her?
bool near_hull(int i, vec2 p, float grow) {
	vec2 dd = p - hull_a[i].xy;
	float r = hull_b[i].x + grow;
	return dot(dd, dd) < r * r;
}

// x: how far inside (< 1) the footprint grown by `grow` metres; y: the rail height there
vec2 hull_at(int i, vec2 p, float grow) {
	vec2 dd = p - hull_a[i].xy;
	vec2 f = hull_a[i].zw;
	vec2 q = abs(vec2(dot(dd, f), dd.x * f.y - dd.y * f.x)) / (hull_b[i] + grow);
	float r = pow(pow(q.x, 2.2) + pow(q.y, 2.2), 1.0 / 2.2);
	return vec2(r, hull_c[i].x - hull_c[i].y * dd.x - hull_c[i].z * dd.y);
}

uniform float wave_time = 0.0;
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform float light_level = 1.0;      // day/night and cloud cover (the surface is unshaded, so it is lit here)
uniform float glint = 1.0;            // sun glitter: none at night or under cloud
uniform float moon = 0.0;             // the same of the moon
uniform vec3 glint_color : source_color = vec3(1.0, 0.97, 0.9);
uniform float rain = 0.0;             // rings on the water, near by
uniform vec4 deep_color : source_color = vec4(0.04, 0.22, 0.45, 1.0);
uniform vec4 mid_color : source_color = vec4(0.07, 0.40, 0.64, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.18, 0.70, 0.74, 1.0);
uniform vec4 foam_color : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform vec4 sky_color : source_color = vec4(0.72, 0.86, 0.97, 1.0);

varying vec3 sea_pos;            // metres from the origin
varying vec3 wave_n;
varying float wave_h;
varying float wave_amp;          // local wave size (swell + wind sea amplitude), for whitecaps

void vertex() {
	vec2 p = VERTEX.xz;
	vec4 w = waves(p, 1.0 - smoothstep(550.0, 1100.0, length(p)));
	for (int i = 0; i < hull_n; i++) {
		if (!near_hull(i, p, 4.0)) { continue; }
		vec2 hr = hull_at(i, p, 4.0);
		float top = hr.y - 0.18;
		if (w.x > top) {
			float m = 1.0 - smoothstep(0.6, 1.0, hr.x);
			w.x = mix(w.x, top, m);
			w.yz *= 1.0 - m;
		}
	}
	VERTEX.y += w.x;
	sea_pos = VERTEX;
	// Stage 2.59: the waves that come in square to a coast are all in step along it: from afar their light and dark lay round every shore like the lines
	// on a chart. Farther off than one can tell a wave from the next, they are left out of the shading (they are still there).
	float cd = coast_dist(p);
	if (cd < 380.0) {
		vec4 sw = shore_wave(p, cd);
		float afar = 0.35 + 0.65 * smoothstep(60.0, 320.0, length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
		w.xyz -= sw.xyz * afar;
		w.w += sw.w * 0.5;
	}
	wave_h = w.x;
	wave_amp = w.w;
	wave_n = normalize(vec3(-w.y, 1.0, -w.z));
}

float linear_depth(float raw, vec2 uv, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw * 2.0 - 1.0);
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return -v.z / v.w;
}

// Rings where raindrops fall: one to a square of 0.55 m, each with its own beat.
vec2 rings(vec2 p, float t) {
	vec2 c = floor(p / 0.55);
	vec2 h = fract(sin(vec2(dot(mod(c, 289.0), vec2(127.1, 311.7)), dot(mod(c, 289.0), vec2(269.5, 183.3)))) * 43758.5453);
	float age = fract(t * (0.8 + 0.5 * h.x) + h.y);
	vec2 q = p / 0.55 - c - 0.5 - (h - 0.5) * 0.3;
	float r = length(q);
	float w = r - age * 0.36;
	return q / max(r, 0.01) * sin(w * 42.0) * (1.0 - smoothstep(0.03, 0.10, abs(w))) * (1.0 - age);
}

void fragment() {
	vec2 p = sea_pos.xz;
	for (int i = 0; i < hull_n; i++) {
		if (!near_hull(i, p, 2.0)) { continue; }
		vec2 hr = hull_at(i, p, 0.0);
		if (hull_d[i].x < 0.0) {
			if (hr.x < 1.0) { discard; }
			continue;
		}
		float off = off_hull(i, p, sea_pos.y, 0.0);
		if (off < -0.04) { discard; }                          // inside her hull: dry
		// right alongside, nothing above her rail (between the ocean's vertices a crest could still poke up)
		if (sea_pos.y > hr.y - 0.1 && off < 0.8) { discard; }
	}
	vec2 huv = map_uv(p);
	bool on_map = huv.x >= 0.0 && huv.y >= 0.0 && huv.x <= 1.0 && huv.y <= 1.0;
	vec2 tg = on_map ? textureLod(height_map, huv, 0.0).rg : vec2(-20.0, -3000.0);
	float ground = tg.r;
	float d = -tg.g;
	float vdepth = max(0.0, -ground);
	float cam_dist = length(VERTEX);
	vec2 wp = p + tile_off;
	vec2 px = dFdx(wp);
	vec2 py = dFdy(wp);
	vec3 sun = normalize(sun_dir);

	// small ripples (two scrolling layers), fading with distance
	vec3 n = wave_n;
	float rs = 0.32 * (1.0 + storm) * (1.0 - smoothstep(120.0, 900.0, cam_dist));
	if (rs > 0.0) {
		vec2 r1 = textureGrad(ripple_normal, wp / 24.0 + wave_time * vec2(0.018, 0.011), px / 24.0, py / 24.0).rg * 2.0 - 1.0;
		vec2 r2 = textureGrad(ripple_normal, wp / 8.5 - wave_time * vec2(0.013, 0.024), px / 8.5, py / 8.5).rg * 2.0 - 1.0;
		n.xz += (r1 + r2 * 0.6) * rs;
	}
	if (rain > 0.0 && cam_dist < 42.0) {
		n.xz += (rings(wp, wave_time) + rings(wp.yx * 1.31 + 7.7, wave_time * 1.13)) * rain * 0.55 * (1.0 - smoothstep(16.0, 42.0, cam_dist));
	}
	n = normalize(n);

	// what lies beneath (refracted), and how much water we look through
	float surf = -VERTEX.z;
	float thick = max(0.0, linear_depth(texture(depth_tex, SCREEN_UV).r, SCREEN_UV, INV_PROJECTION_MATRIX) - surf);
	vec3 body = mix(shallow_color.rgb, mid_color.rgb, smoothstep(0.4, 8.0, vdepth));
	body = mix(body, deep_color.rgb, smoothstep(5.0, 19.0, vdepth));
	// open water is far less clear than sandy shallows
	float murk = 1.0 + 5.0 * smoothstep(3.0, 11.0, vdepth);
	vec3 col = body;
	if (0.11 * murk * thick < 5.0) {                           // (else not a hundredth of what is down there comes through)
		vec2 ruv = SCREEN_UV + n.xz * 0.03 * clamp(thick / 3.0, 0.0, 1.0) * (1.0 - smoothstep(60.0, 400.0, cam_dist));
		float scene_r = linear_depth(texture(depth_tex, ruv).r, ruv, INV_PROJECTION_MATRIX);
		if (scene_r < surf) { ruv = SCREEN_UV; } else { thick = scene_r - surf; }
		vec3 below = textureLod(screen_tex, ruv, 0.0).rgb;
		if (thick < 5.0) {
			// caustics on the shallow seabed
			float cz = textureGrad(ripple_normal, wp / 5.0 + wave_time * 0.03, px / 5.0, py / 5.0).r * textureGrad(ripple_normal, wp / 7.0 - wave_time * 0.025, px / 7.0, py / 7.0).g;
			below += vec3(0.9, 1.0, 1.0) * smoothstep(0.30, 0.42, cz) * 0.22 * (1.0 - smoothstep(0.5, 5.0, thick));
		}
		vec3 trans = exp(-vec3(0.45, 0.16, 0.11) * murk * thick) * 0.92;
		col = below * trans * vec3(0.85, 1.0, 1.0) + body * (1.0 - trans);
	}

	// soft light bands, subsurface glow through wave crests, sky reflection, sun glints
	float dl = dot(n, sun);
	col *= mix(0.9, 1.07, smoothstep(0.82, 0.97, dl));
	// the shape of the sea: troughs darker, crests and the faces toward the light brighter (it reads even under cloud)
	float rel_h = wave_h / (wave_amp + 0.15);
	col *= mix(mix(0.78, 1.12, smoothstep(-0.9, 0.9, rel_h)), 0.97, 0.7 * smoothstep(350.0, 1400.0, cam_dist)) * mix(0.9, 1.08, clamp(dl * 0.5 + 0.5, 0.0, 1.0));
	vec3 V = mat3(INV_VIEW_MATRIX) * (-VERTEX / cam_dist);
	col += shallow_color.rgb * 0.18 * smoothstep(0.2, 1.2, wave_h) * clamp(0.5 - 0.5 * dot(V, sun), 0.0, 1.0);
	float nv = 1.0 - clamp(dot(n, V), 0.0, 1.0);
	float fr = nv * nv * nv * nv * nv;
	col = mix(col, sky_color.rgb, fr * 0.6);
	float shine = max(glint, moon);
	float lw = wx_light(p + eye_from);                         // (Stage 2.82: the shadows of clouds pass over the sea, and it is dark under a storm)
	if (shine > 0.0) {
		float sp = pow(max(dot(reflect(-sun, n), V), 0.0), 220.0);
		col += glint_color * (smoothstep(0.25, 0.6, sp) * 0.8 + sp * 0.3) * shine * lw * lw;
	}

	// foam: breaking shore waves, swash at the waterline, storm whitecaps
	if (on_map) {
		float shore = 0.0;
		float swash = 0.0;
		if (d < 34.0) {
			// waves crest and break in the last ~30 m before the beach, then wash up the sand
			shore = smoothstep(0.45, 0.95, sin(d * SHORE_K + shore_phase.x)) * smoothstep(34.0, 9.0, d) * smoothstep(1.0, 6.0, d);
			float wash_line = fract(shore_phase.x / 6.2831853 - d / 36.0);
			swash = (1.0 - smoothstep(0.0, 9.0, d)) * smoothstep(0.0, 0.25, wash_line) * (1.0 - smoothstep(0.35, 0.9, wash_line));
		}
		float edge = 1.0 - smoothstep(0.1, 0.7, thick);
		// whitecaps on the crests once the sea gets up (a fresh breeze shows a few, a gale streaks the sea white)
		float caps = smoothstep(0.25, 0.8, rel_h) * smoothstep(0.05, 0.6, storm);
		float gale = smoothstep(0.45, 1.0, storm);
		if (shore + swash + edge + caps + gale > 0.0) {
			float ft = textureGrad(foam_tex, wp / 7.0 + wave_time * vec2(0.012, 0.007), px / 7.0, py / 7.0).r;
			float ft2 = textureGrad(foam_tex, wp / 3.0 - wave_time * vec2(0.03, 0.018), px / 3.0, py / 3.0).r;
			float foam = clamp(shore * (0.25 + ft * 1.1) + swash * (0.5 + ft2) + edge * (0.6 + ft2 * 0.6), 0.0, 1.0);
			foam = smoothstep(0.35, 0.65, foam) * 0.9;
			if (caps + gale > 0.0) {
				// Stage 2.27: here a crest breaks and there it doesn't; where it does it is white along the top and torn to lace down its back
				vec2 wd = normalize(sea_wind);
				mat2 m = mat2(vec2(wd.x / 46.0, -wd.y / 21.0), vec2(wd.y / 46.0, wd.x / 21.0));
				float where = smoothstep(0.50 - 0.26 * storm, 0.80 - 0.26 * storm, textureGrad(foam_tex, m * wp + wave_time * vec2(-0.03, 0.004), m * px, m * py).r);
				float lace = ft * 0.55 + ft2 * 0.55;
				float w = caps * where;
				foam = max(foam, smoothstep(0.90 - 0.62 * w, 1.20 - 0.55 * w, lace + 0.12 * w) * (0.5 + 0.4 * w));
				if (gale > 0.0) {
					// in a gale the wind draws the foam out into long streaks running downwind
					m = mat2(vec2(wd.x / 95.0, -wd.y / 7.3), vec2(wd.y / 95.0, wd.x / 7.3));
					float streak = smoothstep(0.40, 0.85, textureGrad(foam_tex, m * wp + wave_time * vec2(0.012, 0.0), m * px, m * py).r);
					foam = max(foam, streak * smoothstep(0.1, 0.6, ft2 + ft * 0.5) * gale * (0.14 + 0.42 * where));
				}
			}
			col = mix(col, foam_color.rgb, foam);
		}
	}

	// storms grey the sea: lower saturation as well as light
	float g = 1.0 - glint;
	col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))), clamp(storm * 0.6 + g * 0.25, 0.0, 0.6));
	ALBEDO = col * light_level * lw;
	ALPHA = 1.0;
}
