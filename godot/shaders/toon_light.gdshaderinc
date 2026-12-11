// Soft painterly cel lighting shared by all Cape & Crown materials.
// Wide soft terminator, warm sun, cool ambient (from the environment), gentle rim and optional highlight.
uniform float shade_softness : hint_range(0.0, 1.0) = 0.22;
uniform float rim_amount : hint_range(0.0, 1.0) = 0.12;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.0;
uniform float wrap : hint_range(0.0, 1.0) = 0.15;

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float nl = (ndl + wrap) / (1.0 + wrap);
	float lit = smoothstep(-shade_softness * 0.3, shade_softness, nl);
	// Sun shadows fade out on faces turned edge-on to the sun: there the shadow map can't resolve the
	// surface against itself and would show blocky "acne" that crawls as the camera moves.
	float shadow_w = LIGHT_IS_DIRECTIONAL ? 0.85 * smoothstep(0.03, 0.3, ndl) : 1.0;
	lit = mix(lit, lit * ATTENUATION, shadow_w);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5) * rim_amount * lit;
	vec3 h = normalize(VIEW + LIGHT);
	float sp = smoothstep(0.90, 0.97, dot(NORMAL, h)) * specular_amount * lit;
	SPECULAR_LIGHT += LIGHT_COLOR * (rim + sp) / PI;
}
