shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
#include "res://shared/shaders/coast_noise.gdshaderinc"

// The first instant of a hit: ragged light that shoots out in uneven rays.
uniform float age = 0.0;
uniform float seed = 0.0;
uniform float force = 0.5;

void vertex() {
	vec3 right = normalize((inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[0].xyz, 0.0)).xyz);
	vec3 up = normalize((inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[1].xyz, 0.0)).xyz);
	float width = (0.7 + 3.4 * force) * (0.7 + 4.0 * age);
	VERTEX = (right * (UV.x - 0.5) + up * (UV.y - 0.5)) * width;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float away = length(p);
	vec2 way = p / max(away, 0.001);
	float rays = coast_noise(way * 3.1 + seed * 5.0) * coast_noise(way * 8.3 - seed * 3.0);
	float reach = 0.16 + 1.25 * rays;
	float light = pow(clamp(1.0 - away / reach, 0.0, 1.0), 1.6) + 0.55 * exp(-away * away * 42.0);
	light *= 1.0 - smoothstep(0.02, 0.13, age);
	ALBEDO = mix(vec3(1.0, 0.50, 0.14), vec3(1.0, 0.95, 0.85), smoothstep(0.25, 0.9, light));
	ALPHA = clamp(light, 0.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, away));
}
