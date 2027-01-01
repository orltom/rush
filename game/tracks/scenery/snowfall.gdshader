shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shared/shaders/twilight.gdshaderinc"

// Snow in a box that travels with the camera. Every flake has a fixed place in the world and
// drifts with the wind. Flakes that leave the box come back in on the other side.
uniform vec3 eye = vec3(0.0);
uniform vec3 drift = vec3(0.0);
// How far a flake moves against the camera while the picture is exposed.
uniform vec3 streak = vec3(0.0);
uniform float density = 0.0;
const vec3 BOX = vec3(46.0, 20.0, 46.0);
varying float fade;

void vertex() {
	vec3 seat = INSTANCE_CUSTOM.xyz * BOX;
	float own = INSTANCE_CUSTOM.w;
	vec3 flutter = 0.35 * vec3(sin(drift.y * 1.3 + own * 40.0), 0.0, cos(drift.y * 1.1 + own * 63.0));
	vec3 at = mod(seat + drift * (0.75 + 0.5 * own) + flutter - eye, BOX) - BOX * 0.5 + eye;
	vec3 view_at = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	vec3 along = (VIEW_MATRIX * vec4(streak, 0.0)).xyz;
	float size = mix(0.035, 0.085, fract(own * 7.31));
	float stretch = length(along.xy);
	vec2 way = stretch > 0.001 ? along.xy / stretch : vec2(0.0, 1.0);
	vec3 spot = view_at + along * VERTEX.y;
	spot.xy += way * VERTEX.y * size + vec2(-way.y, way.x) * VERTEX.x * size;
	float away = -view_at.z;
	// None in front of the lens, and they thin out towards the end of the box.
	fade = smoothstep(1.2, 3.0, away) * (1.0 - smoothstep(16.0, 23.0, length(view_at)));
	fade *= step(own, density) / (1.0 + 0.45 * length(along));
	VERTEX = fade > 0.0 ? spot : vec3(0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float soft = 1.0 - smoothstep(0.3, 1.0, length(c));
	ALBEDO = vec3(0.90, 0.94, 1.0) * sky_fade();
	ALPHA = 0.95 * soft * fade;
}
