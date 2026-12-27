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
		vec4 at = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0) + vec4(VERTEX.xy * k, 0.0, 0.0);
		POSITION = PROJECTION_MATRIX * at;
		// (Stage 2.41: a little nearer than it is, or the waves cut the puffs and patches off with a sharp edge that dances)
		vec4 near = PROJECTION_MATRIX * vec4(at.xyz * (1.0 - min(0.5, (0.6 + k * 0.5) / max(1.0, length(at.xyz)))), 1.0);
		POSITION.z = near.z / near.w * POSITION.w;
	} else {
		vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		POSITION = PROJECTION_MATRIX * at;
		vec4 near = PROJECTION_MATRIX * vec4(at.xyz * (1.0 - min(0.5, 1.2 / max(1.0, length(at.xyz)))), 1.0);
		POSITION.z = near.z / near.w * POSITION.w;
	}
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float disc = smoothstep(1.0, 0.25, r);
	float ring = smoothstep(1.0, 0.8, r) * smoothstep(0.35, 0.75, r);
	ALBEDO = vec3(0.95, 0.98, 1.0) * light_level * 0.85;
	ALPHA = mix(disc, ring, how.y) * how.x;
}
