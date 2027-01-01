// Stage 2.82: the clouds and the weather as they lie over the map, for all that shows them (the sky, the sea, the land): one and the same, so a cloud's shadow lies under the cloud, and a storm darkens the sea beneath it.
// Weather (scripts/weather.gd) keeps these up to date. MUST agree with Weather.intensity_at() and Weather.gloom().
global uniform sampler2D wx_clouds : filter_linear_mipmap, repeat_enable;      // r: where there are any, evenly spread from 0 to 1; g: their billows; b: high thin ones
global uniform vec4 wx_sky;          // x, y: how far the clouds have drifted (in pictures of them); z: the cover everywhere (Weather.base); w: the weather where the player is (Weather.local)
global uniform vec4 wx_cell_0;       // the four nearest rain clouds: x, z, 1 / radius, strength
global uniform vec4 wx_cell_1;
global uniform vec4 wx_cell_2;
global uniform vec4 wx_cell_3;
global uniform vec4 wx_sun;          // x, y: from the ground to the cloud that shades it (metres); z: how strong such a shadow is

const float WX_HEIGHT = 900.0;                        // of the cloud deck
const float WX_SCALE = 0.085 / WX_HEIGHT;             // pictures to the metre

// 0 clear ... 1 storm, at p (x, z in the world)
float wx_at(vec2 p) {
	float w = 1.0 - wx_sky.z;
	if (wx_cell_0.w > 0.0) {                       // (the nearest first: with none there are no others)
		w *= 1.0 - wx_cell_0.w * (1.0 - smoothstep(0.3, 1.0, length(p - wx_cell_0.xy) * wx_cell_0.z));
		if (wx_cell_1.w > 0.0) {
			w *= 1.0 - wx_cell_1.w * (1.0 - smoothstep(0.3, 1.0, length(p - wx_cell_1.xy) * wx_cell_1.z));
			w *= 1.0 - wx_cell_2.w * (1.0 - smoothstep(0.3, 1.0, length(p - wx_cell_2.xy) * wx_cell_2.z));
			w *= 1.0 - wx_cell_3.w * (1.0 - smoothstep(0.3, 1.0, length(p - wx_cell_3.xy) * wx_cell_3.z));
		}
	}
	return 1.0 - w;
}

// how much of the sky is clouded in such weather
float wx_cover(float w) {
	return 0.14 + 0.20 * smoothstep(0.0, 0.14, w) + 0.42 * smoothstep(0.13, 0.27, w) + 0.42 * smoothstep(0.26, 0.58, w);
}

// how bright the light is at p by what it is where the player is (whose light the whole scene has)
float wx_light(vec2 p) {
	float w = wx_at(p);
	float here = mix(1.0, 0.62, smoothstep(0.05, 0.85, wx_sky.w));
	float l = mix(1.0, 0.62, smoothstep(0.05, 0.85, w)) / here;
	if (wx_sun.z > 0.001) {
		vec2 u = (p + wx_sun.xy) * WX_SCALE + wx_sky.xy;
		float n = texture(wx_clouds, u).r + (texture(wx_clouds, u * 3.1 + wx_sky.xy * 0.5).g - 0.5) * 0.30;
		float edge = 1.0 - wx_cover(w);
		l *= 1.05 - wx_sun.z * smoothstep(edge - 0.04, edge + 0.14, n) * (1.0 - smoothstep(0.20, 0.45, w));
	}
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	l *= l;                                     // (in linear light: to be seen as much)
#endif
	return l;
}
