// Stage 2.12: a ship's hull, with the planks of another wood and another bottom laid over her own (scripts/shipwright.gd).
shader_type spatial;

// her sheet of planks again in the other wood, strip for strip; transparent where her own is to be kept (paint, tar, iron)
uniform bool wood = false;
uniform sampler2D wood_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// the first two of the sheet's 32 strips: her bottom
uniform bool bottom = false;
uniform sampler2D bottom_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#define TW_BUILT
#include "res://shaders/toon.gdshaderinc"
