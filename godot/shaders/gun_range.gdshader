// The picture on the water of what a battery can reach (scripts/battle_view.gd, Stage 1.93): green where a ball is likely to strike, through yellow to red where it hardly
// ever will. UV.x: how far out (0 the ship's side .. 1 the end of the longest gun's range); UV.y: across the arc, -1 .. 1.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D chart : filter_linear, repeat_disable;   // Stage 2.23: r = the chance there, g = the share of her guns that bear (x: outward, y: across)
uniform float ends[24];             // where each set's own arc ends, -1 .. 1
uniform int ends_n = 0;
uniform float rings = 4.0;          // lines across it, so many to the whole reach
uniform float aim = 0.0;            // where in the arc he is looking, -1 .. 1
uniform float ready = 1.0;          // how much of the battery is loaded
uniform float strength = 1.0;

void fragment() {
	vec2 at = texture(chart, vec2(UV.x, UV.y * 0.5 + 0.5)).rg;
	float c = at.r;
	vec3 col = c > 0.45 ? mix(vec3(0.95, 0.80, 0.15), vec3(0.20, 0.85, 0.30), clamp((c - 0.45) / 0.25, 0.0, 1.0)) : mix(vec3(0.90, 0.15, 0.10), vec3(0.95, 0.80, 0.15), clamp((c - 0.12) / 0.33, 0.0, 1.0));
	float a = c <= 0.001 ? 0.0 : mix(0.10, 0.30, at.g);
	for (int k = 0; k < ends_n; k++) {
		float e = 1.0 - smoothstep(0.0, 0.007, abs(UV.y - ends[k]));
		a = max(a, e * 0.45);
	}
	float w = max(fwidth(UV.x) * 1.4, 0.002);
	float ring = 1.0 - smoothstep(0.0, w, abs(fract(UV.x * rings + 0.5) - 0.5) / rings);
	a = max(a, ring * 0.55 * step(0.02, UV.x));
	float edge = 1.0 - smoothstep(0.0, 0.012, 1.0 - abs(UV.y));
	a = max(a, edge * 0.6);
	float end = 1.0 - smoothstep(0.0, w * 1.6, 1.0 - UV.x);
	a = max(a, end * 0.85);
	float line = 1.0 - smoothstep(0.004, 0.011, abs(UV.y - aim));
	line *= step(0.5, fract(UV.x * rings * 5.0));
	a = max(a, line * 0.5);
	ALBEDO = mix(col, vec3(1.0, 0.98, 0.9), max(line, max(end, ring) * 0.5) * 0.8);
	ALPHA = a * strength * mix(0.45, 1.0, ready);
}
