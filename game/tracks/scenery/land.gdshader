shader_type spatial;
render_mode cull_disabled;
#include "res://shared/shaders/twilight.gdshaderinc"
#include "res://shared/shaders/coast_noise.gdshaderinc"

// The land beside the long roads, covered with photographs of rock and ground. Steep faces
// show rock, ledges scree, flat places grass or sand, and high ones snow.
// Layers of the sheets, see SETS["land"] in tools/blender/scenery/surfaces.py.
uniform sampler2DArray sheet_color : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray sheet_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rock_layer = 0.0;
uniform float ground_layer = 4.0;
uniform float scree_layer = 5.0;
uniform float near_layer = 7.0;
// Metres one picture of the rock covers.
uniform float rock_tile = 9.0;
uniform vec3 rock_tint = vec3(1.0);
uniform vec3 ground_tint = vec3(1.0);
uniform vec3 haze_tint = vec3(0.35, 0.37, 0.46);
// How steep the land may be and still carry ground instead of rock, from 0 to 1.
uniform float cover = 0.5;
uniform float snow_line = 100000.0;

const float SNOW = 9.0;

varying vec3 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// One picture in two sizes. The large one takes over with the distance, so neither the
// blur of a close view nor the pattern of a far one shows.
vec3 photo(vec2 uv, vec2 dx, vec2 dy, float layer, float far) {
	vec3 fine = textureGrad(sheet_color, vec3(uv, layer), dx, dy).rgb;
	vec2 wide = uv * 0.173 + 0.37;
	vec3 broad = textureGrad(sheet_color, vec3(wide, layer), dx * 0.173, dy * 0.173).rgb;
	vec3 both = fine * (0.55 + 0.9 * dot(broad, vec3(0.333)));
	return mix(both, broad, 0.75 * far);
}

vec2 relief(vec2 uv, vec2 dx, vec2 dy, float layer) {
	return textureGrad(sheet_normal, vec3(uv, layer), dx, dy).rg * 2.0 - 1.0;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float d = distance(point, CAMERA_POSITION_WORLD);
	vec3 px = dFdx(point);
	vec3 py = dFdy(point);
	float far = smoothstep(40.0, 260.0, d);
	float close = 1.0 - smoothstep(30.0, 130.0, d);
	float broad = layers(point.xz * 0.045 + point.y * vec2(0.021, -0.013));
	float patchy = layers(point.xz * 0.31 + point.y * vec2(0.13, 0.21));

	// Rock from the two sides. Slanting the picture a little keeps the beds from lying level.
	vec2 weight = pow(abs(n.xz), vec2(3.0));
	weight /= max(weight.x + weight.y, 0.0001);
	float lift = point.y + 0.16 * point.x + 0.10 * point.z;
	float lift_x = px.y + 0.16 * px.x + 0.10 * px.z;
	float lift_y = py.y + 0.16 * py.x + 0.10 * py.z;
	vec2 side_a = vec2(point.z, -lift) / rock_tile;
	vec2 side_b = vec2(point.x, -lift) / rock_tile;
	vec2 ax = vec2(px.z, -lift_x) / rock_tile;
	vec2 ay = vec2(py.z, -lift_y) / rock_tile;
	vec2 bx = vec2(px.x, -lift_x) / rock_tile;
	vec2 by = vec2(py.x, -lift_y) / rock_tile;
	vec3 rock = photo(side_a, ax, ay, rock_layer, far) * weight.x
			+ photo(side_b, bx, by, rock_layer, far) * weight.y;
	rock *= rock_tint * (0.62 + 0.76 * broad);

	// Ground from above.
	vec2 top = point.xz;
	vec2 tx = px.xz;
	vec2 ty = py.xz;
	vec3 ground = photo(top / 24.0, tx / 24.0, ty / 24.0, ground_layer, far) * ground_tint;
	vec3 lawn = photo(top / 3.5, tx / 3.5, ty / 3.5, near_layer, far) * ground_tint;
	ground = mix(ground, lawn, 0.62 * close + 0.2);
	vec3 scree = photo(top / 4.0, tx / 4.0, ty / 4.0, scree_layer, far) * mix(vec3(1.0), rock_tint, 0.5);

	// The photographs decide the borders: ground settles in the dark joints first.
	float joints = 0.5 - dot(rock, vec3(0.333));
	float flatness = n.y + 0.30 * (patchy - 0.5) + 0.25 * (broad - 0.5) + 0.35 * joints;
	float loose = smoothstep(0.80 - 0.45 * cover, 0.90 - 0.45 * cover, flatness);
	float green = smoothstep(0.92 - 0.45 * cover, 1.04 - 0.45 * cover, flatness);
	vec3 color = mix(rock, scree, loose);
	color = mix(color, ground, green);

	float white = smoothstep(snow_line - 10.0, snow_line + 14.0, point.y + 30.0 * (broad - 0.5));
	// High up even the walls are plastered white, with the rock showing through.
	float deep = smoothstep(snow_line + 15.0, snow_line + 95.0, point.y);
	white *= smoothstep(mix(0.40, 0.02, deep), mix(0.62, 0.30, deep), n.y + 0.35 * (patchy - 0.5) + 0.3 * joints);
	if (white > 0.0) {
		vec3 snow = textureGrad(sheet_color, vec3(top / 5.0, SNOW), tx / 5.0, ty / 5.0).rgb;
		color = mix(color, vec3(0.60, 0.66, 0.75) * (0.34 + 0.72 * snow)
				* (0.74 + 0.30 * broad + 0.26 * smoothstep(0.3, 0.7, layers(vec2(point.x - point.y, point.z + point.y) * vec2(0.5, 0.17)))), white);
	}

	if (close > 0.0) {
		vec2 ra = relief(side_a, ax, ay, rock_layer) * weight.x;
		vec2 rb = relief(side_b, bx, by, rock_layer) * weight.y;
		vec2 rg = relief(top / 3.5, tx / 3.5, ty / 3.5, near_layer);
		vec3 bend = mix(vec3(rb.x, ra.y + rb.y, ra.x), vec3(rg.x, 0.0, -rg.y), loose);
		vec3 tilted = bend - n * dot(n, bend);
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * tilted * close * 1.1 * (1.0 - 0.7 * white));
	}
	// Hollows of the picture stay in the shade.
	color *= mix(1.0, 0.72 + 0.56 * dot(color, vec3(0.333)), 0.5);
	float haze = smoothstep(90.0, 900.0, d);
	color = mix(color, haze_tint, haze * 0.80);
	color *= mix(vec3(1.0), sky_fade(), 0.65 * haze);
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(color, vec3(0.0)), vec3(2.2));
	ROUGHNESS = mix(0.92, 0.7, white);
	SPECULAR = 0.12;
}
