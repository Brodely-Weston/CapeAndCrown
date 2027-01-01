// A person's skin, hair and clothes: one material for all of them (scripts/character_rig.gd), the colours in a palette (Stage 1.83; drawn in two clean
// tones since 1.91: person_light.gdshaderinc). On hair UV2 is where on the head a point lies: up it, and round it.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 pal[44];
varying flat int row;
varying float tucked;
varying float tucked_in;
varying vec3 on;
varying vec3 op;

#include "res://shaders/person.gdshaderinc"
#include "res://shaders/screen_colour.gdshaderinc"
#include "res://shaders/person_light.gdshaderinc"

uniform float no_head = 0.0;              // Stage 2.84: 1: looked at through his own eyes, he has no neck either (but his shadow has: CharacterRig.headless)
uniform float neck = 0.84;                // where head and body meet, in heights

void vertex() {
	row = int(UV.y + 0.5);
	vec3 v = under_clothes(VERTEX, NORMAL, UV, UV2);
	bool sleeved = max(max(max(cover[1].x, cover[4].x), cover[2].x), cover[6].x > 5.0 ? 0.0 : cover[6].x) > 0.15;
	tucked_in = row < 4 && ((UV2.x > 0.36 && UV2.x < 0.70) || (UV2.x > 0.95 && UV2.x < 1.99 && sleeved)) && distance(v, VERTEX) > 0.002 ? 1.0 : 0.0;     // wholly under something: not drawn
	tucked = row < 4 && ((UV2.x > 1.99 && UV2.x < 2.6) || (UV2.x > 0.60 && UV2.x < 0.79 && UV2.y > 0.085)) && sleeved && distance(v, VERTEX) > 0.002 ? 1.0 : 0.0;                 // an upper arm in its sleeve: not drawn at all
	if (no_head > 0.5 && !IN_SHADOW_PASS && row < 4 && UV2.x > neck - 0.045 && UV2.x < 1.5) { tucked = 1.0; }
	if (row / 4 == 1 && buried(UV2)) { tucked = 1.0; }          // (Stage 2.43: a shirt deep in the sleeve, or the armpit, of what is worn over it)
	VERTEX = row < 4 && UV2.x < 1.5 ? mix(v, VERTEX, smoothstep(neck - 0.022, neck - 0.004, UV2.x)) : v;      // (the neck stays as the head's is)
	on = NORMAL;
	op = VERTEX;
}

void fragment() {
	if (row / 4 == 5 && cover[6].z > UV2.x && UV2.x > cover[6].y && UV2.y > cover[6].w + 0.004) { discard; }      // a belt under a coat, to the very edge of the coat
	if (tucked > 0.02 || tucked_in > 0.99) { discard; }      // (and the armpit)
	vec3 c = pal[row].rgb;
	sunlit = 1.0;
	tone_skin = row < 4 ? 1.0 : 0.0;
	c *= mix(row < 4 ? vec3(0.90, 0.72, 0.70) : vec3(0.66, 0.60, 0.70), vec3(1.0), smoothstep(0.30, 0.62, UV.x));
	if (row == 36) {      // hair: darker toward the tips below, and one ragged band of light round the crown
		vec2 q = vec2((UV2.y - 0.5) * TAU, UV2.x - 0.5);                  // round the head, and up it
		c *= mix(vec3(0.80, 0.76, 0.86), vec3(1.0), smoothstep(-0.12, 0.03, q.y));
		c *= mix(vec3(0.70, 0.64, 0.76), vec3(1.0), smoothstep(0.70, 0.86, UV.x));     // between the locks
		// the sheen: a band round the crown, broken from lock to lock, only where the light comes from
		float a = q.x;
		float lockn = sin(a * 9.0) * 0.5 + sin(a * 21.0 + 1.7) * 0.5;
		float h = q.y - 0.070 - 0.010 * lockn;
		float band = (1.0 - smoothstep(0.0052, 0.0066, abs(h))) * smoothstep(-0.35, -0.15, lockn);
		c = mix(c, min(c * 1.32 + 0.06, vec3(1.0)), band * 0.75 * smoothstep(0.80, 0.92, UV.x));
	}
	ALBEDO = to_light(c);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
