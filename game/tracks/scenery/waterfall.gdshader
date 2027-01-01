shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shared/shaders/twilight.gdshaderinc"
#include "res://shared/shaders/coast_noise.gdshaderinc"

// Falling water and its spray. UV is the place on the sheet in metres, from the edge down.
// UV2.x is 0 for the sheet and 1 for a cloud of spray, UV2.y a number of its own.
uniform float height = 18.0;

void vertex() {
	if (UV2.x > 0.5) {
		float breathe = 1.0 + 0.18 * sin(TIME * 1.7 + UV2.y * 9.0);
		VERTEX += mat3(INV_VIEW_MATRIX) * vec3((UV - 0.5) * vec2(7.0, 5.0) * breathe, 0.0);
		VERTEX.y += 0.4 * sin(TIME * 0.9 + UV2.y * 5.0);
	}
}

void fragment() {
	vec3 light = vec3(0.74, 0.83, 0.90) * sky_fade();
	if (UV2.x > 0.5) {
		float edge = length(UV - 0.5) * 2.0;
		float puff = layers(UV * 3.0 + vec2(UV2.y * 7.0, -TIME * 0.35));
		ALPHA = (1.0 - smoothstep(0.25, 1.0, edge)) * puff * 0.75;
	} else {
		// Strands run faster the further they have fallen.
		float fall = pow(UV.y / height, 0.72) * height;
		float strands = layers(vec2(UV.x * 2.6 + 0.3 * sin(UV.y * 0.4), fall * 0.32 - TIME * 3.4));
		float fine = layers(vec2(UV.x * 9.0, fall * 0.9 - TIME * 7.0));
		float body = 0.62 * strands + 0.38 * fine;
		// The sheet tears towards its foot and at its sides.
		float torn = mix(0.24, 0.47, UV.y / height);
		float sides = smoothstep(0.0, 1.6, UV2.y);
		ALPHA = smoothstep(torn, torn + 0.24, body) * 0.86 * sides;
		light *= 0.78 + 0.62 * body;
	}
	ALBEDO = OUTPUT_IS_SRGB ? light : pow(light, vec3(2.2));
	EMISSION = ALBEDO * 0.22;
	ROUGHNESS = 0.35;
	SPECULAR = 0.4;
}
