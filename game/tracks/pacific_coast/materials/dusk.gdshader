shader_type sky;
#include "res://shared/shaders/coast_noise.gdshaderinc"
#include "res://tracks/pacific_coast/materials/horizon.gdshaderinc"

uniform float elevation = 0.00349;

void sky() {
	vec3 ray = EYEDIR;
	float h = max(ray.y, 0.0);
	vec3 disc = normalize(vec3(LIGHT0_DIRECTION.x, elevation, LIGHT0_DIRECTION.z));
	float sun = length(ray - disc);
	vec3 horizon = sunset_band(sun);
	vec3 sky_color = mix(horizon, vec3(0.12, 0.235, 0.48), smoothstep(0.0, 0.42, h));
	// Flatten distant cirrus toward the horizon without sampling a singular projection.
	vec2 uv = ray.xz / (h + 0.055);
	float banks = layers(uv * vec2(0.72, 1.8));
	float veil = smoothstep(0.015, 0.12, h) * (1.0 - smoothstep(0.23, 0.52, h));
	float ribbons = layers(uv * vec2(1.2, 5.8) + banks * 0.8);
	float cloud = smoothstep(0.46, 0.78, banks * 0.65 + ribbons * 0.35);
	vec3 underside = mix(vec3(0.24, 0.19, 0.33), vec3(0.98, 0.42, 0.21), exp(-2.0 * sun));
	sky_color = mix(sky_color, underside, veil * cloud * 0.61);
	sky_color += vec3(0.60, 0.28, 0.13) * veil * cloud * smoothstep(0.36, 0.68, ribbons);
	sky_color += vec3(6.0, 3.5, 1.5) * (1.0 - smoothstep(0.011, 0.013, sun));
	COLOR = dusk_grade(sky_color);
}
