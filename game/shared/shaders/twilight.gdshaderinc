// Zero keeps the original daylight on tracks without a twilight clock.
uniform float dusk = 0.0;

vec3 sky_fade() {
	return mix(vec3(1.0), vec3(0.32, 0.36, 0.55), dusk);
}

float sun_glint() {
	return 1.0 - smoothstep(0.18, 0.75, dusk);
}

// Keep street lamps and their reflections in step as the sky darkens.
float street_intensity() {
	return mix(0.35, 1.0, dusk);
}
