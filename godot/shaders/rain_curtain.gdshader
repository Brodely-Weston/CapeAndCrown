// Grey veil of rain hanging under a storm cloud, seen from afar. Drawn on an open cylinder.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform float amount : hint_range(0.0, 1.0) = 0.5;
uniform vec4 tint : source_color = vec4(0.45, 0.48, 0.52, 1.0);
uniform float time = 0.0;
global uniform float daylight;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	// vertical streaks that slide downward, thinning toward the top and fading at the sea surface
	float col = floor(UV.x * 260.0);
	float streak = 0.55 + 0.45 * hash(vec2(col, 1.0));
	float slide = fract(UV.y * 3.0 + time * (0.6 + hash(vec2(col, 7.0)) * 0.5));
	streak *= 0.75 + 0.25 * smoothstep(0.0, 0.6, slide);
	float v = UV.y;                         // 0 = top (cloud base), 1 = sea level
	float fade = smoothstep(0.0, 0.25, v) * (1.0 - smoothstep(0.92, 1.0, v));
	// soft, ragged edges round the circumference
	float ragged = 0.6 + 0.4 * sin(UV.x * 37.0 + time * 0.1) * sin(UV.x * 13.0 + 1.7);
	ALBEDO = tint.rgb * mix(0.12, 1.0, daylight);
	// fade where the cylinder turns edge-on, so its outline is soft rather than a hard vertical line
	float facing = smoothstep(0.0, 0.55, abs(dot(NORMAL, VIEW)));
	ALPHA = clamp(amount * 0.5 * streak * fade * ragged * facing, 0.0, 0.8);
}
