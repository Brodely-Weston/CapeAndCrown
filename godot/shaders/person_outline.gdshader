// The line round people (Stage 1.91: a fine one, in a darker shade of whatever it goes round), drawn in with whatever lies under other clothes.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 pal[44];
uniform vec4 skin = vec4(0.9, 0.7, 0.6, 1.0);
uniform float outline_width = 0.0015;
uniform bool face = false;
uniform float capped = 90.0;
uniform float neck_y = 1.3;
uniform float no_head = 0.0;
uniform float neck = 0.84;                // where head and body meet, in heights: no line there
varying flat int row;
varying float vy;
varying float tucked;

#include "res://shaders/person.gdshaderinc"
#include "res://shaders/screen_colour.gdshaderinc"

void vertex() {
	row = int(UV.y + 0.5);
	vy = VERTEX.y;
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float w = outline_width * clamp(d / 5.0, 0.45, 1.7);
	if (!face && row < 4 && UV2.x > neck && UV2.x < 1.5) { w = -0.003; }
	if (face) { w = mix(-0.001, w, smoothstep(neck_y + 0.004, neck_y + 0.012, VERTEX.y)); }
	vec3 v = under_clothes(VERTEX, NORMAL, UV, UV2);
	tucked = !face && row < 4 && ((UV2.x > 1.99 && UV2.x < 2.6) || (UV2.x > 0.36 && UV2.x < 0.95) || (UV2.x > 0.95 && UV2.x < 1.99)) && distance(v, VERTEX) > 0.002 ? 1.0 : 0.0;
	if (!face && row / 4 == 1 && buried(UV2)) { tucked = 1.0; }
	if (no_head > 0.5 && row < 4 && UV2.x > neck - 0.045 && UV2.x < 1.5) { tucked = 1.0; }
	VERTEX = v + NORMAL * w;
	if (face && UV2.y > 0.99) { VERTEX = vec3(0.0); }
}

void fragment() {
	if (tucked > 0.02 || (row / 4 == 5 && cover[6].z > UV2.x && UV2.x > cover[6].y && UV2.y > cover[6].w - 0.004)) { discard; }      // (see person.gdshader)
	vec3 c;
	if (face) {
		vec2 p = vec2(abs(UV.x * 360.0 - 90.0), 90.0 - UV.y * 180.0);
		vec2 e = (p - vec2(21.0, -13.0)) / vec2(19.0, 16.0);
		if (vy < neck_y + 0.007 || p.y > capped || dot(e, e) < 1.0 || p.y < -89.0 || (p.x < 13.0 && p.y < -39.0 && p.y > -52.0)) { discard; }
		c = skin.rgb * vec3(0.50, 0.30, 0.30);
	} else { c = row < 4 ? pal[row].rgb * vec3(0.50, 0.30, 0.30) : pal[row].rgb * vec3(0.36, 0.30, 0.38) + vec3(0.02, 0.01, 0.02); }
	ALBEDO = to_light(c);
}
