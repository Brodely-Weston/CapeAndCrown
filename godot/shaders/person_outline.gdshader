// The ink line round people (see outline.gdshader), drawn in with whatever lies under other clothes.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.20, 0.13, 0.11, 1.0);
uniform float outline_width = 0.0024;
uniform bool face = false;                // a head: no line about its lashes, brows, eyes and teeth (see face.gdshader)

#include "res://shaders/person.gdshaderinc"

void vertex() {
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX = under_clothes(VERTEX, NORMAL, UV, UV2) + NORMAL * outline_width * clamp(d / 6.0, 0.35, 1.7);
	if (face && UV2.y > 0.99) { VERTEX = vec3(0.0); }
}

void fragment() {
	if (face) {                                    // nor in the nostrils, between the lips or round the eyes
		vec2 p = vec2(abs(UV.x * 360.0 - 90.0), 90.0 - UV.y * 180.0);
		vec2 e = (p - vec2(22.0, -11.0)) / vec2(20.0, 17.0);
		if (dot(e, e) < 1.0 || p.y < -66.0 || (p.x < 11.0 && p.y < -17.0 && p.y > -36.0) || (p.x < 18.0 && p.y < -33.0 && p.y > -52.0)) { discard; }
	}
	ALBEDO = outline_color.rgb;
}
