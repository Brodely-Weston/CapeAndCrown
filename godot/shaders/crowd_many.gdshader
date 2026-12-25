// Stage 2.14: the same people as in crowd.gdshader, many drawn at once (scripts/muster.gd): what was his own there comes with each instance here.
// INSTANCE_CUSTOM: x where in the step, y 0 standing .. 1 running (or less than 0: -1 heaving at a gun, -2 now and then shaking his weapon, -3 ducking, -4 seated and pulling at an oar), z how high the legs hang, w his own time, whatever the hour (he shifts his weight as he waits).
// UV.x: limb (0 body, 1 left leg, 2 right leg, 3 left arm, 4 right arm, 5 what is in the right hand); UV.y: the height of its joint.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/screen_colour.gdshaderinc"
#include "res://shaders/person_light.gdshaderinc"

void vertex() {
	float stride = INSTANCE_CUSTOM.x;
	float swing = max(INSTANCE_CUSTOM.y, 0.0);
	int act = INSTANCE_CUSTOM.y < -0.5 ? int(0.5 - INSTANCE_CUSTOM.y) : 0;
	float now = TIME + INSTANCE_CUSTOM.w;
	float beat = fract(now * 0.083);
	float spell = smoothstep(0.0, 0.03, beat) * (1.0 - smoothstep(0.17, 0.21, beat));          // (two seconds or so in every twelve)
	float pull = 0.5 + 0.5 * sin(TIME * 5.2);
	float hip = INSTANCE_CUSTOM.z;
	int limb = int(UV.x + 0.5);
	float open = sin(stride) * swing * 0.6;
	if (act == 4) {                                    // forward to the catch, back on the pull: his back, and his arms with it (as crew.gd poses the whole men)
		float lean = 0.25 * sin(stride);
		float high = max(0.0, VERTEX.y - hip * 0.62);
		float reach = limb >= 3 ? clamp(length(VERTEX.yz - vec2(UV.y, 0.0)) * 1.8, 0.0, 1.0) : 0.0;
		VERTEX.z -= high * sin(lean) + reach * 0.14 * sin(stride);
		VERTEX.y += reach * 0.07 * cos(stride) - high * (1.0 - cos(lean));
	}
	VERTEX.y -= hip * (1.0 - cos(open));
	if (act > 0 && act < 4 && limb >= 3) {
		float s = act == 1 ? 1.15 + 0.25 * pull : (act == 2 ? (limb == 3 ? 0.0 : spell * (2.2 + 0.25 * sin(now * 9.0))) : spell * 1.5);
		if (limb == 5) {
			vec2 hand = UV2 - vec2(UV.y, 0.0);
			vec2 to = vec2(hand.x * cos(s) - hand.y * sin(s), hand.x * sin(s) + hand.y * cos(s));
			VERTEX.y += to.x - hand.x;
			VERTEX.z += to.y - hand.y;
		} else {
			float y = VERTEX.y - UV.y;
			float z = VERTEX.z;
			VERTEX.y = UV.y + y * cos(s) - z * sin(s);
			VERTEX.z = y * sin(s) + z * cos(s);
		}
	}
	if (act == 3) {                                    // knees bent, head down
		float low = 0.34 * spell;
		VERTEX.z -= limb == 1 || limb == 2 ? 0.28 * spell * sin(clamp(VERTEX.y / hip, 0.0, 1.0) * PI) : 0.18 * spell * clamp((VERTEX.y - hip) * 1.4, 0.0, 1.0);
		VERTEX.y -= low * clamp(VERTEX.y / hip, 0.0, 1.0);
	}
	if (limb > 0 && limb < 5) {
		bool leg = limb < 3;
		float joint = UV.y - hip * (1.0 - cos(open));
		float s = sin(stride) * (limb == 1 || limb == 4 ? 1.0 : -1.0) * swing * (leg ? 0.6 : 0.45);
		float y = VERTEX.y - joint;
		VERTEX.y = joint + y * cos(s) - VERTEX.z * sin(s);
		VERTEX.z = y * sin(s) + VERTEX.z * cos(s);
		if (leg) VERTEX.y += 0.09 * swing * max(0.0, cos(stride) * (limb == 1 ? 1.0 : -1.0)) * clamp(-y / hip, 0.0, 1.0);
	}
	float up = max(0.0, VERTEX.y - hip * 0.5);          // (from the ankles up)
	float t = now;
	if (act == 1) VERTEX.z -= up * (0.22 + 0.12 * pull);
	if (act != 4) VERTEX.x += up * 0.022 * sin(t * 0.9) * (1.0 - swing);
	if (act != 4) VERTEX.z += up * (0.014 * sin(t * 1.3 + 1.0) * (1.0 - swing) - 0.10 * swing);
}

void fragment() {
	tone_skin = 0.4;
	sunlit = 1.0;
	ALBEDO = to_light(COLOR.rgb);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
