shader_type spatial;
#include "res://shared/shaders/coast_noise.gdshaderinc"

// Walls of snow the plough has left beside the road, with layers in them and wind-blown tops.
uniform sampler2DArray sheet_color : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray sheet_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 haze_tint = vec3(0.6);
uniform float storm = 0.0;
uniform float clock = 0.0;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 top = texture(sheet_color, vec3(point.xz / 4.0, 9.0)).rgb;
	// Across the cut face run the layers of every snowfall of the winter.
	float bed = layers(vec2(point.y * 3.4, (point.x + point.z) * 0.05));
	float grit = layers(point.xz * 2.2 + point.y * 3.0);
	vec3 cut = mix(vec3(0.60, 0.67, 0.77), vec3(0.84, 0.88, 0.93), bed) * (0.84 + 0.22 * grit);
	vec3 color = mix(cut, vec3(0.74, 0.79, 0.87) * (0.45 + 0.70 * top), smoothstep(0.35, 0.8, n.y));
	// Salt and dirt from the road at the foot.
	color *= mix(0.66, 1.0, smoothstep(0.0, 0.5, UV.y + 0.25 * grit));
	// Powder runs over the top.
	float blow = layers(vec2(point.x + point.z, point.x - point.z) * 0.22 + vec2(clock * 2.6, clock * 0.7));
	color += vec3(0.10) * storm * smoothstep(0.55, 0.8, blow) * smoothstep(0.5, 1.0, UV.y);
	float d = length(VERTEX);
	color = mix(color, haze_tint, 0.75 * smoothstep(90.0, 600.0, d));
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	ROUGHNESS = 0.75;
	SPECULAR = 0.2;
	EMISSION = color * 0.05;
}
