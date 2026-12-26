// Textured terrain: grass / dry grass / dirt / sand / rock / snow blended by height, slope and noise.
// Rock uses triplanar mapping on steep faces. Lighting: shared soft cel shading.
shader_type spatial;
render_mode cull_back;

#include "res://shaders/terrain.gdshaderinc"
