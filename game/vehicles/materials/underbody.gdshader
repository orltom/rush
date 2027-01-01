shader_type spatial;
render_mode cull_disabled;

// The floor of a car: plastic trays with seams, stiffening beads and bolts, a heat shield
// along the middle and road dirt. Seen when a wreck shows its belly.
uniform vec2 axles;
uniform float well = 0.40;
varying vec2 floor_at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float smooth_noise(vec2 p) {
	vec2 c = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(c), hash(c + vec2(1, 0)), f.x), mix(hash(c + vec2(0, 1)), hash(c + 1.0), f.x), f.y);
}

float relief(vec2 p) {
	float side = abs(p.x);
	float seam = smoothstep(0.012, 0.004, abs(mod(p.y + 0.31, 0.62) - 0.31));
	seam = max(seam, smoothstep(0.010, 0.003, abs(side - 0.56)));
	// Beads run along the trays and stop before the seams.
	float ends = smoothstep(0.05, 0.09, abs(mod(p.y + 0.31, 0.62) - 0.31));
	float bead = smoothstep(0.022, 0.010, abs(mod(side - 0.27, 0.095) - 0.0475)) * step(0.25, side) * step(side, 0.54) * ends;
	float tunnel = 1.0 - smoothstep(0.17, 0.20, side);
	float ripple = tunnel * 0.35 * sin(p.y * 95.0);
	return 0.6 * bead - 0.8 * seam - 0.9 * tunnel + ripple;
}

void vertex() {
	floor_at = VERTEX.xz;
}

void fragment() {
	vec2 p = floor_at;
	float near_axle = min(abs(p.y - axles.x), abs(p.y - axles.y));
	if (abs(p.x) > 0.60 && near_axle < well) {
		discard;
	}
	float side = abs(p.x);
	float tunnel = 1.0 - smoothstep(0.17, 0.20, side);
	vec3 tray = vec3(0.105, 0.110, 0.120);
	vec3 shield = vec3(0.36, 0.36, 0.37);
	float dirt = smooth_noise(p * 5.0) * 0.6 + smooth_noise(p * 17.0) * 0.4;
	float h = relief(p);
	vec2 e = vec2(0.004, 0.0);
	vec2 slope = vec2(relief(p + e.xy) - h, relief(p + e.yx) - h) * 0.55;
	vec3 local = normalize(vec3(-slope.x, -1.0, -slope.y));
	vec3 up = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(local, 0.0)).xyz);
	NORMAL = dot(up, VIEW) < 0.0 ? -up : up;
	vec2 grid = vec2(abs(side - 0.56), abs(mod(p.y, 0.155) - 0.0775));
	float bolt = smoothstep(0.013, 0.008, length(vec2(grid.x - 0.028, grid.y)));
	vec3 color = mix(tray, shield, tunnel * 0.8);
	color = mix(color, vec3(0.32), bolt);
	color = mix(color, vec3(0.19, 0.155, 0.125), 0.55 * smoothstep(0.42, 0.85, dirt));
	color *= 1.0 - 0.6 * smoothstep(0.012, 0.004, abs(mod(p.y + 0.31, 0.62) - 0.31));
	ALBEDO = color;
	// The belly mostly faces the dark road. A little sky light keeps its shape readable.
	EMISSION = color * 0.42 * (0.75 + 0.45 * h);
	METALLIC = mix(0.0, 0.75, max(tunnel * 0.8, bolt));
	ROUGHNESS = mix(0.82, 0.42, max(tunnel, bolt)) + 0.12 * dirt;
	SPECULAR = 0.35;
}
