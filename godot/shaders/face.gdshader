// A face (Stage 1.85). Its features are part of the model (tools/people/faces.py): this only colours them, and draws what is truly
// flat -- the iris on the eyeball, a blush, freckles. UV2.x: how open to the light; UV2.y: what it is -- below 1 skin, by how much
// it is lip; 1, 2 the eyeballs (UV: the place on them, tenths of a head from the middle of the eye); 3 lashes; 4 soft lashes; 5 brows;
// 6 the edge of a lid; 7 inside the mouth; 8 teeth. On the skin UV is longitude and latitude, the face looking along longitude 90.
// Blinking, moods and speech are blend shapes (scripts/character_rig.gd: face_update).
shader_type spatial;
render_mode cull_back;

uniform vec4 skin = vec4(0.95, 0.82, 0.70, 1.0);
uniform vec4 eye_color = vec4(0.35, 0.55, 0.75, 1.0);
uniform vec4 brow_color = vec4(0.22, 0.14, 0.08, 1.0);
uniform vec4 lash_color = vec4(0.10, 0.06, 0.07, 1.0);
uniform vec4 mouth_color = vec4(0.66, 0.30, 0.29, 1.0);

uniform vec2 iris = vec2(0.0118, 0.0130);   // its size, in heads
uniform float eye_top = 0.012;              // how high the upper lid stands
uniform float pupil_scale = 1.0;
uniform float sparkle = 0.0;
uniform vec2 look = vec2(0.0);              // where the eyes turn (heads to the side, up)
uniform float blush = 0.35;
uniform float freckles = 0.0;
uniform float lips = 0.0;                   // how red (0 bare .. 1 a painted lady)
uniform float mole = 0.0;                   // beauty mark under an eye: -1 / 0 / 1

varying flat float what;
varying float lip;

#include "res://shaders/screen_colour.gdshaderinc"
#include "res://shaders/toon_light.gdshaderinc"

