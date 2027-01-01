// Stage 2.82: a rain cloud seen from afar (scripts/weather_fx.gd): one upright picture turned to the eye, worked out here: its flat dark foot, the heap above it -- of a thunderstorm a tower that spreads into an anvil --
// and the rain that hangs under it down to the sea. (It was some hundred balls of 100 triangles each and a cylinder of rain.)
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, ambient_light_disabled;

#include "res://shaders/screen_colour.gdshaderinc"
global uniform sampler2D wx_clouds : filter_linear_mipmap, repeat_enable;

uniform vec2 size = vec2(2400.0, 1400.0);        // metres
uniform float foot = 320.0;                      // how high its foot is
uniform float peak = 0.5;                        // how great a storm it comes to
uniform float dark = 0.5;                        // and how dark it is now
uniform float amount = 0.5;                      // of rain
uniform float seed = 0.0;
uniform float time = 0.0;
uniform float fade = 1.0;
uniform float far = 0.0;                         // how much of it the air between takes away
uniform vec2 sun = vec2(0.5, 0.5);               // where the sun stands from it, across and up
uniform vec3 horizon = vec3(0.74, 0.86, 0.95);
uniform vec3 sun_colour = vec3(1.0, 0.95, 0.85);
uniform float day = 1.0;
uniform float dusk = 0.0;
uniform vec2 strike = vec2(0.0);                 // x: where in it lightning is (-1 to 1); y: how bright

const vec2 n_off = vec2(0.31, 0.17);

vec2 heap(vec2 p) {                              // how deep in the cloud p is (metres; x across, y above its foot), and how its great billows swell there
	vec2 u = p / 3600.0 + vec2(seed * 0.37, seed * 0.61 - time * 0.0005);
	float b1 = textureLod(wx_clouds, u * 0.42, 1.0).g - 0.5, b2 = textureLod(wx_clouds, u * 0.95 + n_off, 1.0).g - 0.5;
	float n = (textureLod(wx_clouds, u, 4.0).r - 0.5) * 0.6 + b1 * 1.7 + b2 * 0.8 + (texture(wx_clouds, u * 2.6).g - 0.5) * 0.34 + (texture(wx_clouds, u * 7.0).g - 0.5) * 0.12;
	float tall = size.y - foot;
	float h = p.y / tall;
	float half_w = size.x * 0.5;
	float big = smoothstep(0.72, 0.86, peak);
	float w = mix(0.80 - 0.50 * smoothstep(0.0, 1.0, h), 0.84 - 0.50 * smoothstep(0.05, 0.38, h) + 0.34 * smoothstep(0.66, 0.90, h), big);      // the tower and its anvil
	float lean = big * smoothstep(0.55, 1.0, h) * 0.12;
	float side = (w - abs(p.x / half_w - lean)) * half_w;
	float lid = (0.90 - h) * tall * mix(1.0, 1.3, big);
	return vec2(min(side, lid) * 0.9 + n * mix(300.0, 210.0, big * smoothstep(0.7, 0.95, h)) * smoothstep(-10.0, 90.0, p.y), b1 * 1.5 + b2 * 0.9 + (textureLod(wx_clouds, u * 2.3, 1.0).g - 0.5) * 0.35);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, (1.0 - UV.y) * size.y - foot);
	vec2 at = heap(p);
	float d = at.x;
	float a = smoothstep(0.0, 38.0, d) * smoothstep(-26.0, 14.0, p.y + 14.0 * sin(p.x * 0.021 + seed));
	vec3 night = mix(vec3(0.13, 0.16, 0.24), vec3(1.0), day);
	vec3 c = vec3(0.0);
	if (a > 0.0) {
		float swell = at.y - heap(p + normalize(sun + vec2(1e-3)) * 62.0).y;                 // (its billows are bright toward the sun)
		float lit = clamp(0.46 + swell * 1.25 + 0.34 * smoothstep(0.0, 750.0, p.y) + 0.16 * (1.0 - smoothstep(0.0, 160.0, d)) - 0.40 * (1.0 - smoothstep(0.0, 300.0, p.y)), 0.0, 1.0);
		lit = mix(lit, floor(lit * 4.0 + 0.5) / 4.0, 0.40);
		vec3 white = mix(vec3(1.0), sun_colour, 0.25 + 0.6 * dusk) * mix(0.98, 0.72, dark);
		vec3 shade = mix(vec3(0.62, 0.66, 0.74), vec3(0.21, 0.24, 0.30), dark);
		c = mix(shade, white, lit) * night;
	}
	// the rain
	float fall = 0.0;
	if (amount > 0.01 && p.y < 30.0) {
		float across = p.x / (size.x * 0.5);
		float x = p.x + p.y * 0.16;
		float veils = texture(wx_clouds, vec2(x / 1500.0 + seed, 0.3 + time * 0.0016)).r * 0.75 + texture(wx_clouds, vec2(x / 260.0, p.y / 2600.0 + time * 0.03)).g * 0.45;
		fall = amount * smoothstep(0.25, 0.95, veils) * (1.0 - smoothstep(0.34, 0.66, abs(across + 0.03))) * smoothstep(30.0, -40.0, p.y) * mix(0.80, 1.0, smoothstep(-foot, 0.0, p.y));
	}
	vec3 wet = mix(horizon, vec3(0.34, 0.38, 0.44) * night, 0.72);
	float al = a + fall * (1.0 - a) * 0.85;
	c = mix(wet, c, al > 0.0 ? a / al : 0.0);
	c = mix(c, horizon, clamp(far * mix(1.25, 0.75, smoothstep(0.0, 700.0, p.y)), 0.0, 1.0));
	if (strike.y > 0.0) {
		vec2 k = (p - vec2(strike.x * size.x * 0.3, 130.0)) / 520.0;
		c += vec3(0.75, 0.80, 1.0) * strike.y * exp(-dot(k, k));
	}
	ALBEDO = to_light(c);
	ALPHA = al * fade;
}
