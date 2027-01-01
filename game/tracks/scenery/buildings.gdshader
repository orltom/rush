shader_type spatial;
render_mode cull_disabled;
#include "res://shared/shaders/coast_noise.gdshaderinc"
#include "res://shared/shaders/twilight.gdshaderinc"

// Bridges and strings of lamps. COLOR is the paint, UV the place on the surface in metres
// and UV2.x the kind of surface: 0 plain, 1 light. Houses use town.gdshader.

void fragment() {
	vec3 color = COLOR.rgb;
	float kind = UV2.x;
	vec3 light = vec3(0.0);
	float dirt = layers(UV * vec2(0.7, 0.35));
	if (kind > 0.5) {
		light = color * mix(1.4, 3.6, dusk);
	} else {
		color *= 0.82 + 0.3 * dirt;
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(color, vec3(0.0)), vec3(2.2));
	EMISSION = light;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
