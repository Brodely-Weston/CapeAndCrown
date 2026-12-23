// The ink line round people (see outline.gdshader), drawn in with whatever lies under other clothes.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.20, 0.13, 0.11, 1.0);
uniform float outline_width = 0.0024;

#include "res://shaders/person.gdshaderinc"

void vertex() {
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX = under_clothes(VERTEX, NORMAL, UV, UV2) + NORMAL * outline_width * clamp(d / 6.0, 0.35, 1.7);
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
