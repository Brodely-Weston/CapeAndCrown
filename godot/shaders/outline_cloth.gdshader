// Ink outline that follows a pushed garment (outline.gdshader + cloth_push.gdshaderinc).
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.24, 0.17, 0.12, 1.0);
uniform float outline_width = 0.018;

#include "res://shaders/cloth_push.gdshaderinc"
#include "res://shaders/cutaway.gdshaderinc"

void vertex() {
	VERTEX = cloth_push(VERTEX);
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * outline_width * clamp(d / 45.0, 0.6, 3.0);
}

void fragment() {
	if (!IN_SHADOW_PASS && tw_cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, 0.6)) { discard; }
	ALBEDO = outline_color.rgb;
}
