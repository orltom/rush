shader_type spatial;
render_mode cull_disabled;

// A soaring bird. The wings bend upwards and give a little with every breath of wind.
instance uniform float phase = 0.0;

void vertex() {
	float reach = abs(VERTEX.x);
	float beat = pow(max(0.0, sin(TIME * 0.7 + phase * 3.0)), 6.0) * sin(TIME * 9.0 + phase);
	VERTEX.y += pow(reach, 1.6) * (0.16 + 0.03 * sin(TIME * 2.3 + phase) + 0.22 * beat);
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(0.4545)) : COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
