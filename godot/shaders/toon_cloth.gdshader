// Toon material for garments and hair that are pushed out of the way of the body (see cloth_push.gdshaderinc).
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/cloth_push.gdshaderinc"

void vertex() {
	VERTEX = cloth_push(VERTEX);
}

#define TW_SECTION
#include "res://shaders/toon.gdshaderinc"
