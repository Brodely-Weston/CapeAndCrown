// People (Stage 1.83): colours and layers. UV: x how shut in the point is (1 open .. 0), y its row in the palette, four rows
// to a layer of clothing: 0 the skin, 1 shirt, 2 legs, 3 feet, 4 body, 5 waist, 6 over all, 7 neck, 8 head; 9 the hair, 10 the
// beard. UV2: where on the body it lies (0..1 the height, 2.. down the arm), and how far from the middle in front.
// Whatever is worn over a point (cover[layer] = down the arm to, from height, to height, open in front by) draws it in a little,
// so that no shirt pokes through the coat over it. (Stage 2.68: as far as each pair of them was found to need; cover[0].x: how much more at the hem, for a wide skirt under a narrower robe.)
uniform vec4 cover[9];

// Stage 2.43: so far inside a sleeve or an armpit that nobody can see it.
bool buried(vec2 at) {
	float sleeve = max(cover[4].x, cover[6].x > 5.0 ? 0.0 : cover[6].x);
	return sleeve > 0.3 && ((at.x > 1.9 && at.x - 2.0 < sleeve - 0.14) || (at.x > 0.62 && at.x < 0.80 && at.y > 0.085 && at.y < 0.99));
}

vec3 under_clothes(vec3 v, vec3 n, vec2 uv, vec2 at) {
	int layer = int(uv.y + 0.5) / 4;
	if (layer > 7) { return v; }
	float in_ = 0.0;
	for (int i = layer + 1; i < 8; i++) {
		vec4 c = cover[i];
		bool cloak = c.x > 5.0;          // Stage 2.43: a cloak (character_rig.gd: _dress) hides the arms only while they hang: under it a sleeve is drawn in but little, and a bare arm not at all
		if (cloak) { c.x -= 10.0; }
		if (cloak && at.x > 1.9) { if (layer > 0 && at.x - 2.0 < c.x) { in_ = max(in_, 0.006); } continue; }
		bool hid = at.x > 1.9 ? at.x - 2.0 < c.x : (at.x > c.y && at.x < c.z);
		if (hid && at.y >= c.w) { in_ = i == 6 && at.x > 1.9 && layer > 0 ? 0.034 : in_ > 0.0 && layer == 0 && at.x < 1.0 ? 0.040 : max(in_, layer == 2 && i == 3 ? 0.022 : layer == 2 && i == 4 && at.x > 0.50 ? 0.046
			: layer == 2 && (i == 4 || i == 6) ? 0.052 + cover[0].x * smoothstep(0.50, 0.15, at.x) : layer == 2 || (layer == 1 && i == 2) ? 0.030 : (layer == 0 ? 0.016 : layer == 3 ? 0.003 : at.x > 1.9 ? 0.024 : mix(0.032, 0.006, smoothstep(0.785, 0.815, at.x)))); }
	}
	if (layer == 0 && in_ > 0.0 && at.x < 0.54) { in_ = max(in_, 0.066 * smoothstep(0.27, 0.40, at.x)); }      // thighs well in, for sitting down in a skirt
	return v - n * in_;
}
