shader_type spatial;
render_mode cull_disabled;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Follow the sweep of the lip and the sill. Fade the weave before it aliases.
	vec2 plane = vec2(abs(local.x) + local.z, local.y - local.z);
	vec2 thread = vec2(plane.x + plane.y, plane.x - plane.y) * 74.0;
	float visibility = 1.0 - smoothstep(0.22, 0.7, length(fwidth(thread)));
	float weave = cos(thread.x * PI) * cos(thread.y * PI) * visibility;
	ALBEDO = vec3(0.025, 0.031, 0.042) * (1.0 + 0.48 * weave);
	// Inlet slats sit behind the scooped side panel.
	float inlet = step(0.94, abs(local.x)) * smoothstep(0.31, 0.39, local.y);
	float slat = smoothstep(0.63, 0.98, cos((local.y - 0.08 * local.z) * 119.0));
	slat *= 1.0 - smoothstep(0.012, 0.027, fwidth(local.y));
	ALBEDO *= 1.0 + inlet * slat * 2.2;
	EMISSION = ALBEDO * (0.15 + 0.18 * inlet);
	ROUGHNESS = 0.32 + 0.09 * weave;
	METALLIC = 0.35;
	CLEARCOAT = 0.55;
}
