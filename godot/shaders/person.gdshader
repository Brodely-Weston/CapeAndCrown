// A person's skin, hair and clothes: one material for all of them (scripts/character_rig.gd), the colours in a palette.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 pal[44];
varying flat int row;
varying vec3 on;
varying vec3 op;

#include "res://shaders/person.gdshaderinc"
#include "res://shaders/screen_colour.gdshaderinc"
#include "res://shaders/toon_light.gdshaderinc"

void vertex() {
	row = int(UV.y + 0.5);
	VERTEX = under_clothes(VERTEX, NORMAL, UV, UV2);
	on = NORMAL;
	op = VERTEX;
}

void fragment() {
	vec3 c = pal[row].rgb;
	// shade in folds and hollows, warm rather than grey
	c *= mix(row < 4 ? vec3(0.80, 0.62, 0.60) : vec3(0.62, 0.55, 0.62), vec3(1.0), smoothstep(0.25, 1.0, UV.x));
	if (row == 36) {                                             // the light lying across the hair
		float b = 1.0 - smoothstep(0.02, 0.10, abs(on.y - 0.60));
		c = mix(c, min(c * 1.5 + 0.05, vec3(1.0)), b * 0.38 * smoothstep(0.7, 0.95, UV.x));
	}
	ALBEDO = to_light(c);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
