// Stage 2.27: the shape of the sea, for whatever is drawn on it (ocean.gdshader, wake.gdshader). MUST match World.wave_height() in scripts/world.gd,
// by which ships ride. Two families of six wave trains each: the swell, blended to the direction the sea map gives, and the wind sea, to the wind.
// Every train has a length of its own (a few tenths either way), so they run into and out of step and the seas come in sets, three or four big ones and
// then a lull, as they do; and each travels at the speed deep water gives a wave of that length.
// Positions are metres from `the origin` (scripts/ocean.gd: near the camera). How far along each train is there is worked out in double
// precision by World.set_waves(), so the sea is as fine-grained off Japan as off Lisbon.
uniform sampler2D height_map : filter_linear, repeat_disable;   // R = terrain height, G = signed coast distance
uniform sampler2D sea_map : filter_linear, repeat_disable;      // RG = swell direction, B = exposure
uniform vec4 terrain_rect = vec4(0.0, 0.0, 1.0, 1.0);           // the origin's place on height_map (metres), and what that covers
uniform vec4 sea_rect = vec4(0.0, 0.0, 1.0, 1.0);               // the same for sea_map
uniform float sea_period = 0.0;                                 // metres round the world when the map wraps (World.wrap_w), else 0
uniform vec2 sea_size = vec2(1.0, 1.0);                         // texels
uniform vec4 trains[6];                                         // x, y: phase of the swell and wind-sea train at the origin; z: the wind sea's share
uniform float storm : hint_range(0.0, 1.0) = 0.0;
uniform vec2 shore_phase = vec2(0.0);                           // x: of the breakers in time; y: of their unevenness along the shore

const vec2 DIR[6] = vec2[](vec2(1.0, 0.0), vec2(0.5, 0.8660254), vec2(-0.5, 0.8660254), vec2(-1.0, 0.0), vec2(-0.5, -0.8660254), vec2(0.5, -0.8660254));
const float LONG_K[6] = float[](6.2831853 / 105.0, 6.2831853 / 91.0, 6.2831853 / 120.0, 6.2831853 / 98.0, 6.2831853 / 113.0, 6.2831853 / 127.0);
const float SHORT_K[6] = float[](6.2831853 / 44.0, 6.2831853 / 38.0, 6.2831853 / 50.0, 6.2831853 / 41.0, 6.2831853 / 47.0, 6.2831853 / 53.0);
const float SHORE_K = 6.2831853 / 36.0;

// (a cell's value is that of its corner, as in World._sample: half a texel over. Left out until Stage 2.27, so that near a shore the sea was drawn
// 7.5 m from where ships rode it, up to half a metre too high or low under them.)
vec2 map_uv(vec2 p) { return (p + terrain_rect.xy) / terrain_rect.zw + 0.5 / vec2(textureSize(height_map, 0)); }

float coast_dist(vec2 p) {
	vec2 uv = map_uv(p);
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) { return 3000.0; }
	return -textureLod(height_map, uv, 0.0).g;
}

// swell direction (xy) and exposure (z) from the sea map; off the map, the open Atlantic
vec3 sea_at(vec2 p) {
	vec2 q = p + sea_rect.xy;
	if (sea_period > 0.0) { q.x = mod(q.x, sea_period); }
	vec2 uv = (q / sea_rect.zw * sea_size + 0.5) / sea_size;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) { return vec3(0.917, 0.399, 1.0); }
	vec3 s = textureLod(sea_map, uv, 0.0).rgb;
	vec2 d = length(s.xy) > 0.01 ? normalize(s.xy) : vec2(0.917, 0.399);
	return vec3(d, s.z);
}

// near the shore: waves that come in square to it, and break (their foam is in ocean.gdshader). w: their size
vec4 shore_wave(vec2 p, float d) {
	if (d >= 380.0 || d <= 6.0) { return vec4(0.0); }
	float amp = 0.6 * (1.0 + storm) * smoothstep(380.0, 140.0, d) * smoothstep(6.0, 45.0, d) * (0.65 + 0.35 * sin(p.x * 0.011 + p.y * 0.007 + shore_phase.y));
	float f = d * SHORE_K + shore_phase.x;
	vec2 g = vec2(coast_dist(p + vec2(8.0, 0.0)) - d, coast_dist(p + vec2(0.0, 8.0)) - d) / 8.0;
	return vec4(amp * sin(f), g * (amp * SHORE_K * cos(f)), amp);
}

// x: height; y, z: its slope along x and z; w: the size of the waves here (swell and wind sea). short_: how much of the wind sea is drawn (far off,
// the ocean's grid is too coarse to carry it, and it would only shimmer)
vec4 waves(vec2 p, float short_) {
	float d = coast_dist(p);
	vec3 sea = sea_at(p);
	float al = sea.z * (0.42 + 2.0 * storm) * smoothstep(0.0, 60.0, d);
	float as = (0.10 + 1.25 * storm) * clamp(sea.z * 1.4, 0.25, 1.0) * smoothstep(0.0, 40.0, d);
	vec3 h = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		float wl = dot(DIR[i], sea.xy);
		if (wl > 0.0) {
			float k = LONG_K[i];
			float f = k * dot(DIR[i], p) + trains[i].x;
			float c = cos(f);
			float s = sin(f);
			float a = wl * wl / 1.5 * al;
			float b = 0.5 * k * al;
			h.x += a * (c + b * (2.0 * c * c - 1.0));             // (the second, half as long, makes crests sharper than troughs)
			h.yz -= DIR[i] * (a * k * s * (1.0 + 4.0 * b * c));
		}
		float ws = trains[i].z * short_;
		if (ws > 0.0) {
			float k = SHORT_K[i];
			float f = k * dot(DIR[i], p) + trains[i].y;
			float c = cos(f);
			float s = sin(f);
			float a = ws * as;
			float b = 0.5 * k * as;
			h.x += a * (c + b * (2.0 * c * c - 1.0));
			h.yz -= DIR[i] * (a * k * s * (1.0 + 4.0 * b * c));
		}
	}
	h += shore_wave(p, d).xyz;
	return vec4(h, al + as);
}
