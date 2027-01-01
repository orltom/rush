shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://shared/shaders/coast_noise.gdshaderinc"
#include "res://tracks/pacific_coast/materials/horizon.gdshaderinc"

uniform vec3 sun_direction;
uniform float wave_time = 0.0;
varying vec3 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 view_ray = point - CAMERA_POSITION_WORLD;
	float distance_m = length(view_ray);
	vec2 p = point.xz;
	float t = wave_time;
	// Broad swells travel obliquely towards the cliffs. Filter ripples near the horizon.
	float drift = layers(p * 0.065 + vec2(-0.05, 0.03) * t);
	float swell = sin(dot(p, vec2(0.49, 0.23)) - t * 0.93 + drift * 4.0);
	float cross_sea = sin(dot(p, vec2(-0.16, 0.69)) - t * 0.66 + drift * 3.0);
	float detail = 1.0 - smoothstep(45.0, 240.0, distance_m);
	float ripples = layers(p * vec2(0.37, 1.12) - vec2(0.18, 0.29) * t) - 0.5;
	float fine = coast_noise(p * vec2(1.0, 3.4) - t * vec2(0.31,0.62)) - 0.5;
	float slope = (0.11 * swell + 0.06 * cross_sea + 0.58 * ripples + 0.19 * fine) * detail;
	vec3 trough = vec3(0.006, 0.023, 0.049);
	vec3 crest = vec3(0.034, 0.090, 0.147);
	vec3 water = mix(trough, crest, smoothstep(0.09, 0.96, drift + slope));
	water = mix(water, vec3(0.095, 0.126, 0.215), smoothstep(70.0, 620.0, distance_m));
	float separation = length(normalize(view_ray.xz) - normalize(sun_direction.xz));
	float sparkle = smoothstep(0.08, 0.43, slope + 0.36 * ripples + 0.33 * fine);
	water *= mix(vec3(1.0), vec3(0.46, 0.54, 0.75), dusk);
	water += sun_glint() * vec3(1.0, 0.48, 0.20) * exp(-17.0 * separation) * (0.12 + 3.6 * sparkle * (1.0 - smoothstep(110.0, 360.0, distance_m)));
	// Fade high-frequency highlights before the sea meets the sky.
	vec3 haze = dusk_grade(sunset_band(separation));
	water = mix(water, OUTPUT_IS_SRGB ? pow(haze, vec3(2.2)) : haze, smoothstep(240.0, 1530.0, distance_m));
	ALBEDO = OUTPUT_IS_SRGB ? pow(water, vec3(0.4545)) : water;
}
