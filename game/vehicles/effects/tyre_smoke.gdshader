shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shared/shaders/coast_noise.gdshaderinc"

uniform float spread = 1.0;
uniform vec3 tint = vec3(0.76, 0.78, 0.81);
varying vec2 seed;

void vertex() {
	float age = COLOR.r;
	seed = VERTEX.xz;
	VERTEX.y += 0.18 + 0.63 * age;
	vec2 offset = (UV - 0.5) * (0.95 + 1.55 * age * spread);
	VERTEX += mat3(INV_VIEW_MATRIX) * vec3(offset, 0.0);
}

void fragment() {
	float noise = layers(seed + UV * 4.0 + vec2(0.0, COLOR.r));
	float edge = length(UV - 0.5) + (noise - 0.5) * 0.19;
	float fade = 1.0 - COLOR.r;
	ALBEDO = tint;
	ALPHA = COLOR.a * (1.0 - smoothstep(0.03, 0.49, edge)) * fade * fade * (0.3 + noise);
}