float fill(float e) {                                  // inside an ellipse (e < 1), anti-aliased
	float w = max(fwidth(e), 1e-4);
	return 1.0 - smoothstep(1.0 - w, 1.0 + w, e);
}
float ell(vec2 p, vec2 c, vec2 r) { vec2 d = (p - c) / r; return dot(d, d); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

vec3 eyeball(vec2 p, float side) {
	vec3 ecol = eye_color.rgb;
	vec3 e = mix(vec3(0.965, 0.955, 0.95), vec3(0.86, 0.80, 0.80), smoothstep(0.010, 0.020, abs(p.x)));
	vec2 q = (p - vec2(look.x * side, look.y + eye_top * 0.10)) / iris;
	float r = length(q);
	float a = atan(q.y, q.x);
	float aa = max(fwidth(r), 1e-3);
	float up = clamp(q.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 c = mix(ecol * 1.30 + 0.06, ecol * 0.46, smoothstep(0.12, 0.88, up));                 // light pools in the lower half
	float fibre = 0.5 + 0.5 * sin(a * 23.0 + 2.0 * sin(a * 7.0)) * sin(a * 11.0 + 1.3);
	c *= mix(1.0, 0.86 + 0.28 * fibre, smoothstep(0.35, 0.60, r) * (1.0 - smoothstep(0.8, 0.95, r)) * (1.0 - smoothstep(0.03, 0.15, aa)));
	c = mix(c, ecol * 1.55 + 0.10, 0.60 * (1.0 - smoothstep(0.2, 1.0, ell(q, vec2(0.0, -0.55), vec2(0.62, 0.34)))));
	c = mix(c, ecol * 0.20, smoothstep(0.70, 0.96, r));                                          // the ring about it
	c = mix(c, vec3(0.05, 0.035, 0.055), 1.0 - smoothstep(-aa, aa, r - 0.42 * pupil_scale));
	e = mix(e, c, 1.0 - smoothstep(-aa, aa, r - 1.0));
	// the upper lid's shadow, then the light on the wet of the eye
	e *= mix(vec3(1.0), vec3(0.50, 0.46, 0.55), smoothstep(eye_top * 0.25, eye_top * 0.95, p.y));
	e = mix(e, vec3(1.0), fill(ell(q, vec2(-0.34, 0.40), vec2(0.25, 0.22))));
	e = mix(e, vec3(1.0), 0.75 * fill(ell(q, vec2(0.36, -0.42), vec2(0.12, 0.11))));
	if (sparkle > 0.5) { e = mix(e, vec3(1.0), 0.85 * fill(ell(q, vec2(0.40, 0.26), vec2(0.09, 0.09)))); }
	return e;
}

void vertex() {
	what = UV2.y;
	lip = UV2.y;
}

void fragment() {
	vec3 col;
	float open = UV2.x;
	if (what < 0.99) {
		vec2 p = vec2(UV.x * 360.0, 90.0 - UV.y * 180.0);
		col = skin.rgb;
		for (int i = 0; i < 2; i++) {
			float s = i == 0 ? -1.0 : 1.0;
			col = mix(col, col * 0.74 + vec3(1.0, 0.50, 0.46) * 0.26, (1.0 - smoothstep(0.0, 1.0, ell(p, vec2(90.0 + 29.0 * s, -28.0), vec2(16.0, 10.0)))) * blush);
			if (freckles > 0.0) {
				vec2 cell = floor(p / 2.6);
				float f = step(0.8, hash(cell)) * fill(ell(p - (cell + 0.2 + 0.6 * vec2(hash(cell + 7.0), hash(cell + 19.0))) * 2.6, vec2(0.0), vec2(0.30 + 0.22 * hash(cell + 3.0))));
				col = mix(col, col * vec3(0.78, 0.6, 0.5), f * freckles * fill(ell(p, vec2(90.0 + 14.0 * s, -25.0), vec2(9.0, 5.0))));
			}
		}
		if (abs(mole) > 0.5) { col = mix(col, vec3(0.25, 0.15, 0.12), fill(ell(p, vec2(90.0 + 29.0 * sign(mole), -31.0), vec2(0.8, 0.9)))); }
		// painted form: the sides of the nose and beneath it, under the lower lip, the hollow by the eyes
		vec2 no = vec2(abs(p.x - 90.0), p.y);
		float form = 0.36 * exp(-pow((no.x - 6.5) / 2.6, 2.0)) * smoothstep(-31.0, -25.0, no.y) * (1.0 - smoothstep(-20.0, -2.0, no.y));
		form += 0.26 * (1.0 - smoothstep(0.0, 1.0, ell(no, vec2(0.0, -29.8), vec2(9.0, 3.6))));
		form += 0.30 * (1.0 - smoothstep(0.0, 1.0, ell(no, vec2(12.5, -5.0), vec2(6.0, 9.0))));
		form += 0.13 * (1.0 - smoothstep(0.0, 1.0, ell(no, vec2(0.0, -47.0), vec2(12.0, 3.4))));
		col *= mix(vec3(1.0), vec3(0.80, 0.62, 0.57), min(form, 1.0));
		col = mix(col, min(col * 1.08 + 0.02, vec3(1.0)), 0.7 * exp(-pow(no.x / 2.2, 2.0)) * smoothstep(-27.0, -22.0, no.y) * (1.0 - smoothstep(-16.0, -6.0, no.y)));
		// a warmer nose and ears; and the lips
		col = mix(col, col * vec3(1.0, 0.90, 0.87), 0.6 * (1.0 - smoothstep(0.0, 1.0, ell(p, vec2(90.0, -22.0), vec2(8.0, 9.0)))));
		vec3 red = mix(col * vec3(0.90, 0.70, 0.66), mix(col, mouth_color.rgb * 1.2, 0.72), lips);
		col = mix(col, red, smoothstep(0.20, 0.75, lip));
		col *= mix(vec3(0.58, 0.40, 0.38), vec3(1.0), smoothstep(0.15, 1.0, open));
	} else if (what < 2.5) {
		col = eyeball((UV - 0.5) * 0.1, what < 1.5 ? 1.0 : -1.0);
	} else if (what < 3.5) { col = lash_color.rgb;
	} else if (what < 4.5) { col = mix(skin.rgb * vec3(0.75, 0.58, 0.54), lash_color.rgb, 0.45);
	} else if (what < 5.5) { col = brow_color.rgb;
	} else if (what < 6.5) { col = skin.rgb * mix(vec3(0.42, 0.27, 0.26), vec3(0.93, 0.80, 0.76), open);
	} else if (what < 7.5) { col = mix(vec3(0.16, 0.04, 0.06), vec3(0.62, 0.25, 0.26), open);
	} else { col = vec3(0.95, 0.93, 0.90) * open; }
	ALBEDO = to_light(col);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
