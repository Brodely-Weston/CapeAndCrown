// People (Stage 1.83): colours and layers. UV: x how shut in the point is (1 open .. 0), y its row in the palette, four rows
// to a layer of clothing: 0 the skin, 1 shirt, 2 legs, 3 feet, 4 body, 5 waist, 6 over all, 7 neck, 8 head; 9 the hair, 10 the
// beard. UV2: where on the body it lies (0..1 the height, 2.. down the arm), and how far from the middle in front.
// Whatever is worn over a point (cover[layer] = down the arm to, from height, to height, open in front by) draws it in a little,
// so that no shirt pokes through the coat over it.
uniform vec4 cover[9];

vec3 under_clothes(vec3 v, vec3 n, vec2 uv, vec2 at) {
	int layer = int(uv.y + 0.5) / 4;
	if (layer > 7) { return v; }
	float in_ = 0.0;
	for (int i = layer + 1; i < 8; i++) {
		vec4 c = cover[i];
		bool hid = at.x > 1.9 ? at.x - 2.0 < c.x : (at.x > c.y && at.x < c.z);
		if (hid && at.y >= c.w) { in_ = i == 6 && at.x > 1.9 && layer > 0 ? 0.030 : in_ > 0.0 && layer == 0 && at.x < 1.0 ? 0.040 : max(in_, layer == 2 && i == 3 ? 0.022 : layer == 2 && i == 4 && at.x > 0.50 ? 0.046 : layer == 2 || (layer == 1 && i == 2) ? 0.030 : (layer == 0 ? 0.016 : layer == 3 ? 0.003 : 0.020)); }
	}
	if (layer == 0 && in_ > 0.0 && at.x < 0.54) { in_ = max(in_, 0.066 * smoothstep(0.27, 0.40, at.x)); }      // thighs well in, for sitting down in a skirt
	return v - n * in_;
}
