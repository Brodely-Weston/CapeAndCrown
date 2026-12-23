// Procedural anime face, drawn on the head's equirectangular UVs (u = longitude 0..360, v = latitude 90..-90;
// the face looks along longitude 90). Every feature is a uniform, so each townsperson gets a different face
// and the face can blink, talk and change expression at runtime (see scripts/character_rig.gd).
shader_type spatial;
render_mode cull_back;

uniform vec4 skin = vec4(0.95, 0.82, 0.70, 1.0);
uniform vec4 eye_color = vec4(0.35, 0.55, 0.75, 1.0);
uniform vec4 eye_color2 = vec4(0.35, 0.55, 0.75, 1.0);   // the other eye (heterochromia when different)
uniform vec4 brow_color = vec4(0.22, 0.14, 0.08, 1.0);
uniform vec4 lash_color = vec4(0.10, 0.06, 0.07, 1.0);
uniform vec4 mouth_color = vec4(0.60, 0.28, 0.28, 1.0);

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
uniform float lips = 0.0;            // how red (0 bare .. 1 a painted lady)
uniform float mole = 0.0;            // beauty mark under an eye: -1 / 0 / 1

// ---- animated by the game
uniform float blink = 0.0;           // 0 open … 1 closed
uniform float happy = 0.0;           // 1 = smiling "^ ^" eyes
uniform float surprise = 0.0;        // 1 = wide eyes, tiny pupils, "o" mouth
uniform float brow_mood = 0.0;       // -1 worried/sad … +1 angry
uniform float mouth_open = 0.0;      // talking
uniform float smile = 0.0;           // 1 = open smile (overrides the mouth style)

#include "res://shaders/screen_colour.gdshaderinc"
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
	float sc = 1.0 + 0.15 * surprise;
	float w = eye_w * sc, h = eye_h * sc;
	vec2 q = p - c;
	float out_ = s * q.x / w;                                            // -1 at the nose .. 1 at the temple
	q.y -= (eye_tilt + 0.10 * brow_mood) * out_ * h * 0.9;
	float open = clamp((1.0 - blink) * (1.0 - lid * (1.0 - surprise)) * (1.0 - 0.25 * max(brow_mood, 0.0)), 0.0, 1.0);
	float ax = clamp(abs(out_ - 0.10 * (1.0 - out_ * out_)), 0.0, 1.0);
	float up = h * pow(max(0.0, 1.0 - pow(ax, 2.3)), 0.62);                 // the upper lid's arch, fullest a little outward
	float lo = -h * 0.66 * pow(max(0.0, 1.0 - pow(clamp(abs(out_ + 0.08), 0.0, 1.0), 2.8)), 0.75);
	float ub = mix(lo * 0.75, up, open);
	float aa = max(fwidth(q.y), 1e-3);
	float in_x = 1.0 - smoothstep(0.97, 1.0, abs(out_));
	float lw = 0.10 + 0.13 * lash;                                       // lash line: thin at the nose, heavy at the temple
	float taper = mix(0.35, 1.0, smoothstep(-0.9, 0.5, out_));
	// the crease above the lid
	float crease = band(q.y - ub - h * (0.34 - 0.06 * out_ * out_), h * 0.030) * (1.0 - smoothstep(0.62, 0.95, abs(out_ - 0.05))) * (0.35 + 0.65 * open);
	col = mix(col, col * vec3(0.70, 0.55, 0.52), crease * 0.8);
	if (happy > 0.5) {
		float arch = band(q.y - (h * 0.35 - h * 0.75 * out_ * out_), h * (0.10 + 0.06 * lash)) * in_x;
		return mix(col, lash_color.rgb, arch);
	}
	float visible = in_x * smoothstep(lo - aa, lo + aa, q.y) * (1.0 - smoothstep(ub - aa, ub + aa, q.y)) * step(lo, ub);
	vec3 e = mix(vec3(0.985, 0.975, 0.97), vec3(0.80, 0.80, 0.88), smoothstep(ub - h * 0.55, ub, q.y));      // the lid's shadow on the white
	float is = iris_scale * (1.0 - 0.22 * surprise);
	vec2 ir = vec2(min(h * 0.80, w * 0.62), h * 0.90) * is;
	vec2 ic = vec2(-0.03 * w * s, h * 0.10);
	float ie = ell(q, ic, ir);
	float g = clamp((q.y - (ic.y - ir.y)) / (2.0 * ir.y), 0.0, 1.0);
	vec3 iris = mix(ecol * 1.45 + 0.10, ecol * 0.42, smoothstep(0.15, 0.85, g));
	iris = mix(iris, ecol * 1.9 + 0.12, fill(ell(q, ic + vec2(0.0, -ir.y * 0.50), ir * vec2(0.62, 0.34))) * 0.55);      // light caught at the bottom
	e = mix(e, iris, fill(ie));
	e = mix(e, ecol * 0.22, fill(ie) * smoothstep(0.68, 0.92, ie));
	e = mix(e, vec3(0.06, 0.045, 0.07), fill(ell(q, ic + vec2(0.0, ir.y * 0.04), ir * vec2(0.40, 0.46) * pupil_scale * (1.0 - 0.4 * surprise))));
	e *= 1.0 - 0.35 * smoothstep(ub - h * 0.42, ub - h * 0.05, q.y) * fill(ie);
	e = mix(e, vec3(1.0), fill(ell(q, ic + vec2(-0.36, 0.40) * ir, ir * vec2(0.27, 0.24))));
	e = mix(e, vec3(1.0), 0.85 * fill(ell(q, ic + vec2(0.38, -0.44) * ir, ir * vec2(0.13, 0.12))));
	if (sparkle > 0.5) e = mix(e, vec3(1.0), 0.9 * fill(ell(q, ic + vec2(0.42, 0.30) * ir, ir * vec2(0.10, 0.10))));
	e = mix(e, ecol * 0.30, 0.75 * smoothstep(1.2, 3.4, aa));               // small on the screen, an eye is a dark spot
	col = mix(col, e, visible);
	float tail = smoothstep(0.80, 1.12, out_) * wing;                       // the outer lashes, swept up
	float lx = 1.0 - smoothstep(1.0, 1.05 + 0.16 * wing, abs(out_)) * step(0.0, out_) - step(out_, -0.99);
	float upper = band(q.y - ub - h * lw * taper * 0.35 - tail * h * 0.16, h * lw * taper * (1.0 - tail * 0.55)) * clamp(lx, 0.0, 1.0);
	float lower = band(q.y - lo, h * 0.028) * smoothstep(0.0, 0.5, out_) * step(out_, 0.92) * step(0.3, open);
	col = mix(col, mix(col, lash_color.rgb, 0.55), lower);
	col = mix(col, lash_color.rgb, upper);
	// brow: a tapering stroke, thick toward the nose
	vec2 b = p - vec2(90.0 + (eye_sep + 0.8) * s, eye_y + eye_h * 0.95 + 5.6 + brow_y + 3.0 * surprise);
	float bo = s * b.x / 11.5;
	float by = b.y - 1.9 * (1.0 - bo * bo) + (brow_tilt + brow_mood * 0.9) * (-bo) * 3.6 + 0.8 * bo;
	float bt = 0.95 * brow_thick * mix(1.0, 0.25, smoothstep(-0.7, 1.0, bo));
	col = mix(col, brow_color.rgb, band(by, bt) * (1.0 - smoothstep(0.93, 1.0, abs(bo))) * 0.92);
	return col;
}

