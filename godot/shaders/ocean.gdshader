// Cape & Crown ocean.
// Waves depend on geography (coast distance from the terrain data): long gentle swell offshore,
// shoaling waves that roll toward the coast and break into foam near the beach. `storm` scales everything.
// The wave function MUST match World.wave_height() in scripts/world.gd (ship bobbing uses it).
// Shallows are see-through (screen/depth textures) with refraction, caustics and depth absorption.
shader_type spatial;
render_mode cull_back, unshaded, depth_draw_always;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D height_map : filter_linear, repeat_disable;   // R = terrain height, G = signed coast distance
uniform sampler2D ripple_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;

uniform float wave_time = 0.0;
uniform float storm : hint_range(0.0, 1.0) = 0.0;
uniform vec4 terrain_rect = vec4(0.0, -2700.0, 7512.0, 5712.0);
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform float light_level = 1.0;      // day/night and cloud cover (the surface is unshaded, so it is lit here)
uniform float glint = 1.0;            // sun glitter: none at night or under cloud
uniform vec4 deep_color : source_color = vec4(0.04, 0.22, 0.45, 1.0);
uniform vec4 mid_color : source_color = vec4(0.07, 0.40, 0.64, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.18, 0.70, 0.74, 1.0);
uniform vec4 foam_color : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform vec4 sky_color : source_color = vec4(0.72, 0.86, 0.97, 1.0);

varying vec3 world_pos;
varying vec3 wave_n;
varying float wave_h;

const float SHORE_K = 6.28318 / 36.0;
const float SHORE_W = 1.15;

float coast_dist(vec2 p) {
	vec2 uv = (p - terrain_rect.xy) / terrain_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) { return 3000.0; }
	return -textureLod(height_map, uv, 0.0).g;
}

float swell(vec4 w, float spd, vec2 p) {
	return w.w * sin(dot(w.xy, p) * (6.28318 / w.z) + wave_time * spd);
}

