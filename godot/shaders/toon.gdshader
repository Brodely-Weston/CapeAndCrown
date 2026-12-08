shader_type spatial;
// Double-sided so the town cutaway shows the inside of a cut wall as a shaded section, not a hole.
render_mode cull_disabled;

#define TW_SECTION
#include "res://shaders/toon.gdshaderinc"
