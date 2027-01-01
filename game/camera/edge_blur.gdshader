shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D road_view : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float boost_focus = 0.0;
uniform float intensity = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 motion = uv - vec2(0.5, 0.36);
	// Keep one soft column in focus: from the point the driver looks at down to the
	// car. Blur grows smoothly with the distance from it, so no outline can form.
	float radius = length(motion * vec2(2.0, 1.44));
	vec2 column = vec2((uv.x - 0.5) * 1.78, uv.y - clamp(uv.y, 0.36, 0.82));
	float away = length(column);
	// Nitro pulls the view into a tunnel: less stays in focus, the rest rushes past.
	float field = smoothstep(mix(0.17, 0.13, boost_focus), mix(0.72, 0.46, boost_focus), away);
	float exposure = field * intensity * (1.0 + 0.8 * boost_focus);
	if (exposure < 0.001 && boost_focus < 0.001) {
		discard;
	}
	// Filter across the direction of travel as well as along it. Overlap the
	// samples at high speed so bright lines do not turn into repeated copies.
	vec2 path = motion * ((0.030 + 0.034 * boost_focus) * exposure);
	float footprint = length(path / SCREEN_PIXEL_SIZE) / 12.0;
	float lod = log2(1.0 + max(footprint, 2.1 * exposure));
	vec3 color = vec3(0.0);
	for (int i = -6; i <= 6; i++) {
		float weight = 7.0 - abs(float(i));
		color += textureLod(road_view, uv + path * (float(i) / 12.0), lod).rgb * weight;
	}
	color /= 49.0;
	// In the middle detail and contrast come forward and the picture sinks a little, so the
	// flames and the road ahead stand out.
	vec2 px = SCREEN_PIXEL_SIZE * 1.3;
	vec3 round_it = (textureLod(road_view, uv + vec2(px.x, 0.0), 0.0).rgb
			+ textureLod(road_view, uv - vec2(px.x, 0.0), 0.0).rgb
			+ textureLod(road_view, uv + vec2(0.0, px.y), 0.0).rgb
			+ textureLod(road_view, uv - vec2(0.0, px.y), 0.0).rgb) * 0.25;
	vec3 detail = clamp(textureLod(road_view, uv, 0.0).rgb - round_it, -0.12, 0.12);
	color += detail * 0.85 * boost_focus * (1.0 - smoothstep(0.0, 0.5, exposure));
	color = mix(color, mix(color, color * color * (3.0 - 2.0 * color), 0.30) * 0.84, boost_focus);
	// Darken only the far corners. A tighter ring would read as a halo around the car.
	float dark = 0.14 * clamp(intensity, 0.0, 1.0) + 0.42 * boost_focus;
	float vignette = 1.0 - dark * smoothstep(mix(0.55, 0.42, boost_focus), mix(1.45, 1.20, boost_focus), radius);
	COLOR = vec4(max(color, vec3(0.0)) * vignette, 1.0);
}
