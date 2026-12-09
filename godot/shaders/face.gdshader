// Procedural anime face, drawn on the head's equirectangular UVs (u = longitude 0..360, v = latitude 90..-90;
// the face looks along longitude 90). Every feature is a uniform, so each townsperson gets a different face
// and the face can blink, talk and change expression at runtime (see scripts/character_rig.gd).
shader_type spatial;
render_mode cull_back;

uniform vec4 skin : source_color = vec4(0.95, 0.82, 0.70, 1.0);
uniform vec4 eye_color : source_color = vec4(0.35, 0.55, 0.75, 1.0);
uniform vec4 eye_color2 : source_color = vec4(0.35, 0.55, 0.75, 1.0);   // the other eye (heterochromia when different)
uniform vec4 brow_color : source_color = vec4(0.22, 0.14, 0.08, 1.0);
uniform vec4 lash_color : source_color = vec4(0.10, 0.06, 0.07, 1.0);
uniform vec4 mouth_color : source_color = vec4(0.60, 0.28, 0.28, 1.0);

// ---- the face's build (randomised per person)
uniform float eye_sep = 21.0;        // degrees of longitude from the centre line to each eye
uniform float eye_y = -11.0;         // eye height (latitude)
uniform float eye_w = 13.0;          // eye half-width
uniform float eye_h = 18.0;          // eye half-height
uniform float eye_tilt = 0.0;        // >0 outer corners up (tsurime), <0 down (tareme)
uniform float iris_scale = 1.0;
uniform float pupil_scale = 1.0;
uniform float lid = 0.0;             // resting heavy lids (0 open … 0.5 half-lidded, "sleepy")
uniform float lash = 0.5;            // upper lash weight
uniform float wing = 0.0;            // outer lash flick (0/1)
uniform float sparkle = 0.0;         // extra highlights (0/1)
uniform float brow_y = 0.0;
uniform float brow_thick = 1.0;
uniform float brow_tilt = 0.0;       // >0 inner ends lower (stern)
uniform int mouth_style = 0;         // 0 smile, 1 cat "ω", 2 small line, 3 open grin, 4 small "o", 5 frown
uniform float mouth_w = 1.0;
uniform float fang = 0.0;            // a little fang at the corner of an open mouth (0/1)
uniform float blush = 0.35;
uniform float freckles = 0.0;
uniform float mole = 0.0;            // beauty mark under an eye: -1 / 0 / 1

// ---- animated by the game
uniform float blink = 0.0;           // 0 open … 1 closed
uniform float happy = 0.0;           // 1 = smiling "^ ^" eyes
uniform float surprise = 0.0;        // 1 = wide eyes, tiny pupils, "o" mouth
uniform float brow_mood = 0.0;       // -1 worried/sad … +1 angry
uniform float mouth_open = 0.0;      // talking
uniform float smile = 0.0;           // 1 = open smile (overrides the mouth style)

#include "res://shaders/toon_light.gdshaderinc"

