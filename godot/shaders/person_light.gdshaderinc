// How people are lit (Stage 1.91): two tones with a narrow edge between them, the shaded one tinted (warm on skin, cool on cloth) rather than grey, and a
// thin bright rim on the side toward the light.
varying float tone_skin;
varying float sunlit;                       // 0 where a shadow is drawn in
uniform float cel_edge = 0.045;
uniform vec3 skin_shade = vec3(0.50, 0.255, 0.265);
uniform vec3 cloth_shade = vec3(0.20, 0.17, 0.27);

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-cel_edge, cel_edge, ndl - 0.06);
	float shadow_w = LIGHT_IS_DIRECTIONAL ? 0.9 * smoothstep(0.05, 0.30, ndl) : 1.0;
	lit *= mix(1.0, smoothstep(0.35, 0.65, ATTENUATION), shadow_w);
	lit *= sunlit;
	vec3 shade = mix(cloth_shade, skin_shade, tone_skin) * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(shade, vec3(1.0), lit) / PI;
	float rim = smoothstep(0.70, 0.78, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)) * 0.13 * lit * (1.0 - tone_skin);
	SPECULAR_LIGHT += LIGHT_COLOR * rim / PI;
}
