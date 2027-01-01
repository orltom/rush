shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shared/shaders/coast_noise.gdshaderinc"
#include "res://vehicles/effects/impact/flight.gdshaderinc"

// Fire that turns into soot, or dust from the road. Every puff is torn by its own noise,
// lit from the sunset side and eaten away from its rim. None is a disc.
uniform float burn = 0.0;
uniform float life = 1.6;
uniform vec3 ash : source_color = vec3(0.10, 0.095, 0.10);
uniform vec3 lit : source_color = vec3(0.42, 0.33, 0.31);
varying float number;
varying float grown;

void vertex() {
	number = float(INSTANCE_ID) + 1.0;
	float late = 0.10 * chance(number, 1.0);
	float t = max(0.0, age - late);
	grown = t / (life * mix(0.55, 1.0, chance(number, 2.0)));
	float angle = chance(number, 3.0) * 6.2832;
	vec3 start = vec3(cos(angle), 0.0, sin(angle)) * mix(0.4, 3.4, chance(number, 4.0)) * (0.5 + force);
	start.x += aside * 1.6;
	start.z -= speed * mix(0.10, 0.62, chance(number, 5.0));
	float slow = 2.6;
	vec3 at = start * (1.0 - exp(-slow * t)) / slow;
	// Hot gas rises quickly at first, soot hangs, dust stays low.
	at.y += mix(0.35, 1.25, burn) * (1.0 - exp(-2.2 * t)) * mix(0.5, 1.5, chance(number, 6.0)) - 0.25 * (1.0 - burn);
	float width = mix(0.35, 0.75, chance(number, 7.0)) + mix(1.2, 2.5, chance(number, 8.0)) * (1.0 - exp(-3.2 * t));
	width *= 0.55 + 0.6 * force;
	float turn = angle + (chance(number, 9.0) - 0.5) * 1.6 * t;
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (UV - 0.5) * vec2(1.0, mix(0.7, 1.05, chance(number, 10.0)));
	vec3 right = normalize((inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[0].xyz, 0.0)).xyz);
	vec3 up = normalize((inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[1].xyz, 0.0)).xyz);
	bool dead = age <= late || grown >= 1.0;
	VERTEX = dead ? vec3(0.0) : at + (right * corner.x + up * corner.y) * width;
}

float mass(vec2 p) {
	vec2 q = p * 2.1 + vec2(number * 7.31, number * 3.7 - age * 0.55);
	float broad = layers(q);
	float fine = layers(q * 2.7 + broad * 1.6);
	return 1.0 - length(p) * 2.05 + (broad - 0.5) * 1.5 + (fine - 0.5) * 0.55;
}

void fragment() {
	vec2 p = UV - 0.5;
	float here = mass(p) - 0.95 * pow(clamp(grown, 0.0, 1.0), 1.3);
	float body = smoothstep(0.0, 0.42, here);
	// The slope of the cloud decides how much of the low sun it catches.
	float slope = mass(p + vec2(0.05, 0.06)) - mass(p);
	float light = clamp(0.42 - slope * 1.9, 0.0, 1.0);
	vec3 smoke = mix(ash, lit, light * light) * (0.75 + 0.5 * clamp(here, 0.0, 1.0));
	float since = age * mix(2.0, 3.6, chance(number, 11.0));
	float hot = burn * (here * 0.95 + 0.62 - since);
	vec3 flame = mix(vec3(0.55, 0.05, 0.01), vec3(1.0, 0.34, 0.04), smoothstep(0.10, 0.42, hot));
	flame = mix(flame, vec3(1.0, 0.74, 0.28), smoothstep(0.42, 0.78, hot));
	flame = mix(flame, vec3(1.0, 0.97, 0.88), smoothstep(0.85, 1.25, hot));
	float fire = smoothstep(0.02, 0.26, hot);
	ALBEDO = mix(smoke, flame, fire);
	float thin = mix(0.42, 0.80, burn) * (1.0 - smoothstep(0.45, 1.0, grown));
	// Never let a corner of the quad show.
	float rim = 1.0 - smoothstep(0.40, 0.5, max(abs(p.x), abs(p.y)));
	ALPHA = clamp(body * mix(thin, 0.96, fire) * rim, 0.0, 1.0);
}
