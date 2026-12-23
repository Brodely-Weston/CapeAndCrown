// The colours here are reckoned as they are seen on the screen, the same in every renderer; Forward+ wants them in linear light.
vec3 to_light(vec3 c) {
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = clamp(c, vec3(0.0), vec3(1.0));
	c = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#endif
	return c;
}
