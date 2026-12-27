// Stage 2.36: grass, flowers and bushes about a town (scripts/greenery.gd). Plain triangles, no pictures and nothing see-through: the colour is the vertex's own, times the
// plant's (COLOR of its instance); the vertex colour's alpha is how much the wind moves it. Toward the end of its range a plant sinks into the ground instead of going out.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

uniform float reach = 60.0;          // metres at which it is gone
uniform float brightness = 0.86;
global uniform vec4 greenery_player; // xyz: the captain, w: 1 if he is about (what he walks through gives way)

varying vec3 tint;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float d = distance(at.xz, CAMERA_POSITION_WORLD.xz);
	float up = 1.0 - smoothstep(reach * 0.72, reach, d);
	vec3 w = at + (VERTEX - at) * up;
	float t = TIME * 1.5;
	vec2 blow = vec2(sin(t + at.x * 0.35 + at.z * 0.2), 0.6 * sin(t * 1.27 + at.z * 0.4)) + 0.4 * vec2(sin(t * 3.1 + w.x * 1.9), cos(t * 2.7 + w.z * 2.1));
	w.xz += blow * 0.045 * COLOR.a;
	vec2 away = w.xz - greenery_player.xz;
	float near = greenery_player.w * (1.0 - smoothstep(0.12, 0.62, length(away))) * (1.0 - step(1.2, abs(at.y - greenery_player.y)));
	w.xz += normalize(away + vec2(1e-4)) * near * 0.22 * COLOR.a;
	w.y -= near * 0.10 * COLOR.a;
	VERTEX = w;
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = tint * brightness;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz * 0.55 + NORMAL * 0.45);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

#include "res://shaders/toon_light.gdshaderinc"
