shader_type spatial;
#include "res://shared/shaders/twilight.gdshaderinc"

// An everyday car: paint, glass, lamps and trim on one surface. The drawing holds the colour
// and, in its alpha, the share of body paint. The second one holds roughness, glass, glow
// and metal.
uniform sampler2D look : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D kind : filter_linear_mipmap_anisotropic;
uniform vec3 paint : source_color = vec3(0.5);
// A second colour below this height, for a two-tone body. Zero turns it off.
uniform vec3 second : source_color = vec3(0.8);
uniform float second_from = 0.0;
uniform vec3 sun_direction = vec3(0.0, 0.2, 1.0);
uniform float station = 0.0;
uniform vec2 tunnel = vec2(-200.0, -100.0);
// Marks from contacts on the left, right, front and rear, each from 0 to 1.
uniform vec4 scuffs = vec4(0.0);
varying vec3 place;

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 corners = fract(sin(vec4(dot(cell, vec2(127.1, 311.7)), dot(cell + vec2(1.0, 0.0), vec2(127.1, 311.7)),
			dot(cell + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(cell + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(corners.x, corners.y, f.x), mix(corners.z, corners.w, f.x), f.y);
}

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec4 drawn = texture(look, UV);
	vec4 what = texture(kind, UV);
	float glass = what.g;
	vec3 coat = mix(paint, second, step(place.y, second_from));
	vec3 color = drawn.rgb * mix(vec3(1.0), coat, drawn.a);
	// Road dirt creeps up from the sills, and contacts leave scratches.
	float dust = (1.0 - smoothstep(0.30, 0.95, place.y + 0.25 * grain(place.zy * 3.0 + place.x))) * 0.30;
	float side = (place.x < 0.0 ? scuffs.x : scuffs.y) * smoothstep(0.7, 0.95, abs(place.x));
	float end = (place.z < 0.0 ? scuffs.z : scuffs.w) * smoothstep(1.5, 2.05, abs(place.z));
	float scratch = max(side, end) * smoothstep(0.52, 0.72, grain(vec2((place.z + place.x) * 1.3, place.y * 44.0)));
	color = mix(color, vec3(0.20, 0.18, 0.155), dust * (1.0 - glass));
	color = mix(color, vec3(0.34, 0.35, 0.37), scratch);

	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float cover = smoothstep(tunnel.x - 3.0, tunnel.x + 5.0, station) * (1.0 - smoothstep(tunnel.y - 5.0, tunnel.y + 3.0, station));
	vec3 open_sky = sky_fade() * (1.0 - 0.85 * cover);
	float toward = max(dot(normalize(ray.xz + vec2(1e-4)), normalize(sun_direction.xz + vec2(1e-4))), 0.0);
	vec3 sky = mix(vec3(0.60, 0.74, 1.0), vec3(1.0, 0.70, 0.46), toward * toward * sun_glint());
	// What a smooth body shows: the sky above, a bright horizon, the dark road below.
	float mirror = 0.10 * smoothstep(-0.05, 0.7, ray.y) + 0.20 * exp(-abs(ray.y - 0.10) * 11.0) + 0.12 * rim;
	float clean = (1.0 - what.r) * (1.0 - dust) * (1.0 - scratch);
	vec3 sheen = sky * open_sky * mirror * clean * mix(0.9, 1.9, glass);

	ALBEDO = color;
	ROUGHNESS = clamp(what.r + 0.4 * dust + 0.5 * scratch, 0.05, 1.0);
	METALLIC = what.a * 0.8 * (1.0 - scratch);
	SPECULAR = mix(0.5, 0.75, glass);
	CLEARCOAT = 0.6 * drawn.a * (1.0 - scratch);
	CLEARCOAT_ROUGHNESS = 0.15;
	float lit = what.b * mix(0.45, 1.35, dusk + cover * (1.0 - dusk));
	EMISSION = color * mix(open_sky, vec3(1.0), cover) * 0.10 + sheen * (OUTPUT_IS_SRGB ? 1.0 : 0.32) + color * lit;
}
