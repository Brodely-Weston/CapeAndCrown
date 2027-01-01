shader_type spatial;
// Double-sided so the town cutaway shows the inside of a cut wall as a shaded section, not a hole.
render_mode cull_disabled;

#define TW_SECTION
#include "res://shaders/toon.gdshaderinc"

// Stage 2.84: a hair's breadth thicker, by what it is made of (ToonMaterials.grow_of): two things built in one plane fought for every pixel of it, and flickered.
uniform float grow = 0.0;
void vertex() { VERTEX += NORMAL * grow; }
