// Albedo/normal/emission inputs for Tidewake's cel-shaded materials (lighting in toon_light.gdshaderinc).
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_texture = false;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal_map = false;
uniform float normal_strength = 0.7;
uniform bool use_vertex_color = false;
uniform float tint_strength : hint_range(0.0, 1.0) = 0.0;   // multiplies by per-instance colour (MultiMesh)
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	vec4 c = albedo;
	if (use_texture) { c *= texture(albedo_texture, UV); }
	if (use_vertex_color) { c *= COLOR; }
	c.rgb *= mix(vec3(1.0), COLOR.rgb, tint_strength);
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_map, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	ALBEDO = c.rgb;
	EMISSION = emission.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

#include "res://shaders/toon_light.gdshaderinc"
