// Stage 2.76: where a raindrop strikes: a ring that runs out over what it fell on, and a little crown of water thrown up from the middle of it (scripts/rain_splash.gd).
// COLOR.r of the mesh: 0 the ring (flat), 1 the crown (upright). INSTANCE_CUSTOM: when it fell, how long it is to be seen, how large it is, and any number.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float now = 0.0;
uniform float day = 1.0;
varying float age;
varying float up;

void vertex() {
	age = (now - INSTANCE_CUSTOM.x) / max(INSTANCE_CUSTOM.y, 0.01);
	up = COLOR.r;
	if (age < 0.0 || age > 1.0) VERTEX = vec3(0.0, -9999.0, 0.0);
	else {
		float s = INSTANCE_CUSTOM.z;
		VERTEX.xz *= s * mix(mix(0.35, 1.0, sqrt(age)), 0.55, up);
		VERTEX.y *= s * sin(min(1.0, age * 1.25) * PI) * 0.9;
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a;
	if (up < 0.5) {
		float d = length(p);
		a = smoothstep(0.62, 0.80, d) * (1.0 - smoothstep(0.84, 1.0, d)) * (1.0 - age) * 0.85;
	} else {
		float x = p.x, y = 1.0 - UV.y;                       // three drops on their threads
		float t = 0.0;
		for (int i = -1; i < 2; i++) {
			float c = float(i) * (0.16 + 0.45 * y), h = i == 0 ? 1.0 : 0.68;
			t = max(t, (1.0 - smoothstep(0.03, 0.13, abs(x - c))) * step(y, h));
		}
		a = t * (1.0 - age * age) * 0.95;
	}
	ALBEDO = vec3(0.93, 0.97, 1.0) * mix(0.30, 1.0, day);
	ALPHA = a;
}
