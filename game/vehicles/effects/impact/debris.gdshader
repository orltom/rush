shader_type spatial;
render_mode cull_disabled, shadows_disabled;
#include "res://vehicles/effects/impact/flight.gdshaderinc"

// Torn trim, painted splinters, bare metal and bits of glass. No two share a shape.
uniform vec3 paint : source_color = vec3(0.4, 0.05, 0.07);
uniform float life = 1.7;
varying flat float kind;

void vertex() {
	float n = float(INSTANCE_ID) + 1.0;
	kind = chance(n, 1.0);
	bool glass = kind > 0.62;
	float t = age - 0.03 * chance(n, 2.0);
	vec3 size = vec3(mix(0.03, 0.17, pow(chance(n, 3.0), 2.0)), mix(0.004, 0.02, chance(n, 4.0)), mix(0.02, 0.12, pow(chance(n, 5.0), 2.0)));
	size = glass ? vec3(0.018, 0.006, 0.018) * mix(0.6, 1.7, chance(n, 6.0)) : size * (0.7 + 0.6 * force);
	// Corners move on their own, so a box becomes a splinter.
	float corner = dot(sign(VERTEX), vec3(1.0, 2.0, 4.0)) + 8.0;
	vec3 shape = VERTEX * 2.0 * size * (1.0 + 0.8 * (vec3(chance(n + corner, 7.0), chance(n + corner, 8.0), chance(n + corner, 9.0)) - 0.5));
	float angle = chance(n, 10.0) * 6.2832;
	vec3 start = vec3(cos(angle), 0.0, sin(angle)) * mix(1.0, 7.0, chance(n, 11.0)) * (0.35 + force);
	start.x = mix(start.x, abs(start.x), aside);
	start.y = mix(0.8, 6.5, pow(chance(n, 12.0), 1.5)) * (0.45 + 0.7 * force);
	start.z -= speed * mix(0.35, 0.95, chance(n, 13.0));
	vec3 at = flight(start, max(t, 0.0), glass ? 1.1 : 0.7, 0.3);
	// It tumbles in the air and lies flat when it has come to rest.
	float spin = mix(6.0, 26.0, chance(n, 14.0)) * (1.0 - exp(-1.9 * t)) / 1.9;
	vec3 axis = normalize(vec3(chance(n, 15.0), chance(n, 16.0), chance(n, 17.0)) - 0.5);
	float c = cos(spin), s = sin(spin);
	vec3 turned = shape * c + cross(axis, shape) * s + axis * dot(axis, shape) * (1.0 - c);
	vec3 normal = NORMAL * c + cross(axis, NORMAL) * s + axis * dot(axis, NORMAL) * (1.0 - c);
	float gone = 1.0 - smoothstep(life * 0.8, life, age);
	VERTEX = t <= 0.0 ? vec3(0.0) : at + turned * gone;
	NORMAL = normalize(normal);
}

void fragment() {
	bool glass = kind > 0.62;
	bool painted = kind < 0.26;
	bool metal = kind > 0.50 && !glass;
	ALBEDO = glass ? vec3(0.55, 0.68, 0.72) : painted ? paint * 0.35 : metal ? vec3(0.42, 0.43, 0.45) : vec3(0.018, 0.019, 0.022);
	METALLIC = metal ? 0.9 : painted ? 0.4 : 0.0;
	ROUGHNESS = glass ? 0.05 : metal ? 0.35 : 0.55;
	SPECULAR = glass ? 0.9 : 0.4;
}
