shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
#include "res://shared/shaders/coast_noise.gdshaderinc"

// A burning jet, not a cone: a soft hull that frays into tongues around a hot core.
// Position along the jet is VERTEX.z from 0 at the pipe to 1 at the tip.
uniform float power = 0.0;
uniform float clock = 0.0;
uniform float reach = 1.0;
uniform float width = 0.1;
uniform float seed = 0.0;
uniform bool core = false;
varying float along;
varying vec2 around;

void vertex() {
	along = VERTEX.z;
	around = VERTEX.xy;
	float gust = clock * 13.0;
	// Each direction around the jet burns to its own length and never stays there.
	float tongue = coast_noise(around * 1.6 + vec2(seed * 7.0, -gust));
	float length_m = reach * (core ? 0.52 + 0.14 * tongue : 0.62 + 0.62 * tongue);
	// Pinched at the pipe, full just behind it, then drawn out.
	float swell = 0.5 + 0.75 * smoothstep(0.0, 0.2, along);
	float taper = pow(1.0 - along, 0.62);
	float ripple = coast_noise(vec2(along * 4.0 - gust, seed + around.x * 1.3 + around.y)) - 0.5;
	float radius = width * swell * taper * (1.0 + 1.3 * ripple * smoothstep(0.1, 0.7, along));
	vec2 sway = vec2(coast_noise(vec2(along * 2.2 - gust * 0.7, seed)),
			coast_noise(vec2(along * 2.2 - gust * 0.7, seed + 9.0))) - 0.5;
	// The jet rises a little, so it does not cut into the road.
	sway.y += 0.55;
	VERTEX = vec3(around * radius + sway * along * along * width * 1.5, along * length_m);
	NORMAL = vec3(around, 0.0);
}

void fragment() {
	// Thin at the outline, dense where the view passes through the middle.
	float depth = pow(abs(dot(normalize(NORMAL), VIEW)), core ? 1.0 : 1.35);
	float streak = coast_noise(vec2(along * 3.0 - clock * 15.0, around.x * 2.6 + around.y * 2.1 + seed));
	float fray = 1.0 - smoothstep(0.35, 1.0, along + 0.6 * (streak - 0.5));
	vec3 tint;
	float strength;
	if (core) {
		// Bright knots stand still in the jet while the gas rushes through them.
		float knots = pow(abs(cos(along * 9.4)), 5.0) * (1.0 - along);
		tint = mix(vec3(0.80, 0.94, 1.0), vec3(0.25, 0.55, 1.0), smoothstep(0.05, 0.8, along));
		strength = 0.55 + 0.75 * knots;
	} else {
		tint = mix(vec3(0.10, 0.38, 1.0), vec3(0.34, 0.20, 0.95), smoothstep(0.1, 0.6, along));
		tint = mix(tint, vec3(1.0, 0.42, 0.13), smoothstep(0.4, 0.85, along) * smoothstep(0.2, 0.6, streak));
		strength = 0.5 + 0.9 * streak;
	}
	ALBEDO = tint;
	ALPHA = clamp(depth * fray * strength * power, 0.0, 1.0);
}
