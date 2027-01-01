shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://shared/shaders/twilight.gdshaderinc"

// Light of all street lamps in one mesh. UV2.x holds the moment a lamp strikes,
// UV2.y the part: 0 lens, 1 glow around the head, 2 pool of light on the road.
uniform float clock = 100.0;
varying float lit;

void vertex() {
	float age = clock - UV2.x;
	// A lamp flickers for a moment when it strikes, then warms up to full output.
	float noise = fract(sin(floor(age * 30.0) * 12.9898 + UV2.x * 78.233) * 43758.5453);
	float flicker = age < 0.45 ? step(0.45, noise) : 1.0;
	lit = street_intensity() * step(0.0, age) * flicker * (0.4 + 0.6 * smoothstep(0.3, 2.2, age));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = dot(p, p);
	float lens = 1.0 - smoothstep(0.7, 1.0, max(abs(p.x), abs(p.y)));
	float glow = 0.5 * exp(-5.0 * r) + 0.45 * exp(-22.0 * r);
	float pool = 0.17 * (1.0 - smoothstep(0.0, 1.0, r));
	float shape = UV2.y < 0.5 ? lens : (UV2.y < 1.5 ? glow : pool);
	ALBEDO = UV2.y < 0.5 ? vec3(1.0, 0.9, 0.72) : vec3(1.0, 0.7, 0.4);
	ALPHA = shape * lit;
}
