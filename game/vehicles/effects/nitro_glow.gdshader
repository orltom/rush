shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;

// Soft light of the flames on the road and around the pipes.
uniform vec3 tint : source_color;
uniform float power = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float light = exp(-3.6 * dot(p, p)) * (1.0 - smoothstep(0.7, 1.0, length(p)));
	ALBEDO = tint;
	ALPHA = light * power;
}
