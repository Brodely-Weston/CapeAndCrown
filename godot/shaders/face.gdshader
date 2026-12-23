// A face. Its features are part of the model (tools/people/style.py, faces.py): this only colours them, and draws what is truly flat -- the iris, a blush, freckles.
// UV2.x: on the skin how far from the shadow that the jaw throws (0.5 its edge), elsewhere how open to the light; UV2.y: what it is -- below 1 skin, by how much
// it is lip; 1, 2 the eyeballs (UV: the place on them, tenths of a head from the middle of the eye); 3 lashes; 4 thin lines; 5 brows; 6 the edge of a lid; 7 inside
// the mouth; 8 teeth. On the skin UV is longitude and latitude, the face looking along longitude 90. Blinking, moods and speech are blend shapes (character_rig.gd).
shader_type spatial;
render_mode cull_back;

uniform vec4 skin = vec4(0.95, 0.82, 0.70, 1.0);
uniform vec4 eye_color = vec4(0.35, 0.55, 0.75, 1.0);
uniform vec4 brow_color = vec4(0.22, 0.14, 0.08, 1.0);
uniform vec4 lash_color = vec4(0.16, 0.09, 0.10, 1.0);
uniform vec2 iris = vec2(0.0118, 0.0142);
uniform float eye_top = 0.015;
uniform vec2 look = vec2(0.0);
uniform float blush = 0.30;
uniform float lips = 0.0;                   // how red (0 bare .. 1 a painted lady)
uniform float pupil_scale = 1.0;
uniform float sparkle = 0.0;
uniform float freckles = 0.0;
uniform float capped = 90.0;                // under a hat: nothing of the head above this latitude
uniform float mole = 0.0;                   // beauty mark under an eye: -1 / 0 / 1

varying flat float what;

#include "res://shaders/screen_colour.gdshaderinc"
#include "res://shaders/person_light.gdshaderinc"

float fill(float e) { float w = max(fwidth(e), 1e-4); return 1.0 - smoothstep(1.0 - w, 1.0 + w, e); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ell(vec2 p, vec2 c, vec2 r) { vec2 d = (p - c) / r; return dot(d, d); }

vec3 eyeball(vec2 p, float side) {
	vec3 k = eye_color.rgb;
	vec3 e = vec3(0.975, 0.965, 0.965);
	vec2 q = (p - vec2(look.x * side - iris.x * 0.05, look.y + 0.0012)) / iris;
	float r = length(q);
	float aa = max(fwidth(r), 1e-3);
	// flat tones, as drawn: dark above, clear in the middle, a pool of light below
	vec3 c = mix(k, k * 0.40, smoothstep(-0.02, 0.50, q.y));
	c = mix(c, min(k * 1.45 + 0.13, vec3(1.0)), 0.80 * (1.0 - smoothstep(0.30, 1.0, ell(q, vec2(0.0, -0.58), vec2(0.60, 0.40)))));
	c = mix(c, k * 0.28, smoothstep(0.84 - aa, 0.88 + aa, r));
	c = mix(c, k * 0.13, fill(ell(q, vec2(0.0, 0.02), vec2(0.34, 0.42) * pupil_scale)));
	e = mix(e, c, 1.0 - smoothstep(-aa, aa, r - 1.0));
	e *= mix(vec3(1.0), vec3(0.62, 0.55, 0.66), smoothstep(-0.0008, 0.0008, p.y - eye_top * 0.62));      // the lid's shadow, a clean edge
	e = mix(e, vec3(1.0), fill(ell(q, vec2(-0.36 * side, 0.42), vec2(0.27, 0.23))));                        // the same side in both eyes
	e = mix(e, vec3(1.0), 0.85 * fill(ell(q, vec2(0.38 * side, -0.26), vec2(0.13, 0.11))));
	if (sparkle > 0.5) { e = mix(e, vec3(1.0), 0.85 * fill(ell(q, vec2(0.42 * side, 0.30), vec2(0.10, 0.09)))); }
	return e;
}

void vertex() { what = UV2.y; }

void fragment() {
	vec3 col;
	tone_skin = 1.0;
	sunlit = 1.0;
	if (what < 0.99) {
		vec2 p = vec2(UV.x * 360.0 - 90.0, 90.0 - UV.y * 180.0);
		if (p.y > capped) { discard; }
		col = skin.rgb;
		vec2 f = vec2(abs(p.x), p.y);
		col = mix(col, col * 0.72 + vec3(1.0, 0.48, 0.42) * 0.28, blush * (1.0 - smoothstep(0.0, 1.0, ell(f, vec2(29.0, -33.0), vec2(16.0, 9.0)))));
		if (freckles > 0.0) {
			vec2 cell = floor(p / 2.6);
			float k = step(0.78, hash(cell)) * fill(ell(p - (cell + 0.2 + 0.6 * vec2(hash(cell + 7.0), hash(cell + 19.0))) * 2.6, vec2(0.0), vec2(0.28 + 0.20 * hash(cell + 3.0))));
			col = mix(col, col * vec3(0.82, 0.62, 0.52), k * freckles * fill(ell(f, vec2(15.0, -27.0), vec2(11.0, 5.0))));
		}
		if (abs(mole) > 0.5) { col = mix(col, vec3(0.28, 0.16, 0.14), fill(ell(p, vec2(28.0 * sign(mole), -34.0), vec2(0.9, 0.7)))); }
		col = mix(col, col * vec3(0.90, 0.66, 0.62), 0.85 * fill(ell(f, vec2(0.0, -28.6), vec2(3.4, 1.0))));                 // under the nose, a small mark
		col = mix(col, col * vec3(0.98, 0.88, 0.86), 0.35 * (1.0 - smoothstep(0.2, 1.0, ell(f, vec2(0.0, -51.0), vec2(5.5, 1.8)))));      // and under the lip
		col = mix(col, col * vec3(0.96, 0.66, 0.64), smoothstep(0.30, 0.80, UV2.y) * (0.35 + 0.55 * lips));
		sunlit = smoothstep(0.47, 0.53, UV2.x);      // beneath the jaw
	} else if (what < 2.5) { col = eyeball((UV - 0.5) * 0.1, what < 1.5 ? 1.0 : -1.0);
	} else if (what < 3.5) { col = lash_color.rgb;
	} else if (what < 4.5) { col = mix(skin.rgb * vec3(0.70, 0.44, 0.42), lash_color.rgb, 0.30);
	} else if (what < 5.5) { col = brow_color.rgb;
	} else if (what < 6.5) { col = skin.rgb * mix(vec3(0.55, 0.36, 0.36), vec3(0.86, 0.66, 0.62), UV2.x);
	} else if (what < 7.5) { col = mix(vec3(0.36, 0.10, 0.12), vec3(0.72, 0.32, 0.32), UV2.x);
	} else { col = vec3(0.97, 0.95, 0.94); }
	ALBEDO = to_light(col);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
