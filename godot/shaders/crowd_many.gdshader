// Stage 2.14: the same people as in crowd.gdshader, many drawn at once (scripts/muster.gd): what was his own there comes with each instance here.
// INSTANCE_CUSTOM: x where in the step, y 0 standing .. 1 running, z how high the legs hang, w his own time, whatever the hour (he shifts his weight as he waits).
// UV.x: limb (0 body, 1 left leg, 2 right leg, 3 left arm, 4 right arm); UV.y: the height of its joint.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/screen_colour.gdshaderinc"
#include "res://shaders/person_light.gdshaderinc"

void vertex() {
	float stride = INSTANCE_CUSTOM.x;
	float swing = INSTANCE_CUSTOM.y;
	float hip = INSTANCE_CUSTOM.z;
	int limb = int(UV.x + 0.5);
	float open = sin(stride) * swing * 0.6;
	VERTEX.y -= hip * (1.0 - cos(open));
	if (limb > 0) {
		bool leg = limb < 3;
		float joint = UV.y - hip * (1.0 - cos(open));
		float s = sin(stride) * (limb == 1 || limb == 4 ? 1.0 : -1.0) * swing * (leg ? 0.6 : 0.45);
		float y = VERTEX.y - joint;
		VERTEX.y = joint + y * cos(s) - VERTEX.z * sin(s);
		VERTEX.z = y * sin(s) + VERTEX.z * cos(s);
		if (leg) VERTEX.y += 0.09 * swing * max(0.0, cos(stride) * (limb == 1 ? 1.0 : -1.0)) * clamp(-y / hip, 0.0, 1.0);
	}
	float up = max(0.0, VERTEX.y - hip * 0.5);          // (from the ankles up)
	float t = TIME + INSTANCE_CUSTOM.w;
	VERTEX.x += up * 0.022 * sin(t * 0.9) * (1.0 - swing);
	VERTEX.z += up * (0.014 * sin(t * 1.3 + 1.0) * (1.0 - swing) - 0.10 * swing);
}

void fragment() {
	tone_skin = 0.4;
	sunlit = 1.0;
	ALBEDO = to_light(COLOR.rgb);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
