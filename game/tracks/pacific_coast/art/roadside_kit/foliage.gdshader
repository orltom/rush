shader_type spatial;
render_mode cull_disabled;

// Leaves and blades of the roadside kit. Colour comes from the vertices and the instance.

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.82;
	SPECULAR = 0.12;
	// Thin leaves are lit from both sides. Undo the flipped normal of back faces.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// The low sun shines through blades and leaf edges.
	BACKLIGHT = COLOR.rgb * 0.45;
}
