// Very thin inverted-hull outline (a soft ink line), used as a next_pass on ships and buildings.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.24, 0.17, 0.12, 1.0);
uniform float outline_width = 0.018;

#include "res://shaders/cutaway.gdshaderinc"

void vertex() {
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	// Stage 2.41: none beyond 440 m. Farther off the line is a small part of a pixel wide: it was not a line any more, but dark specks that came and went with every movement. The shell is
	// drawn in to the thing itself there, and a little way behind it, straight away from the eye (measured at each corner: a street's walls may be one mesh, with its middle far off).
	float gone = smoothstep(220.0, 440.0, d);
	VERTEX += NORMAL * outline_width * clamp(d / 45.0, 0.6, 3.0) * (1.0 - gone);
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(at * (1.0 + 1.5 * gone / max(d, 1.0)), 1.0);
}

void fragment() {
	if (!IN_SHADOW_PASS && tw_cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, 0.6)) { discard; }
	ALBEDO = outline_color.rgb;
}
