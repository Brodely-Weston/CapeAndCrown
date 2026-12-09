// Cloth that gets out of the way: each vertex is pushed out of up to 8 capsules (limbs, torso, shoulders)
// given in the mesh's own space and updated every frame by CharacterRig.cloth_update. Skirts and coats bulge
// around striding knees and resting hands; hair and kerchiefs slide over shoulders and raised arms.
uniform vec4 cap_a[8];          // xyz = capsule start, w = radius
uniform vec4 cap_b[8];          // xyz = capsule end
uniform int cap_count = 0;

vec3 cloth_push(vec3 v) {
	for (int i = 0; i < 8; i++) {
		if (i >= cap_count) { break; }
		vec3 a = cap_a[i].xyz;
		vec3 ba = cap_b[i].xyz - a;
		float h = clamp(dot(v - a, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
		vec3 c = a + ba * h;
		vec3 d = v - c;
		float dist = length(d);
		float r = cap_a[i].w;
		if (dist < r) {
			v = c + (dist > 1e-4 ? d / dist : vec3(0.0, 0.0, 1.0)) * r;
		}
	}
	return v;
}
