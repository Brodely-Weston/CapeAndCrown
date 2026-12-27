// Stage 2.39: a puff of spray, or (flat) a patch of foam: one soft disc of a MultiMesh (scripts/wildlife.gd). INSTANCE_CUSTOM.x: how solid, .y: a ring rather than a disc.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform bool flat_ = false;
uniform float light_level = 1.0;
varying vec2 how;
void vertex() {
	how = INSTANCE_CUSTOM.xy;
	if (!flat_) {
		float k = length(MODEL_MATRIX[0].xyz);
		POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0) + vec4(VERTEX.xy * k, 0.0, 0.0));
	}
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float disc = smoothstep(1.0, 0.25, r);
	float ring = smoothstep(1.0, 0.8, r) * smoothstep(0.35, 0.75, r);
	ALBEDO = vec3(0.95, 0.98, 1.0) * light_level;
	ALPHA = mix(disc, ring, how.y) * how.x;
}
