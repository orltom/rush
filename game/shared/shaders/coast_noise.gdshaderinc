// Shared world-space noise keeps the surface detail anchored during the replay.
float hash_cell(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float coast_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash_cell(cell), hash_cell(cell + vec2(1, 0)), f.x),
			mix(hash_cell(cell + vec2(0, 1)), hash_cell(cell + 1.0), f.x), f.y);
}

float layers(vec2 p) {
	return 0.54 * coast_noise(p) + 0.27 * coast_noise(p * 2.17)
			+ 0.13 * coast_noise(p * 4.53) + 0.06 * coast_noise(p * 9.9);
}
