// The flight of one fragment as a function of its age. Nothing is stored between frames,
// so a pause freezes a crash and slow motion slows it down.
// Local axes: -Z is the direction of travel, +X points away from what was hit.
uniform float age = 0.0;
uniform float speed = 20.0;
uniform float force = 0.5;
// How far out of the contact the fragments are thrown: 0 to all sides, 1 to one side.
uniform float aside = 0.0;
uniform float drop = 0.55;
uniform float seed = 0.0;

float chance(float number, float channel) {
	return fract(sin(number * 12.9898 + channel * 78.233 + seed * 3.17) * 43758.5453);
}

// Ballistic path with drag, one bounce on the road and a slide until it stops.
vec3 flight(vec3 start, float t, float drag, float bounce) {
	const float GRAVITY = 9.81;
	float fall = (start.y + sqrt(max(0.0, start.y * start.y + 2.0 * GRAVITY * drop))) / GRAVITY;
	float air = min(t, fall);
	vec2 ground = start.xz * (1.0 - exp(-drag * air)) / drag;
	float height = start.y * air - 0.5 * GRAVITY * air * air;
	float rest = max(0.0, t - fall);
	if (rest > 0.0) {
		vec2 left = start.xz * exp(-drag * fall) * 0.6;
		ground += left * (1.0 - exp(-(drag + 2.6) * rest)) / (drag + 2.6);
		float up = bounce * (GRAVITY * fall - start.y);
		height = -drop + max(0.0, up * rest - 0.5 * GRAVITY * rest * rest);
	}
	return vec3(ground.x, height, ground.y);
}
