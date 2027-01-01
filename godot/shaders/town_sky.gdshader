// Stage 2.68, and since 2.82 at sea too: the sky (scripts/town_sky.gd): the blue of the hour, the sun or the moon, stars, and clouds that drift with the wind, as many and as dark as the weather there has them.
// Drawn on the inside of a ball about the eye, behind everything; the light of the scene and what is mirrored in it still come from the plain sky of the Environment, which need not be worked out anew for it.
// Stage 2.82: each bit of cloud is as thick and as dark as the weather is at the place it hangs over (sky_weather.gdshaderinc), so a storm is seen to come up and to pass.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled, ambient_light_disabled;

#include "res://shaders/screen_colour.gdshaderinc"
#include "res://shaders/sky_weather.gdshaderinc"

uniform vec2 eye = vec2(0.0);         // where in the world one looks from
uniform vec3 top = vec3(0.22, 0.48, 0.86);
uniform vec3 horizon = vec3(0.74, 0.86, 0.95);
uniform vec3 sun_dir = vec3(0.3, 0.8, 0.2);
uniform vec3 sun_colour = vec3(1.0, 0.95, 0.85);
uniform vec3 moon_dir = vec3(-0.3, 0.7, 0.2);
uniform float day = 1.0;
uniform float dusk = 0.0;
uniform float gloom = 0.0;            // how dark the weather is where one stands
uniform float flash = 0.0;

varying vec3 way;

void vertex() {
	way = VERTEX;
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION.z = POSITION.w * -0.999999;
#else
	POSITION.z = POSITION.w * 0.000001;
#endif
}

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.55); }

void fragment() {
	vec3 d = normalize(way);
	float up = max(d.y, 0.0);
	vec3 c = mix(horizon, top, 1.0 - pow(1.0 - up, 3.4));
	float s = dot(d, sun_dir);
	c += sun_colour * (pow(max(s, 0.0), 6.0) * 0.16 * dusk + pow(max(s, 0.0), 220.0) * 0.45) * (1.0 - gloom) * step(-0.08, sun_dir.y);
	float night = 1.0 - day;
	float veil = 0.0;                                                 // what hides sun, moon and stars
	vec3 cl = vec3(0.0);
	float ca = 0.0;
	if (d.y > 0.012) {
		vec2 drift = wx_sky.xy;
		vec2 q = d.xz / (d.y + 0.11);
		float far = smoothstep(0.012, 0.16, d.y);
		vec2 at = eye + q * WX_HEIGHT;
		float w = wx_at(eye + q * 420.0);                             // (rain clouds hang lower than the others)
		w = max(w, wx_sky.w * smoothstep(0.30, 0.75, wx_sky.w));      // (in the thick of it one sees no edge)
		float cover = wx_cover(w);
		float dark = smoothstep(0.16, 0.95, w);
		vec2 u = at * WX_SCALE + drift;
		vec2 to_sun = normalize(sun_dir.xz + vec2(1e-3));
		float n = texture(wx_clouds, u).r + (texture(wx_clouds, u * 3.1 + drift * 0.5).g * 0.6 + texture(wx_clouds, u * 7.3 + drift).g * 0.4 - 0.5) * 0.34;
		float edge = 1.0 - cover;
		float a = smoothstep(edge, edge + 0.05, n);
		if (a > 0.0) {
			// lit from where the sun stands: brighter on that side, three tones, as everything else is drawn
			float n2 = texture(wx_clouds, u + to_sun * 0.012).r + (texture(wx_clouds, u * 3.1 + drift * 0.5 + to_sun * 0.02).g - 0.5) * 0.34;
			float lit = clamp(0.62 + (n - n2) * 3.4 - (n - edge) * 0.75, 0.0, 1.0);
			lit = mix(lit, floor(lit * 3.0 + 0.5) / 3.0, 0.55);
			vec3 white = mix(vec3(1.0), sun_colour, (0.25 + 0.6 * dusk) * (1.0 - dark)) * mix(1.0, 0.44, dark);
			vec3 shade = mix(mix(top, horizon, 0.55), vec3(0.66, 0.70, 0.78), 0.55) * mix(1.0, 0.42, dark);
			cl = mix(shade, white, lit) * mix(vec3(0.13, 0.16, 0.24), vec3(1.0), day);
			cl = mix(horizon * mix(1.0, 0.72, dark * (1.0 - gloom)), cl, 0.35 + 0.65 * far);
			ca = a * far;
		}
		float thin = smoothstep(0.62, 1.0, texture(wx_clouds, q * vec2(0.05, 0.11) + drift * 0.4).b) * 0.38 * (1.0 - gloom) * far;
		c = mix(c, mix(horizon, vec3(1.0), 0.6 * day), thin);
		veil = max(ca, thin * 0.6);
	}
	// the sun
	c = mix(c, sun_colour * 1.15, smoothstep(0.99925, 0.99945, s) * (1.0 - veil) * (1.0 - gloom * 0.9) * step(-0.05, sun_dir.y));
	// the moon and the stars
	if (night > 0.02 && d.y > 0.0) {
		float m = dot(d, moon_dir);
		float disc = smoothstep(0.99955, 0.99968, m);
		vec3 across = normalize(cross(moon_dir, vec3(0.0, 1.0, 0.0)));
		float dark = smoothstep(0.99925, 0.9994, dot(d, normalize(moon_dir + across * 0.016)));                 // (three quarters full)
		c += vec3(0.30, 0.36, 0.50) * pow(max(m, 0.0), 90.0) * 0.30 * night * (1.0 - veil) * (1.0 - gloom);
		c = mix(c, vec3(0.93, 0.95, 0.99) * (1.0 - 0.55 * dark), disc * night * (1.0 - veil) * (1.0 - gloom * 0.8));
		vec3 g = d * 118.0;
		vec3 cell = floor(g);
		float h = hash(cell);
		if (h > 0.974) {
			vec3 off = vec3(hash(cell + 1.7), hash(cell + 4.1), hash(cell + 9.3)) * 0.6 + 0.2;
			float r = length(g - cell - off);
			c += vec3(0.9, 0.93, 1.0) * smoothstep(0.17, 0.03, r) * (0.30 + 0.90 * fract(h * 311.0) * fract(h * 311.0)) * smoothstep(0.35, 0.95, night) * (1.0 - veil) * (1.0 - gloom) * smoothstep(0.0, 0.25, d.y);
		}
	}
	c = mix(c, cl, ca);
	c = mix(c, vec3(0.85, 0.88, 0.98), flash * 0.55 * (0.5 + 0.5 * ca));
	ALBEDO = to_light(c);
}
