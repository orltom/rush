shader_type spatial;
render_mode cull_disabled;
#include "res://shared/shaders/coast_noise.gdshaderinc"
#include "res://shared/shaders/twilight.gdshaderinc"

// One material for the whole town kit made by tools/blender/scenery. UV is the place on the
// surface in tiles, UV2.x the surface and UV2.y the height above the ground. COLOR holds the
// baked shade, and in A whether the walls (1) or the woodwork (0.5) take the paint.
uniform sampler2DArray sheet_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray sheet_normal : filter_linear_mipmap_anisotropic, repeat_enable;
// Occlusion, roughness and metal.
uniform sampler2DArray sheet_arm : filter_linear_mipmap_anisotropic, repeat_enable;
// Pictures of the billboards, one below the other.
uniform sampler2D posters : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 woodwork[6] : source_color;
// What reaches a wall in the shade from the sky and from the lit side of the street.
uniform vec3 bounce = vec3(0.13, 0.105, 0.115);
// Street lamps light the lower floors.
uniform float street_lamps = 0.0;

const float GLASS = 20.0;
const float LAMP = 21.0;
const float LEAVES = 22.0;
const float POSTER = 25.0;

// The scenes are lit for colours as they appear on the screen, like the other shaders here.
vec3 seen(vec3 color, bool srgb) {
	return srgb ? pow(max(color, vec3(0.0)), vec3(0.4545)) : color;
}

varying flat vec4 paint;
varying vec3 place;

void vertex() {
	// Single meshes have no paint of their own and stay as the sheets show them.
	paint = INSTANCE_CUSTOM;
	place = VERTEX;
}

void fragment() {
	float kind = round(UV2.x);
	vec3 shade = COLOR.rgb;
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	float d = length(VERTEX);
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	vec3 fill = bounce * sky_fade() * (0.85 + 0.35 * up);
	fill += vec3(1.0, 0.56, 0.26) * street_lamps * mix(0.35, 0.8, dusk) * exp(-UV2.y * 0.30) * (1.0 - abs(up));
	float stain = layers(vec2(world.x + world.z, world.y * 0.35) * 0.6);
	if (kind < 15.0) {
		vec3 at = vec3(UV, kind);
		vec3 color = textureGrad(sheet_color, at, dx, dy).rgb;
		vec3 arm = textureGrad(sheet_arm, at, dx, dy).rgb;
		if (COLOR.a > 0.75) {
			color *= paint.rgb;
		} else if (COLOR.a > 0.25) {
			color *= woodwork[int(paint.a * 5.99)];
		}
		// Rain runs down the walls and splashes up from the ground.
		color *= 0.80 + 0.34 * stain;
		color *= 0.70 + 0.30 * smoothstep(0.0, 1.3, UV2.y + 0.7 * stain);
		ALBEDO = seen(color * shade, OUTPUT_IS_SRGB);
		AO = arm.r;
		AO_LIGHT_AFFECT = 0.35;
		ROUGHNESS = clamp(arm.g, 0.35, 1.0);
		METALLIC = arm.b * 0.6;
		SPECULAR = 0.3;
		// Tangents follow from the texture coordinates.
		vec3 bump = textureGrad(sheet_normal, at, dx, dy).rgb * 2.0 - 1.0;
		vec3 a = cross(dFdy(VERTEX), NORMAL);
		vec3 b = cross(NORMAL, dFdx(VERTEX));
		vec3 right = a * dx.x + b * dy.x;
		vec3 down = a * dx.y + b * dy.y;
		float size = inversesqrt(max(max(dot(right, right), dot(down, down)), 1e-12));
		float near_detail = 1.0 - smoothstep(40.0, 140.0, d);
		NORMAL = normalize(NORMAL + near_detail * 1.1 * size * (right * bump.x - down * bump.y));
	} else if (kind == GLASS) {
		// A room behind the pane: curtains at the sides, a lamp on in some of them.
		float own = hash_cell(floor(place.xy / vec2(2.6, 2.9)) + vec2(paint.a * 91.0, floor(place.z)));
		float lit = step(1.0 - mix(0.42, 0.78, dusk), fract(own * 7.31));
		vec2 q = UV;
		float fold = 0.72 + 0.28 * sin(q.x * 44.0 + 2.0 * sin(q.y * 1.7));
		float curtain = 1.0 - smoothstep(0.17, 0.24, q.x + 0.05 * sin(q.y * 3.0));
		vec3 lamp = mix(vec3(1.0, 0.56, 0.22), vec3(1.0, 0.76, 0.46), fract(own * 3.7));
		vec3 room = lamp * mix(0.30, 1.0, curtain * fold) * (0.6 + 0.4 * smoothstep(2.2, 0.0, q.y));
		ALBEDO = seen(mix(vec3(0.012, 0.016, 0.022), vec3(0.20, 0.18, 0.15) * fold, curtain * 0.7) * shade,
				OUTPUT_IS_SRGB);
		EMISSION = room * lit * mix(0.9, 1.5, dusk);
		ROUGHNESS = 0.08;
		SPECULAR = 0.7;
	} else if (kind == LAMP) {
		ALBEDO = seen(shade * 0.5, OUTPUT_IS_SRGB);
		EMISSION = shade * mix(0.7, 3.4, dusk);
	} else if (kind == POSTER) {
		// Lamps below the board light the picture from its lower edge.
		vec2 at = vec2(UV.x, (floor(paint.a * 6.0) + clamp(UV.y, 0.003, 0.997)) / 6.0);
		vec3 picture = textureGrad(posters, at, dx / vec2(1.0, 6.0), dy / vec2(1.0, 6.0)).rgb;
		ALBEDO = OUTPUT_IS_SRGB ? picture : pow(picture, vec3(2.2));
		EMISSION = ALBEDO * mix(0.10, 0.75, dusk) * (0.55 + 0.7 * UV.y);
		ROUGHNESS = 0.6;
	} else if (kind == LEAVES) {
		vec2 cell = fract(UV * 2.0) - 0.5;
		float turn = 6.28 * hash_cell(floor(UV * 2.0) + floor(place.xz * 7.0));
		cell = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * cell;
		if (length(cell * vec2(1.0, 2.1)) > 0.46) {
			discard;
		}
		ALBEDO = seen(shade * (0.75 + 0.7 * fract(turn * 3.7)), OUTPUT_IS_SRGB);
		ROUGHNESS = 0.7;
		BACKLIGHT = shade * 0.4;
	} else {
		ALBEDO = seen(shade * (0.82 + 0.3 * stain), OUTPUT_IS_SRGB);
		ROUGHNESS = kind > 23.5 ? 0.5 : 0.92;
		METALLIC = kind > 23.5 ? 0.4 : 0.0;
	}
	if (kind != GLASS && kind != LAMP && kind != POSTER) {
		EMISSION = ALBEDO * fill;
	}
}
