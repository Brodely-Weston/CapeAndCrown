
uniform sampler2D tex_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_dry : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_snow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
// Stage 1.66: the Arctic's pack ice and glaciers (tools/terrain/build_terrain.py: ice_mask.png, 255 = ice)
uniform sampler2D tex_ice : filter_linear, repeat_enable;
uniform vec2 ice_origin = vec2(0.0);     // world x, z of the mask's corner
uniform vec2 ice_size = vec2(1.0);       // metres it covers
uniform float dryness_bias = 0.0;   // global adjustment; regional dryness comes from latitude
uniform float brightness = 0.72;    // overall land brightness (lower = darker, less glare)

uniform vec2 world_offset = vec2(0.0);  // Stage 1.78: added to x, z where a scene is moved to its own origin (a town on foot)

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + vec3(world_offset.x, 0.0, world_offset.y);
	wnrm = NORMAL;
}

vec3 tex2(sampler2D t, vec2 p) {
	return mix(texture(t, p / 9.0).rgb, texture(t, p / 41.0).rgb, 0.45);
}

// Stage 1.34: Africa's climates (must match World.climate() in scripts/world.gd): x = dryness (dry grass), y = desert
// (sand and bare earth): the Sahara, the Nubian and Arabian shores of the Red Sea, the Horn and the Namib are desert;
// the Sahel, the Karoo and the East African savanna dry; the Guinea coast, Kongo and the Swahili south lush.
// Stage 1.36: the desert reaches east across Persia and Sind to the Thar; India and Ceylon are green.
vec2 climate(float lon, float lat) {
	float med = smoothstep(36.2, 32.0, lat) * (1.0 - smoothstep(14.0, 10.0, lat))
		* (1.0 - 0.55 * smoothstep(-13.7, -16.7, lon))                                   // the Atlantic islands stay greener
		* (1.0 - smoothstep(67.0, 71.0, lon));                                           // and India (Stage 1.36)
	float sahel = smoothstep(8.5, 11.0, lat) * (1.0 - smoothstep(15.0, 17.0, lat)) * (1.0 - smoothstep(40.0, 43.0, lon)) * 0.7;
	float savanna = smoothstep(32.5, 34.0, lon) * smoothstep(-26.0, -23.0, lat) * (1.0 - smoothstep(-4.0, -1.0, lat)) * (1.0 - smoothstep(52.0, 54.0, lon)) * 0.5;
	float karoo = smoothstep(16.0, 17.5, lon) * smoothstep(-35.0, -33.5, lat) * (1.0 - smoothstep(-25.0, -23.0, lat)) * (1.0 - smoothstep(28.0, 30.0, lon)) * 0.8;
	float sahara = smoothstep(14.5, 17.0, lat) * (1.0 - smoothstep(29.5, 31.5, lat)) * (1.0 - smoothstep(32.0, 33.5, lon));
	float arabia = smoothstep(32.5, 34.0, lon) * smoothstep(11.5, 13.0, lat) * (1.0 - smoothstep(29.8, 31.0, lat)) * (1.0 - smoothstep(69.0, 71.0, lon));
	float horn = smoothstep(40.5, 42.0, lon) * smoothstep(1.0, 3.0, lat) * (1.0 - smoothstep(11.0, 12.5, lat)) * (1.0 - smoothstep(52.0, 54.0, lon));
	float namib = (1.0 - smoothstep(16.0, 19.0, lon)) * smoothstep(-30.0, -28.0, lat) * (1.0 - smoothstep(-18.0, -16.0, lat));
	float desert = clamp(max(max(sahara, arabia), max(horn, namib)), 0.0, 1.0);
	float ow = smoothstep(-32.0, -28.0, lon);       // Stage 1.51: the Old World's climates only (not the Americas)
	// Stage 1.52: the coastal desert of Peru and northern Chile
	float peru = smoothstep(-82.5, -80.5, lon) * (1.0 - smoothstep(-70.5, -68.5, lon)) * smoothstep(-31.0, -28.5, lat) * (1.0 - smoothstep(-5.0, -3.0, lat));
	vec2 old = vec2(clamp(max(max(med, sahel), max(savanna, karoo)) + desert, 0.0, 1.0), desert) * ow;
	return vec2(max(old.x, peru), max(old.y, peru));
}

#ifndef TOWN
#include "res://shaders/sky_weather.gdshaderinc"
#endif

#ifdef TOWN
// (Stage 2.26: under a town on foot the ground is cut out where houses stand)
uniform sampler2D street_map_b : filter_linear, repeat_disable;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
#endif

void fragment() {
#ifdef TOWN
	if (texture(street_map_b, (wpos.xz - world_offset - map_rect.xy) / map_rect.zw).b > 0.516) discard;
#endif
	vec2 p = wpos.xz;
	float h = wpos.y;
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
	float n1 = texture(tex_noise, p / 520.0).r;
	float n2 = texture(tex_noise, p / 95.0).r;
	float n3 = texture(tex_noise, p / 23.0).r;
	// greener in the north, semi-arid toward Morocco, desert, savanna and tropics in Africa (Stage 1.34: 750 m to the
	// degree -- this still used the old 300; Stage 1.51: 1500 since Stage 1.44, as World.DEG -- it had been left at 750)
	float lat = 36.0 - wpos.z / 1500.0;
	float lon = wpos.x / 1500.0 - 20.0;
	vec2 cl = climate(lon, lat);
	float dryness = clamp(cl.x + dryness_bias, 0.0, 1.0);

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
	float snow_w = smoothstep(185.0, 205.0, h + n2 * 15.0) * (1.0 - smoothstep(0.35, 0.55, slope))
		* (1.0 - cl.y) * smoothstep(24.0, 32.0, abs(lat));         // (Stage 1.34) none in the deserts or the tropics

	vec3 col = mix(grass, dry, dry_w);
	col = mix(col, dirt, dirt_w);
	col = mix(col, mix(sand, dirt, smoothstep(0.35, 0.75, n1)) * 0.95, cl.y * (1.0 - smoothstep(60.0, 120.0, h) * 0.5));   // desert
	col *= 0.9 + 0.2 * n2;                        // broad colour variation
	col = mix(col, rock, rock_w);
	col = mix(col, sand, sand_w);
	col *= mix(0.78, 1.0, smoothstep(-0.2, 0.6, h)); // wet sand at the waterline
	col = mix(col, snow, snow_w);
	// (Stage 1.66) ice: white over everything but the steepest rock, with a ragged edge
	float ice = texture(tex_ice, (wpos.xz - ice_origin) / ice_size).r;
	ice = smoothstep(0.35, 0.65, ice + (n2 - 0.5) * 0.35 + (n3 - 0.5) * 0.15);
	vec3 ice_c = mix(snow * 1.04, vec3(0.86, 0.92, 0.98), 0.35) * (0.94 + 0.08 * n2);
	col = mix(col, ice_c, ice * (1.0 - smoothstep(0.45, 0.8, slope) * 0.7));
#ifndef TOWN
	col *= wx_light(wpos.xz);                     // (Stage 2.82: the shadows of clouds, and the dark under a storm)
#endif
	ALBEDO = col * brightness;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

#include "res://shaders/toon_light.gdshaderinc"
