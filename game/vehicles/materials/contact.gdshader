shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.005, 0.008, 0.014);
	ALPHA = 0.83 * (1.0 - smoothstep(0.55, 0.99, length(p * p)));
}
