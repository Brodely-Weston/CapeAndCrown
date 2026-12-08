// Soft painterly cel lighting shared by all Tidewake materials.
// Wide soft terminator, warm sun, cool ambient (from the environment), gentle rim and optional highlight.
uniform float shade_softness : hint_range(0.0, 1.0) = 0.22;
uniform float rim_amount : hint_range(0.0, 1.0) = 0.12;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.0;
uniform float wrap : hint_range(0.0, 1.0) = 0.15;

void light() {
	float nl = (dot(NORMAL, LIGHT) + wrap) / (1.0 + wrap);
	float lit = smoothstep(-shade_softness * 0.3, shade_softness, nl);
	lit = mix(lit, lit * ATTENUATION, 0.85);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5) * rim_amount * lit;
	vec3 h = normalize(VIEW + LIGHT);
	float sp = smoothstep(0.90, 0.97, dot(NORMAL, h)) * specular_amount * lit;
	SPECULAR_LIGHT += LIGHT_COLOR * (rim + sp) / PI;
}
