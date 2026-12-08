// Textured terrain: grass / dry grass / dirt / sand / rock / snow blended by height, slope and noise.
// Rock uses triplanar mapping on steep faces. Lighting: shared soft cel shading.
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_dry : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_snow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform float dryness_bias = 0.0;   // global adjustment; regional dryness comes from latitude
uniform float brightness = 0.72;    // overall land brightness (lower = darker, less glare)

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = NORMAL;
}

vec3 tex2(sampler2D t, vec2 p) {
	return mix(texture(t, p / 9.0).rgb, texture(t, p / 41.0).rgb, 0.45);
}

void fragment() {
	vec2 p = wpos.xz;
	float h = wpos.y;
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
	float n1 = texture(tex_noise, p / 520.0).r;
	float n2 = texture(tex_noise, p / 95.0).r;
	float n3 = texture(tex_noise, p / 23.0).r;
	// greener in the north, semi-arid toward Morocco; the Atlantic islands stay fairly green
	float lat = 36.0 - wpos.z / 300.0;
	float dryness = clamp(smoothstep(36.2, 32.0, lat) * (1.0 - 0.55 * smoothstep(1900.0, 1200.0, wpos.x)) + dryness_bias, 0.0, 1.0);

	vec3 grass = tex2(tex_grass, p);
	vec3 dry = tex2(tex_dry, p);
	vec3 dirt = tex2(tex_dirt, p);
	vec3 sand = tex2(tex_sand, p);
	vec3 snow = tex2(tex_snow, p);
	vec3 bw = pow(abs(wnrm), vec3(4.0)); bw /= (bw.x + bw.y + bw.z);
	vec3 rock = texture(tex_rock, wpos.zy / 14.0).rgb * bw.x + texture(tex_rock, p / 14.0).rgb * bw.y + texture(tex_rock, wpos.xy / 14.0).rgb * bw.z;

	float dry_w = clamp(smoothstep(0.5, 0.75, n1 + dryness * 0.4) + smoothstep(45.0, 110.0, h) * 0.8 + dryness * 0.5, 0.0, 1.0);
	float dirt_w = smoothstep(0.68, 0.8, n2) * 0.55 * (1.0 - smoothstep(60.0, 90.0, h));
	float sand_w = 1.0 - smoothstep(1.0, 2.2 + n3 * 1.2, h);
	float rock_w = max(smoothstep(0.16, 0.30, slope + n3 * 0.05), smoothstep(135.0, 170.0, h + n2 * 20.0));
	float snow_w = smoothstep(185.0, 205.0, h + n2 * 15.0) * (1.0 - smoothstep(0.35, 0.55, slope));

	vec3 col = mix(grass, dry, dry_w);
	col = mix(col, dirt, dirt_w);
	col *= 0.9 + 0.2 * n2;                        // broad colour variation
	col = mix(col, rock, rock_w);
	col = mix(col, sand, sand_w);
	col *= mix(0.78, 1.0, smoothstep(-0.2, 0.6, h)); // wet sand at the waterline
	col = mix(col, snow, snow_w);
	ALBEDO = col * brightness;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

#include "res://shaders/toon_light.gdshaderinc"
