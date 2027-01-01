shader_type spatial;
render_mode cull_disabled;
#include "res://shared/shaders/twilight.gdshaderinc"

// Scanned plants on cards. Each row of the sheet shows one plant from eight sides, made by
// tools/blender/scenery/plants.py. The card turns towards the camera and shows the side the
// camera is on. INSTANCE_CUSTOM: row, turn of the plant from 0 to 1, tone, width by height.
const float VIEWS = 8.0;

uniform sampler2D sheet_color : filter_linear_mipmap, repeat_disable;
uniform sampler2D sheet_normal : filter_linear_mipmap, repeat_disable;
uniform float rows = 6.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 haze_tint = vec3(0.35, 0.37, 0.46);
// Plants above this height carry snow on their boughs.
uniform float snow_line = 100000.0;

varying flat vec4 plant;
varying flat vec3 ahead;
varying flat vec3 right;
varying flat float side;
varying flat float high;

void vertex() {
	plant = INSTANCE_CUSTOM;
	vec3 foot = MODEL_MATRIX[3].xyz;
	float tall = length(MODEL_MATRIX[1].xyz);
	// The sun sees the plant from its own direction when it draws the shadow.
	bool parallel = PROJECTION_MATRIX[3][3] > 0.5;
	vec3 to_eye = parallel ? INV_VIEW_MATRIX[2].xyz : INV_VIEW_MATRIX[3].xyz - foot;
	ahead = normalize(vec3(to_eye.x, 0.0, to_eye.z) + vec3(0.0, 0.0, 0.0001));
	right = vec3(ahead.z, 0.0, -ahead.x);
	side = fract(atan(ahead.x, ahead.z) / 6.2831853 - plant.y + 2.0) * VIEWS;
	high = foot.y;
	vec3 spot = foot + right * VERTEX.x * tall * plant.w + vec3(0.0, VERTEX.y * tall, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(spot, 1.0)).xyz;
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(ahead, 0.0)).xyz);
}

vec2 place(float view, vec2 uv) {
	// Stay off the rim, so the neighbour does not bleed in.
	uv.x = clamp(uv.x, 0.012, 0.988);
	uv.y = clamp(uv.y, 0.006, 0.994);
	return vec2((mod(view, VIEWS) + uv.x) / VIEWS, (plant.x + uv.y) / rows);
}

void fragment() {
	vec2 scale = vec2(1.0 / VIEWS, 1.0 / rows);
	vec2 dx = dFdx(UV) * scale;
	vec2 dy = dFdy(UV) * scale;
	float first = floor(side);
	// Two neighbouring sides melt into each other for a short part of the turn.
	float share = smoothstep(0.34, 0.66, side - first);
	vec2 a = place(first, UV);
	vec2 b = place(first + 1.0, UV);
	vec4 color = mix(textureGrad(sheet_color, a, dx, dy), textureGrad(sheet_color, b, dx, dy), share);
	vec3 n = mix(textureGrad(sheet_normal, a, dx, dy).xyz, textureGrad(sheet_normal, b, dx, dy).xyz, share);
	n = normalize(n * 2.0 - 1.0);
	// Small pictures lose thin twigs. Make up for it, so far trees stay dense.
	vec2 size = vec2(textureSize(sheet_color, 0));
	float level = 0.5 * log2(max(max(dot(dx * size, dx * size), dot(dy * size, dy * size)), 1.0));
	if (color.a * (1.0 + 0.32 * level) < 0.42) {
		discard;
	}
	vec3 shown = color.rgb * tint * (0.78 + 0.44 * plant.z);
	float white = smoothstep(snow_line - 24.0, snow_line + 20.0, high);
	// High up the branches are loaded with snow.
	float laden = smoothstep(snow_line + 40.0, snow_line + 120.0, high);
	float lies = smoothstep(mix(0.10, -0.55, laden), mix(0.55, 0.25, laden), n.y + 0.25 * color.g);
	shown = mix(shown, vec3(0.86, 0.91, 0.98) * (0.72 + 0.5 * color.g), white * lies);
	float d = length(VERTEX);
	float haze = smoothstep(120.0, 1100.0, d);
	shown = mix(shown, haze_tint * mix(vec3(1.0), sky_fade(), 0.65), 0.72 * haze);
	ALBEDO = OUTPUT_IS_SRGB ? shown : pow(max(shown, vec3(0.0)), vec3(2.2));
	// Leaves scatter the light, so their shade side never goes black.
	vec3 world = right * n.x + vec3(0.0, n.y + 0.25, 0.0) + ahead * n.z;
	NORMAL = normalize((VIEW_MATRIX * vec4(world, 0.0)).xyz);
	BACKLIGHT = ALBEDO * 0.45;
	ROUGHNESS = 0.85;
	SPECULAR = 0.12;
}
