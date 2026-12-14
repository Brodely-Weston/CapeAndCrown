// Waving cloth for flags and pennants (plane extends along +X from the pole; UV.x = 0 at the pole).
shader_type spatial;
render_mode cull_disabled;

uniform float wave_speed = 7.0;
uniform float wave_amount = 0.28;
uniform float phase = 0.0;

#define TW_CUTOUT
#include "res://shaders/toon.gdshaderinc"

void vertex() {
	float k = UV.x;
	VERTEX.z += sin(TIME * wave_speed - k * 9.0 + phase) * wave_amount * k;
	VERTEX.y += sin(TIME * wave_speed * 0.7 - k * 5.0 + phase) * wave_amount * 0.25 * k;
}
