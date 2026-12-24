// Townsfolk seen from some way off (Stage 1.78): a whole person as one mesh with the colours in its vertices, drawn in
// one go instead of some forty; the legs and arms still swing, here in the vertex shader.
// UV.x: limb (0 body, 1 left leg, 2 right leg, 3 left arm, 4 right arm); UV.y: the height of its joint.
shader_type spatial;
render_mode cull_disabled;

instance uniform float stride = 0.0;      // where in the step
instance uniform float swing = 0.0;       // 0 standing .. 1 walking

instance uniform float hip = 0.85;        // how high the legs hang

#include "res://shaders/screen_colour.gdshaderinc"
#include "res://shaders/person_light.gdshaderinc"

void vertex() {
	int limb = int(UV.x + 0.5);
	float open = sin(stride) * swing * 0.5;
	VERTEX.y -= hip * (1.0 - cos(open));          // (Stage 1.92: legs apart, he is lower: the feet stay on the ground)
	if (limb > 0) {
		bool leg = limb < 3;
		float joint = UV.y - hip * (1.0 - cos(open));
		float s = sin(stride) * (limb == 1 || limb == 4 ? 1.0 : -1.0) * swing * (leg ? 0.5 : 0.35);
		float y = VERTEX.y - joint;
		VERTEX.y = joint + y * cos(s) - VERTEX.z * sin(s);
		VERTEX.z = y * sin(s) + VERTEX.z * cos(s);
		if (leg) VERTEX.y += 0.07 * swing * max(0.0, cos(stride) * (limb == 1 ? 1.0 : -1.0)) * clamp(-y / hip, 0.0, 1.0);      // the one swung forward is lifted
	}
}

void fragment() {
	tone_skin = 0.4;
	sunlit = 1.0;
	ALBEDO = to_light(COLOR.rgb);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
