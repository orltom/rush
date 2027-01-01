shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;

// A tail lamp as a soft blade of light: slim towards the middle of the car, fuller at
// the corner, with a hot core that fades to deep red. It has no hard outline.
// UV.x runs from the inner to the outer end, UV.y across the lamp.
// Short lamps keep one width instead of the blade.
uniform bool ring = false;
uniform bool bar = false;
uniform bool segmented = false;
uniform bool even = false;

void fragment() {
	float width = even ? 1.0 : mix(0.3, 1.0, smoothstep(0.0, 0.8, UV.x));
	float across = (UV.y * 2.0 - 1.0) / width;
	float body = 1.0 - smoothstep(0.45, 1.0, abs(across));
	float core = exp(-across * across * 8.0);
	float ends = smoothstep(0.0, 0.14, UV.x) * (1.0 - smoothstep(0.86, 1.0, UV.x));
	vec3 deep = vec3(0.5, 0.015, 0.01);
	vec3 hot = vec3(1.0, 0.4, 0.14);
	ALBEDO = mix(deep, hot, core) * (1.0 + 1.1 * core);
	if (ring) {
		float r = length(UV * 2.0 - 1.0);
		float lens = 1.0 - smoothstep(0.07, 0.19, abs(r - 0.73));
		ALBEDO = mix(deep * 0.15, vec3(1.8, 0.15, 0.043), lens);
		body = 1.0 - smoothstep(0.91, 0.99, r);
	} else if (bar) {
		vec2 p = UV - vec2(0.5);
		float blade = abs(p.x - p.y * 0.28);
		float rib = 0.8 + 0.2 * cos(p.y * 48.0);
		ALBEDO = mix(deep, hot * 1.65, 1.0 - smoothstep(0.05, 0.19, blade)) * rib;
		body = (1.0 - smoothstep(0.2, 0.3, blade)) * (1.0 - smoothstep(0.36, 0.48, abs(p.y)));
	} else if (segmented) {
		float cell = UV.x * 15.0;
		float detail = 1.0 - smoothstep(0.15, 0.5, fwidth(cell));
		float divider = smoothstep(0.34, 0.48, abs(fract(cell) - 0.5));
		ALBEDO *= 1.0 - 0.85 * divider * detail;
		body = max(body, 0.62 * exp(-abs(across + 1.0) * 9.0));
	}
	// Moulded lens ribs and a grazing highlight over the reflector.
	float ribs = UV.x * 34.0;
	float detail = 1.0 - smoothstep(0.2, 0.5, fwidth(ribs));
	float fresnel = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	ALBEDO *= 1.0 + detail * 0.11 * cos(ribs * TAU);
	ALBEDO += vec3(0.24, 0.14, 0.11) * fresnel;
	ALPHA = body * ends;
}