float fill(float e) {                                  // inside an ellipse (e < 1), anti-aliased
	float w = max(fwidth(e), 1e-4);
	return 1.0 - smoothstep(1.0 - w, 1.0 + w, e);
}
float band(float d, float th) {                        // |d| < th, anti-aliased
	float w = max(fwidth(d), 1e-4);
	return 1.0 - smoothstep(th - w, th + w, abs(d));
}
float ell(vec2 p, vec2 c, vec2 r) { vec2 d = (p - c) / r; return dot(d, d); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

vec3 draw_eye(vec3 col, vec2 p, float s, vec3 ecol) {
	vec2 c = vec2(90.0 + eye_sep * s, eye_y);
	float sc = 1.0 + 0.18 * surprise;
	float w = eye_w * sc, h = eye_h * sc;
	vec2 q = p - c;
	q.y -= (eye_tilt + 0.08 * brow_mood) * (s * q.x) / w * 3.0;   // outer corner up or down (anger lifts, sorrow droops)
	float open = clamp((1.0 - blink) * (1.0 - lid * (1.0 - surprise)) * (1.0 - 0.3 * max(brow_mood, 0.0)), 0.0, 1.0);
	float top_e = h * sqrt(max(0.0, 1.0 - (q.x / w) * (q.x / w)));
	float lid_line = h * (2.2 * open - 1.2) + h * 0.18 * (1.0 - (q.x / w) * (q.x / w));
	float ub = min(top_e, lid_line);
	float lb = -top_e;
	float in_x = 1.0 - smoothstep(w * 0.98, w * 1.0, abs(q.x));
	if (happy > 0.5) {                                 // "^ ^": an arch instead of an eye
		float arch = band(ell(q, vec2(0.0, -h * 0.35), vec2(w * 0.95, h * 0.75)) - 1.0, 0.22) * step(-h * 0.35, q.y);
		return mix(col, lash_color.rgb, arch);
	}
	float aa = max(fwidth(q.y), 1e-3);
	float visible = in_x * smoothstep(lb - aa, lb + aa, q.y) * (1.0 - smoothstep(ub - aa, ub + aa, q.y)) * step(lb, ub);
	// white, iris (light below, dark above), rim, pupil, highlights
	vec3 e = vec3(0.99, 0.98, 0.97);
	float is = iris_scale * (1.0 - 0.25 * surprise);
	vec2 ic = vec2(-0.5 * s, -1.0) * (w / 13.0);
	vec2 ir = vec2(10.2, 16.0) * (w / 13.0) * is;
	float g = clamp((q.y - (ic.y - ir.y * 0.9)) / (ir.y * 1.8), 0.0, 1.0);
	vec3 iris = mix(ecol * 1.15, ecol * 0.35, g);
	e = mix(e, iris, fill(ell(q, ic, ir)));
	e = mix(e, ecol * 0.3, fill(ell(q, ic, ir)) * (1.0 - fill(ell(q, ic, ir * 0.87))));
	float ps = pupil_scale * (1.0 - 0.45 * surprise);
	e = mix(e, vec3(0.07, 0.05, 0.09), fill(ell(q, ic + vec2(0.0, -0.5), vec2(4.2, 7.8) * (w / 13.0) * ps)));
	e = mix(e, vec3(1.0), fill(ell(q, ic + vec2(-3.1 * s, 6.5) * (w / 13.0), vec2(3.2, 4.2) * (w / 13.0))));
	e = mix(e, vec3(1.0), fill(ell(q, ic + vec2(3.1 * s, -5.5) * (w / 13.0), vec2(1.4, 1.7) * (w / 13.0))));
	if (sparkle > 0.5) {
		e = mix(e, vec3(1.0), fill(ell(q, ic + vec2(-4.5 * s, -2.0) * (w / 13.0), vec2(1.0, 1.2))));
		e = mix(e, vec3(1.0, 0.95, 0.85), fill(ell(q, ic + vec2(2.5 * s, 4.5) * (w / 13.0), vec2(0.9, 1.1))));
	}
	col = mix(col, e, visible);
	// upper lash follows the lid (a curved line when closed), lower lash, outer flick
	float th = h * (0.06 + 0.07 * lash);
	float closed = step(ub, lb);
	float lash_y = mix(ub, lb, closed);
	float upper = band(q.y - lash_y - th * 0.35, th) * (1.0 - smoothstep(w * 1.02, w * 1.1, abs(q.x)));
	col = mix(col, lash_color.rgb, upper);
	float lower = band(q.y - lb, h * 0.025) * step(3.0, abs(q.x)) * (1.0 - closed) * step(0.3, open) * step(0.0, s * q.x - 2.0);
	col = mix(col, lash_color.rgb * 2.8 + vec3(0.1), lower * 0.8);
	if (wing > 0.5) {
		col = mix(col, lash_color.rgb, fill(ell(q, vec2(s * w * 1.04, lash_y * 0.45 + h * 0.08), vec2(3.4, 1.6) * (w / 13.0))) * (1.0 - closed));
	}
	// brow: an arc above the eye; mood tilts the inner end down (angry) or up (worried)
	vec2 b = p - vec2(90.0 + (eye_sep + 1.0) * s, eye_y + 16.0 + brow_y + 3.0 * surprise);
	b.y += (brow_tilt + brow_mood * 0.9) * (-s * b.x) / 11.0 * 3.5;
	float brow = band(ell(b, vec2(0.0), vec2(11.0, 5.0)) - 1.0, 0.16 * brow_thick) * step(3.0, b.y);
	col = mix(col, brow_color.rgb, brow);
	return col;
}

void fragment() {
	vec2 p = vec2(UV.x * 360.0, 90.0 - UV.y * 180.0);
	vec3 col = skin.rgb * (0.92 + 0.08 * clamp((p.y + 60.0) / 120.0, 0.0, 1.0));
	// cheeks: blush, freckles, beauty mark
	for (int i = 0; i < 2; i++) {
		float s = i == 0 ? -1.0 : 1.0;
		vec2 bc = vec2(90.0 + (eye_sep + 7.0) * s, -29.0);
		col = mix(col, col * 0.65 + vec3(1.0, 0.55, 0.55) * 0.35, fill(ell(p, bc, vec2(8.5, 3.0))) * blush);
		if (freckles > 0.0) {
			vec2 cell = floor(p / 2.6);
			float f = step(0.8, hash(cell)) * fill(ell(p - (cell + 0.5) * 2.6, vec2(0.0), vec2(0.45)) * 1.0);
			col = mix(col, col * vec3(0.78, 0.6, 0.5), f * freckles * fill(ell(p, vec2(90.0 + 13.0 * s, -24.0), vec2(9.0, 5.0))));
		}
	}
	if (abs(mole) > 0.5) {
		col = mix(col, vec3(0.25, 0.15, 0.12), fill(ell(p, vec2(90.0 + (eye_sep + 6.0) * sign(mole), eye_y - eye_h - 5.0), vec2(0.9, 1.1))));
	}
	col = draw_eye(col, p, -1.0, eye_color.rgb);
	col = draw_eye(col, p, 1.0, eye_color2.rgb);
	// nose tick
	col = mix(col, col * 0.8, fill(ell(p, vec2(91.0, -28.0), vec2(0.9, 2.2))));
	// mouth
	vec2 m = p - vec2(90.0, -40.0);
	float mw = 4.5 * mouth_w;
	float talk = max(mouth_open, smile * 0.55);
	if (surprise > 0.5) {
		col = mix(col, vec3(0.35, 0.12, 0.14), fill(ell(m, vec2(0.0, -1.0), vec2(2.0, 2.4))));
	} else if (talk > 0.05 || mouth_style == 3) {
		float o = max(talk, mouth_style == 3 ? 0.6 : 0.0);
		float shape = ell(m, vec2(0.0, -0.4 - o * 1.2), vec2(mw * (0.8 + 0.3 * smile), 0.6 + o * 2.4));
		float upper_cut = step(m.y, 0.6 - m.x * m.x * 0.02 * smile);
		float inside = fill(shape) * upper_cut;
		vec3 mc = mix(vec3(0.35, 0.10, 0.13), vec3(0.85, 0.45, 0.45), fill(ell(m, vec2(0.0, -0.6 - o * 2.6), vec2(mw * 0.5, 0.4 + o * 0.9))));
		col = mix(col, mc, inside);
		if (fang > 0.5) {
			vec2 f = m - vec2(mw * 0.45, 0.2);
			col = mix(col, vec3(1.0), inside * step(f.y, 0.0) * step(-1.2, f.y) * step(abs(f.x), 0.5 + f.y * 0.4));
		}
	} else if (abs(brow_mood) > 0.6) {                   // cross or upset: a frown
		col = mix(col, mouth_color.rgb, band(ell(m, vec2(0.0, -3.0), vec2(mw * 0.8, 2.2)) - 1.0, 0.4) * step(-3.0, m.y));
	} else if (mouth_style == 1) {                        // cat mouth "ω"
		float a = band(ell(m, vec2(-1.6, 0.6), vec2(1.6, 1.2)) - 1.0, 0.35) * step(m.y, 0.6);
		float b2 = band(ell(m, vec2(1.6, 0.6), vec2(1.6, 1.2)) - 1.0, 0.35) * step(m.y, 0.6);
		col = mix(col, mouth_color.rgb, max(a, b2));
	} else if (mouth_style == 2) {
		col = mix(col, mouth_color.rgb, band(m.y, 0.35) * step(abs(m.x), mw * 0.55));
	} else if (mouth_style == 4) {
		col = mix(col, mouth_color.rgb * 0.7, fill(ell(m, vec2(0.0, -0.5), vec2(1.2, 1.4))));
	} else if (mouth_style == 5) {
		col = mix(col, mouth_color.rgb, band(ell(m, vec2(0.0, -3.0), vec2(mw * 0.8, 2.2)) - 1.0, 0.4) * step(-3.0, m.y));
	} else {
		col = mix(col, mouth_color.rgb, band(ell(m, vec2(0.0), vec2(mw, 2.2)) - 1.0, 0.4) * step(m.y, 0.0));
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
