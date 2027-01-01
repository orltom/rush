shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled;

// Soft light spill around a lamp strip. The mesh hugs the body, so the glow
// cannot leave it. UV.x runs along the strip, UV.y across it.
uniform bool bars = false;
uniform bool rings = false;
uniform vec3 tint : source_color;

void fragment() {
	float across = UV.y * 2.0 - 1.0;
	float ends = smoothstep(0.0, 0.16, UV.x) * (1.0 - smoothstep(0.84, 1.0, UV.x));
	float spill = 0.36 * exp(-7.0 * across * across) + 0.24 * exp(-38.0 * across * across);
	// Distances are in metres along the 75 cm wide shell strip.
	vec2 offset = vec2(0.2 + UV.x * 0.75, across * 0.105);
	if (bars) {
		float dx = offset.x - 0.62 - 0.245 * (offset.y - 0.028);
		dx -= 0.19 * clamp(round(dx / 0.19), -1.0, 1.0);
		spill = 0.55 * exp(-450.0 * dx * dx - 105.0 * pow(abs(offset.y - 0.028), 2.0));
	} else if (rings) {
		vec2 lens = vec2(abs(offset.x - 0.655) - 0.12, offset.y - 0.018);
		float radial = length(lens) - 0.065;
		spill = 0.52 * exp(-610.0 * radial * radial);
	}
	// Fade at grazing angles so the strip never shows as a bright edge.
	float facing = smoothstep(0.04, 0.4, abs(dot(normalize(NORMAL), normalize(VIEW))));
	ALBEDO = tint;
	ALPHA = spill * ends * facing * (1.0 - across * across);
}
