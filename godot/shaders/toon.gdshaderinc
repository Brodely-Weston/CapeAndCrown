// Albedo/normal/emission inputs for Cape & Crown's cel-shaded materials (lighting in toon_light.gdshaderinc).
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_texture = false;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal_map = false;
uniform float normal_strength = 0.7;
uniform bool use_vertex_color = false;
uniform float tint_strength : hint_range(0.0, 1.0) = 0.0;   // multiplies by per-instance colour (MultiMesh)
instance uniform vec4 inst_tint : source_color = vec4(1.0);     // the same for a single mesh (Stage 1.78: houses on foot)
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform bool sky_lit = false;         // window panes: their glow follows the daylight
global uniform float daylight;

#include "res://shaders/cutaway.gdshaderinc"

void fragment() {
	if (!IN_SHADOW_PASS && tw_cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, -0.1)) { discard; }
	vec4 c = albedo;
	if (use_texture) { c *= texture(albedo_texture, UV); }
	if (use_vertex_color) { c *= COLOR; }
#ifdef TW_BUILT
	if (wood) { vec4 w = texture(wood_map, UV); c.rgb = mix(c.rgb, w.rgb, step(0.5, w.a)); }
	if (bottom && fract(UV.y) < 0.0625) { c.rgb = texture(bottom_map, vec2(UV.x, fract(UV.y) * 16.0)).rgb; }
#endif
#ifdef TW_TORN
	if (cloth) {
		// another sailcloth: the canvas takes its colour and weave, anything painted or dyed on it (strong colour) is left alone
		float hi = max(c.r, max(c.g, c.b));
		float dyed = smoothstep(0.55, 0.75, (hi - min(c.r, min(c.g, c.b))) / max(hi, 0.001));
		c.rgb *= mix(texture(cloth_map, UV * 5.0).rgb * 2.0, vec3(1.0), dyed);
	}
	if (bonnet) {
		float up = sail_at.y - 0.20;
		if (up < 0.0) { c.rgb = mix(c.rgb, bonnet_tint.rgb, 0.8) * texture(bonnet_map, UV * 5.0).rgb * 2.0; }
		float lean = sqrt(1.0 + foot.z * foot.z);
		float tall = up * foot.y / lean;                                      // metres from the lacing
		float zig = abs(fract(sail_at.x * lean / 0.45) * 2.0 - 1.0) * 0.22 - 0.11;
		c.rgb *= 1.0 - 0.40 * (1.0 - smoothstep(0.02, 0.05, abs(tall)));
		c.rgb = mix(c.rgb, vec3(0.33, 0.24, 0.14), 1.0 - smoothstep(0.018, 0.040, abs(tall - zig)));
	}
	if (tear > 0.0) {
		float worn = texture(wear_map, UV).r;
		float left = worn > 0.97 ? 1.0 : worn - tear * 0.95;
		if (left < 0.0) { discard; }
		c.rgb *= mix(0.5, 1.0, smoothstep(0.0, 0.05, left)) * mix(1.0, 0.9, tear);
	}
#endif
#ifdef TW_CUTOUT
	if (c.a < 0.5) { discard; }   // flags with a cut shape (Malacca's swallowtail)
#endif
	c.rgb *= mix(vec3(1.0), COLOR.rgb * inst_tint.rgb, tint_strength);
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_map, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
#ifdef TW_SECTION
	if (!FRONT_FACING) { c.rgb *= 0.72; }
#endif
	ALBEDO = c.rgb;
	EMISSION = emission.rgb * (sky_lit ? mix(0.06, 1.0, daylight) : 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

#include "res://shaders/toon_light.gdshaderinc"
