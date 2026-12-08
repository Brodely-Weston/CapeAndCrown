// Town cutaway: anything in a cone between the camera and the captain (above his ankles) is not drawn,
// so walls never hide him indoors. Off when cutaway_radius is 0 (always, at sea).
global uniform vec3 cutaway_center;
global uniform vec3 cutaway_camera;
global uniform float cutaway_radius;
uniform bool no_cutaway = false;      // characters are never cut

// depth: how far past the captain's chest the cut reaches (outlines reach a little further than surfaces,
// so the ink line on the inside face of a cut wall never shows through the hole)
bool tw_cut_away(vec3 wp, float depth) {
	if (cutaway_radius <= 0.0 || no_cutaway) { return false; }
	vec3 to_c = cutaway_center - cutaway_camera;
	float dc = length(to_c);
	vec3 dir = to_c / max(dc, 0.001);
	vec3 rel = wp - cutaway_camera;
	float along = dot(rel, dir);
	float perp = length(rel - dir * along);
	return along > 0.0 && along < dc + depth && wp.y > cutaway_center.y - 1.15 && perp < cutaway_radius * (0.3 + 0.7 * along / dc);
}
