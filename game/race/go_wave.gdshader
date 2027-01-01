shader_type canvas_item;
render_mode unshaded, blend_disabled;

// The start signal hits the whole picture once: a ring runs outwards from the road
// ahead, bends the view and splits its colours, and the picture snaps back.
uniform sampler2D road_view : hint_screen_texture, repeat_disable, filter_linear;
// From 0 at GO to 1 when the picture is calm again.
uniform float age = 1.0;
uniform vec4 tint : source_color = vec4(1.0, 0.76, 0.10, 1.0);

void fragment() {
	vec2 middle = vec2(0.5, 0.42);
	vec2 ray = SCREEN_UV - middle;
	float wide = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float away = length(ray * vec2(wide, 1.0));
	float calm = 1.0 - age;
	float front = 1.35 * (1.0 - calm * calm);
	float ring = exp(-pow((away - front) / 0.11, 2.0)) * calm;
	// The whole view punches in and eases back while the ring passes over it.
	float zoom = 0.07 * calm * calm * calm;
	vec2 shift = -ray * zoom - ray / max(away, 0.05) * ring * 0.045;
	float split = (0.010 * calm * calm + 0.016 * ring);
	vec3 seen = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		// Short streaks towards the middle carry the speed of the start.
		vec2 at = SCREEN_UV + shift - ray * calm * calm * 0.018 * float(i);
		seen += vec3(texture(road_view, at - ray * split).r, texture(road_view, at).g,
				texture(road_view, at + ray * split).b);
	}
	seen /= 6.0;
	seen += tint.rgb * (0.34 * ring + 0.22 * pow(calm, 6.0));
	COLOR = vec4(seen, 1.0);
}