float wave_fn(vec2 p) {
	float d = coast_dist(p);
	float sw = 0.38 * (1.0 + 2.5 * storm) * smoothstep(0.0, 60.0, d);
	float h = sw * (swell(vec4(0.8, 0.6, 95.0, 0.75), 1.0, p) + swell(vec4(-0.5, 0.85, 62.0, 0.45), 1.3, p) + swell(vec4(0.2, -1.0, 140.0, 0.6), 0.8, p));
	float amp = 0.6 * (1.0 + storm) * smoothstep(380.0, 140.0, d) * smoothstep(6.0, 45.0, d) * (0.65 + 0.35 * sin(p.x * 0.011 + p.y * 0.007));
	h += amp * sin(d * SHORE_K + wave_time * SHORE_W);
	return h;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float e = 1.5;
	float h = wave_fn(wp.xz);
	float hx = wave_fn(wp.xz + vec2(e, 0.0));
	float hz = wave_fn(wp.xz + vec2(0.0, e));
	VERTEX.y += h;
	world_pos = wp + vec3(0.0, h, 0.0);
	wave_h = h;
	wave_n = normalize(vec3(h - hx, e, h - hz));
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

void fragment() {
	vec2 huv = (world_pos.xz - terrain_rect.xy) / terrain_rect.zw;
	bool on_map = huv.x >= 0.0 && huv.y >= 0.0 && huv.x <= 1.0 && huv.y <= 1.0;
	vec2 tg = on_map ? texture(height_map, huv).rg : vec2(-20.0, -3000.0);
	float ground = tg.r;
	float d = -tg.g;
	float vdepth = max(0.0, -ground);
	float cam_dist = length(CAMERA_POSITION_WORLD - world_pos);

	// small ripples (two scrolling layers), fading with distance
	vec3 r1 = texture(ripple_normal, world_pos.xz / 24.0 + wave_time * vec2(0.018, 0.011)).rgb * 2.0 - 1.0;
	vec3 r2 = texture(ripple_normal, world_pos.xz / 8.5 - wave_time * vec2(0.013, 0.024)).rgb * 2.0 - 1.0;
	float rs = 0.32 * (1.0 + storm) * (1.0 - smoothstep(120.0, 900.0, cam_dist));
	vec3 n = normalize(wave_n + vec3(r1.x + r2.x * 0.6, 0.0, r1.y + r2.y * 0.6) * rs);

	// what lies beneath (refracted), and how much water we look through
	float surf = -VERTEX.z;
	float scene = linear_depth(texture(depth_tex, SCREEN_UV).r, SCREEN_UV, INV_PROJECTION_MATRIX);
	float thick = max(0.0, scene - surf);
	vec2 ruv = SCREEN_UV + n.xz * 0.03 * clamp(thick / 3.0, 0.0, 1.0) * (1.0 - smoothstep(60.0, 400.0, cam_dist));
	float scene_r = linear_depth(texture(depth_tex, ruv).r, ruv, INV_PROJECTION_MATRIX);
	if (scene_r < surf) { ruv = SCREEN_UV; } else { thick = scene_r - surf; }
	vec3 below = texture(screen_tex, ruv).rgb;
	// caustics on the shallow seabed
	float cz = texture(ripple_normal, world_pos.xz / 5.0 + wave_time * 0.03).r * texture(ripple_normal, world_pos.xz / 7.0 - wave_time * 0.025).g;
	below += vec3(0.9, 1.0, 1.0) * smoothstep(0.30, 0.42, cz) * 0.22 * (1.0 - smoothstep(0.5, 5.0, thick));

	vec3 body = mix(shallow_color.rgb, mid_color.rgb, smoothstep(0.6, 6.0, vdepth));
	body = mix(body, deep_color.rgb, smoothstep(6.0, 13.0, vdepth));
	// open water is far less clear than sandy shallows
	vec3 trans = exp(-vec3(0.45, 0.16, 0.11) * (1.0 + 5.0 * smoothstep(3.0, 11.0, vdepth)) * thick) * 0.92;
	vec3 col = below * trans * vec3(0.85, 1.0, 1.0) + body * (1.0 - trans);

	// soft light bands, subsurface glow through wave crests, sky reflection, sun glints
	float dl = dot(n, normalize(sun_dir));
	col *= mix(0.9, 1.07, smoothstep(0.82, 0.97, dl));
	vec3 V = normalize(CAMERA_POSITION_WORLD - world_pos);
	col += shallow_color.rgb * 0.18 * smoothstep(0.2, 1.2, wave_h) * clamp(dot(-V, normalize(sun_dir)) * 0.5 + 0.5, 0.0, 1.0);
	float fr = pow(1.0 - clamp(dot(n, V), 0.0, 1.0), 5.0);
	col = mix(col, sky_color.rgb, fr * 0.6);
	vec3 R = reflect(-normalize(sun_dir), n);
	float sp = pow(max(dot(R, V), 0.0), 220.0);
	col += vec3(1.0, 0.97, 0.9) * (smoothstep(0.25, 0.6, sp) * 0.8 + sp * 0.3) * glint;

	// foam: breaking shore waves, swash at the waterline, storm whitecaps
	float ft = texture(foam_tex, world_pos.xz / 7.0 + wave_time * vec2(0.012, 0.007)).r;
	float ft2 = texture(foam_tex, world_pos.xz / 3.0 - wave_time * vec2(0.03, 0.018)).r;
	float phase = sin(d * SHORE_K + wave_time * SHORE_W);
	// waves crest and break in the last ~30 m before the beach, then wash up the sand
	float breaking = smoothstep(0.45, 0.95, phase) * smoothstep(34.0, 9.0, d) * smoothstep(1.0, 6.0, d);
	float wash_line = fract(wave_time * SHORE_W / 6.28318 - d / 36.0);
	float swash = (1.0 - smoothstep(0.0, 9.0, d)) * smoothstep(0.0, 0.25, wash_line) * (1.0 - smoothstep(0.35, 0.9, wash_line));
	float edge = 1.0 - smoothstep(0.1, 0.7, thick);
	float caps = smoothstep(0.9, 1.5, wave_h) * storm;
	float foam = clamp(breaking * (0.25 + ft * 1.1) + swash * (0.5 + ft2) + edge * (0.6 + ft2 * 0.6) + caps * ft, 0.0, 1.0);
	foam *= on_map ? 1.0 : 0.0;
	col = mix(col, foam_color.rgb, smoothstep(0.35, 0.65, foam) * 0.9);

	// storms grey the sea: lower saturation as well as light
	float g = 1.0 - glint;
	col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))), clamp(storm * 0.6 + g * 0.25, 0.0, 0.6));
	ALBEDO = col * light_level;
	ALPHA = 1.0;
}