void fragment() {
	vec2 p = vec2(UV.x * 360.0, 90.0 - UV.y * 180.0);
	vec3 col = skin.rgb * (0.92 + 0.08 * clamp((p.y + 60.0) / 120.0, 0.0, 1.0));
	// cheeks: blush, freckles, beauty mark
	for (int i = 0; i < 2; i++) {
		float s = i == 0 ? -1.0 : 1.0;
		vec2 bc = vec2(90.0 + (eye_sep + 7.0) * s, -29.0);
		col = mix(col, col * 0.72 + vec3(1.0, 0.50, 0.46) * 0.28, (1.0 - smoothstep(0.1, 1.0, ell(p, bc, vec2(11.0, 6.0)))) * blush * 1.4);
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
	col = mix(col, col * vec3(0.80, 0.68, 0.64), 0.95 * fill(ell(p, vec2(90.0, -28.6), vec2(3.0, 0.9))) * smoothstep(0.2, 2.0, abs(p.x - 90.0)));
	col = mix(col, min(col * 1.08 + 0.02, vec3(1.0)), 0.6 * fill(ell(p, vec2(90.0, -23.5), vec2(1.2, 1.6))));
	// lips: a little warmer than the skin, the lower one catching the light
	col = mix(col, mix(col, mouth_color.rgb * 1.35, 0.30 + 0.5 * lips), fill(ell(p, vec2(90.0, -40.9), vec2(5.4 * mouth_w, 2.1))) * (0.35 + 0.65 * lips));
	// mouth
	vec2 m = p - vec2(90.0, -40.0);
	float mw = 5.6 * mouth_w;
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
	ALBEDO = to_light(col);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
