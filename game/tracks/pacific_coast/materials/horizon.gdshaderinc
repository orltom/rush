#include "res://shared/shaders/twilight.gdshaderinc"

// Shared linear radiance at the sea plane's far edge, outside the solar disc.
vec3 sunset_band(float separation) {
	float glow = exp(-2.8 * separation);
	vec3 base = mix(vec3(0.44, 0.34, 0.48), vec3(1.0, 0.38, 0.14), glow);
	return base + vec3(1.0, 0.4, 0.1) * (glow * glow + 0.32 * exp(-15.0 * separation));
}

vec3 dusk_grade(vec3 light) {
	return mix(light, sqrt(light), 0.45) * sky_fade();
}
