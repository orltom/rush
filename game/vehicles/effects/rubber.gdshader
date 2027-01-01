shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shared/shaders/coast_noise.gdshaderinc"

void fragment() {
	float grain = coast_noise((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz * 48.0);
	float shoulder = smoothstep(0.0, 0.18, min(UV.x, 1.0 - UV.x));
	float grooves = smoothstep(0.04, 0.16, abs(fract(UV.x * 4.0 + 0.5) - 0.5));
	ALBEDO = vec3(0.024, 0.024, 0.029);
	ALPHA = COLOR.a * shoulder * (0.65 + 0.26 * grain) * (0.64 + 0.36 * grooves);
}
