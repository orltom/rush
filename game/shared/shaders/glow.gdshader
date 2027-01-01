shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, cull_disabled;

uniform vec3 tint : source_color;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = dot(p, p);
	ALBEDO = tint;
	ALPHA = 0.56 * exp(-5.0 * r) + 0.43 * exp(-22.0 * r);
}
