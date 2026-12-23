// Town ground (Stage 1.30): draped over the terrain under each town — worn earth, beaten lanes, cobbled streets and
// squares. Vertex colour: r = paving (0 earth .. 1 cobbles), g = how trodden (darker, barer), a = cover (edges fade).
// Same textures and lighting as the terrain, so it reads as the ground itself rather than a sticker.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D tex_dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 earth_tint = vec3(1.0, 0.92, 0.78);     // the region's earth: dusty south, darker muddy north
uniform vec3 stone_tint = vec3(0.86, 0.82, 0.76);    // the cobbles
uniform float brightness = 0.72;

uniform float sett_scale = 1.0;        // smaller setts where one walks on them
uniform vec2 world_offset = vec2(0.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + vec3(world_offset.x, 0.0, world_offset.y);
}

void fragment() {
	vec2 p = wpos.xz;
	float n = texture(tex_noise, p / 23.0).r;
	float n2 = texture(tex_noise, p / 6.0).r;
	vec3 dirt = mix(texture(tex_dirt, p / 9.0).rgb, texture(tex_dirt, p / 41.0).rgb, 0.45) * earth_tint;
	dirt *= mix(1.0, 0.82, COLOR.g) * (0.92 + 0.16 * n2);
	// setts: rows of roughly square stones with dark joints, a little uneven
	vec2 q = p * vec2(1.6, 1.25) * sett_scale;
	vec2 fw = fwidth(q);                             // (before the rows are shifted, which jumps)
	float wide = max(fw.x, fw.y);                    // stones to a pixel: far off, where they are smaller than one, the
	float melt = smoothstep(0.3, 0.9, wide);         // pattern settles into its average instead of shimmering (Stage 1.82)
	q.x += floor(q.y) * 0.5;
	vec2 f = fract(q) - 0.5;
	float soft = min(wide, 0.6) * 0.5;
	float joint = mix(smoothstep(0.36 - soft, 0.47 + soft, max(abs(f.x), abs(f.y))), 0.31, melt);
	vec3 stone = texture(tex_rock, p / 4.0).rgb * stone_tint * (0.86 + 0.22 * mix(fract(sin(dot(floor(q), vec2(12.9898, 78.233))) * 43758.5453), 0.5, melt));
	stone = mix(stone, stone * 0.55, joint);
	ALBEDO = mix(dirt, stone, COLOR.r) * brightness;
	// ragged edges: the cover breaks up where the noise is low
	ALPHA = clamp(COLOR.a * (0.75 + 0.5 * n) * 1.15 - (1.0 - COLOR.a) * 0.25, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

#include "res://shaders/toon_light.gdshaderinc"
