shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
#include "res://vehicles/effects/impact/flight.gdshaderinc"

// Grinding sparks. Each one is the short trace of its own curved path. Many are hair-thin
// and gone at once, a few are heavy drops of metal that bounce and cool slowly.
// How fast the camera travels along, so traces show the motion the eye would see.
uniform float chase = 0.0;
varying float heat;
varying float shine;

vec3 throw_out(float n, bool heavy) {
	float ahead = speed * mix(0.35, 1.02, chance(n, 1.0));
	float kick = (3.0 + 11.0 * force) * pow(chance(n, 2.0), 1.6) + 1.0;
	float angle = (chance(n, 3.0) - 0.5) * 6.2832;
	vec3 out_ward = vec3(cos(angle), abs(sin(angle)) * 0.8 + 0.12, sin(angle) * 0.6);
	out_ward.x = mix(out_ward.x, abs(out_ward.x) * 0.8 + 0.15, aside);
	vec3 start = vec3(0.0, 0.0, -ahead) + out_ward * kick * (heavy ? 0.55 : 1.0);
	// Bunches of sparks leave together, as from a grinding wheel.
	float bunch = floor(chance(n, 4.0) * 5.0);
	start.xy += vec2(chance(bunch, 5.0) - 0.5 + 0.5 * aside, 0.7 * chance(bunch, 6.0)) * (2.0 + 6.0 * force);
	return start;
}

void vertex() {
	float n = float(INSTANCE_ID) + 1.0;
	bool heavy = chance(n, 7.0) > 0.86;
	float life = heavy ? mix(0.7, 1.5, chance(n, 8.0)) : mix(0.16, 0.85, pow(chance(n, 8.0), 1.7));
	life *= 0.65 + 0.5 * force;
	float t = age - 0.035 * chance(n, 9.0);
	float left = 1.0 - t / life;
	vec3 start = throw_out(n, heavy);
	float drag = heavy ? 0.5 : 1.5 + 2.0 * chance(n, 10.0);
	// The trace: UV.y runs from the head back in time to the tail.
	float shutter = (heavy ? 0.026 : mix(0.030, 0.070, chance(n, 11.0)));
	float back = max(0.0, t - UV.y * shutter);
	vec3 at = flight(start, back, drag, 0.36);
	at.z -= chase * (t - back);
	vec3 next = flight(start, back + 0.004, drag, 0.36);
	next.z += chase * 0.004;
	vec3 along = normalize(next - at + vec3(0.0, 0.00001, 0.0));
	vec3 eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX[3]).xyz;
	vec3 to_eye = eye - at;
	float far = length(to_eye);
	float girth = heavy ? mix(0.018, 0.034, chance(n, 12.0)) : mix(0.007, 0.019, pow(chance(n, 12.0), 2.0));
	girth = max(girth * (0.5 + 0.5 * left), far * 0.0011);
	vec3 across = normalize(cross(along, to_eye)) * girth;
	bool dead = t <= 0.0 || left <= 0.0;
	VERTEX = dead ? vec3(0.0) : at + across * (UV.x * 2.0 - 1.0) * (1.0 - 0.75 * UV.y);
	heat = clamp(left * (heavy ? 0.95 : 1.15) + 0.25 * (chance(n, 13.0) - 0.5), 0.0, 1.0);
	// Burning metal crackles.
	float crackle = 0.72 + 0.28 * sin(age * (90.0 + 80.0 * chance(n, 14.0)) + n);
	shine = dead ? 0.0 : crackle * smoothstep(0.0, 0.25, left) * mix(0.45, 1.0, chance(n, 15.0)) * (heavy ? 1.0 : 0.9);
}

void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
	float trace = pow(1.0 - UV.y, 1.4);
	float warm = heat * (1.0 - 0.45 * UV.y);
	vec3 glow = mix(vec3(0.75, 0.07, 0.01), vec3(1.0, 0.36, 0.05), smoothstep(0.05, 0.40, warm));
	glow = mix(glow, vec3(1.0, 0.72, 0.30), smoothstep(0.38, 0.70, warm));
	glow = mix(glow, vec3(1.0, 0.96, 0.86), smoothstep(0.70, 0.95, warm));
	ALBEDO = glow;
	ALPHA = clamp(smoothstep(0.0, 0.7, edge) * trace * shine * 1.9, 0.0, 1.0);
}
