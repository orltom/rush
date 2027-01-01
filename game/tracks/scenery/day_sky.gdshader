shader_type sky;
#include "res://shared/shaders/coast_noise.gdshaderinc"

uniform vec3 zenith : source_color = vec3(0.16, 0.36, 0.68);
uniform vec3 horizon : source_color = vec3(0.70, 0.80, 0.90);
uniform vec3 glow : source_color = vec3(1.0, 0.86, 0.66);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_shade : source_color = vec3(0.60, 0.67, 0.78);
// Share of the sky that clouds cover, and how far they are drawn out into streaks.
uniform float cover = 0.45;
uniform float streaks = 1.0;

void sky() {
	vec3 ray = EYEDIR;
	float h = max(ray.y, 0.0);
	float sun = length(ray - LIGHT0_DIRECTION);
	vec3 color = mix(horizon, zenith, smoothstep(0.0, 0.55, pow(h, 0.8)));
	color += glow * (0.34 * exp(-2.6 * sun) + 0.5 * exp(-14.0 * sun));
	// Flatten the clouds towards the horizon without sampling a singular projection.
	vec2 uv = ray.xz / (h + 0.09) * vec2(0.55, 0.55 + 1.1 * streaks);
	float bank = layers(uv + 3.7);
	float fine = layers(uv * 3.1 + bank);
	float body = bank * 0.72 + fine * 0.28;
	float cloud = smoothstep(0.78 - 0.55 * cover, 1.02 - 0.55 * cover, body);
	cloud *= smoothstep(0.02, 0.14, h) * (1.0 - 0.6 * smoothstep(0.5, 0.95, h));
	vec3 lit = mix(cloud_shade, cloud_light, smoothstep(0.30, 0.72, fine + 0.25 * exp(-2.0 * sun)));
	color = mix(color, lit, cloud * 0.86);
	color += vec3(7.0, 6.0, 4.6) * (1.0 - smoothstep(0.012, 0.016, sun)) * (1.0 - 0.8 * cloud);
	COLOR = color;
}
