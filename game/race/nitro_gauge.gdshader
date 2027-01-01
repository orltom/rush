shader_type canvas_item;
render_mode unshaded;
#include "res://shared/shaders/coast_noise.gdshaderinc"

// The nitro reserve. At rest it is a calm instrument. While it burns, heat streams through
// the bar, small flames lick along it and a large one eats its end away with sparks.
uniform float level = 1.0;
uniform float burning = 0.0;
uniform float flare = 0.0;
uniform float clock = 0.0;
uniform vec2 size = vec2(424.0, 118.0);
uniform vec2 origin_px = vec2(12.0, 22.0);
uniform float bar_px = 14.0;
uniform float bar_length_px = 340.0;
uniform vec4 calm : source_color = vec4(0.22, 0.78, 0.96, 1.0);
uniform vec4 low : source_color = vec4(1.0, 0.23, 0.12, 1.0);
uniform vec4 empty : source_color = vec4(0.04, 0.05, 0.06, 0.85);

vec3 fire(float heat, float height) {
	vec3 body = mix(vec3(0.10, 0.36, 1.0), vec3(1.0, 0.44, 0.09), smoothstep(0.25, 0.8, height));
	return mix(body, vec3(0.95, 0.99, 1.0), smoothstep(0.5, 1.0, heat) * (1.0 - smoothstep(0.1, 0.65, height)));
}

void fragment() {
	vec2 px = vec2(UV.x * size.x, (1.0 - UV.y) * size.y) - origin_px;
	px.x -= px.y * 0.35;
	float edge = level * bar_length_px;
	float thick = bar_px + 4.0 * burning;
	float inside = step(-0.5 * (thick - bar_px), px.y) * step(px.y, 0.5 * (thick + bar_px))
			* step(0.0, px.x) * step(px.x, bar_length_px);
	float ragged = burning * 14.0 * (coast_noise(vec2(px.y * 0.3, clock * 18.0)) - 0.5);
	float filled = inside * step(px.x, edge + ragged);
	vec3 full = mix(low.rgb, calm.rgb, smoothstep(0.10, 0.28, level));
	// Quarter marks make the reserve countable.
	float mark = 1.0 - smoothstep(0.8, 1.6, abs(mod(px.x + bar_length_px * 0.125, bar_length_px * 0.25) - bar_length_px * 0.125));
	mark *= step(4.0, px.x) * step(px.x, bar_length_px - 4.0);
	vec4 bar = mix(empty, vec4(full, 1.0), filled);
	bar.rgb = mix(bar.rgb, empty.rgb, 0.75 * mark * filled);
	// The gas rushes towards the flame.
	float rush = coast_noise(vec2(px.x * 0.035 - clock * 13.0, px.y * 0.22));
	float near = smoothstep(170.0, 0.0, edge - px.x);
	float heat = burning * filled * clamp(0.75 * near + 0.75 * smoothstep(0.5, 0.85, rush) + flare, 0.0, 1.0);
	bar.rgb = mix(bar.rgb, vec3(0.92, 0.98, 1.0), heat);
	COLOR = vec4(bar.rgb, bar.a * inside);
	// The spent part keeps glowing for a moment behind the flame.
	float spent = inside * (1.0 - filled) * burning * smoothstep(70.0, 0.0, px.x - edge);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.36, 0.07), 0.8 * spent);

	float flame = 0.0;
	float height = 0.0;
	// Low flames along the top of the whole filled bar.
	float up = px.y - bar_px;
	float lick = coast_noise(vec2(px.x * 0.055 + clock * 5.0, clock * 6.0)) * (0.35 + 0.65 * near);
	float low_tall = 3.0 + 26.0 * lick * lick * (1.0 + flare);
	float along = step(0.0, px.x) * step(px.x, edge) * step(0.0, up);
	float low_flame = along * (1.0 - smoothstep(0.35, 1.0, up / low_tall)) * 0.85;
	flame = low_flame;
	height = clamp(up / 30.0, 0.0, 1.0);
	// The big flame at the end: one body of fire that turbulence tears open towards its tip.
	float tall = (66.0 + 14.0 * coast_noise(vec2(clock * 7.0, 3.0))) * (1.0 + 0.3 * flare);
	float rise = clamp((px.y + 2.0) / tall, 0.0, 1.0);
	float wave = coast_noise(vec2(rise * 2.6 - clock * 6.0, 1.0)) - 0.5;
	float lean = 34.0 * rise * rise + 22.0 * rise * wave;
	float girth = mix(24.0, 9.0, pow(rise, 0.8)) * smoothstep(-0.12, 0.16, rise);
	float body = 1.0 - abs(px.x - edge - 4.0 - lean) / girth;
	vec2 gas = vec2((px.x - edge - lean) * 0.075, px.y * 0.045 - clock * 5.5);
	float torn = 0.62 * coast_noise(gas) + 0.38 * coast_noise(gas * 2.3 + 5.0);
	float tongue = smoothstep(0.0, 0.42, body - 1.25 * torn * smoothstep(0.1, 1.0, rise) + 0.12);
	tongue *= (1.0 - smoothstep(0.82, 1.0, rise)) * step(-2.0, px.y);
	height = mix(height, rise * (1.15 - 0.45 * clamp(body, 0.0, 1.0)), step(flame, tongue));
	flame = max(flame, tongue);
	// Sparks fly off to the right and up.
	float spark = 0.0;
	for (int i = 0; i < 6; i++) {
		float n = float(i);
		float life = fract(clock * (1.3 + 0.17 * n) + n * 0.37);
		vec2 place = vec2(edge + 8.0 + life * (38.0 + 9.0 * n), 10.0 + life * (30.0 + 11.0 * mod(n * 2.0, 5.0)));
		place.y += 6.0 * sin(life * 9.0 + n);
		spark = max(spark, (1.0 - smoothstep(0.8, 2.4, length(px - place))) * (1.0 - life));
	}
	float alive = burning * smoothstep(0.0, 0.03, level);
	flame *= alive;
	spark *= alive;
	COLOR.rgb = mix(COLOR.rgb, fire(flame, height), flame);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.72, 0.35), spark);
	COLOR.a = max(COLOR.a, max(flame, spark));
	// Light on the dark plate around the flame.
	float glow = alive * exp(-length((px - vec2(edge, 14.0)) / vec2(62.0, 34.0))) * 0.5;
	// Nothing may show where the drawing area ends.
	vec2 rim = min(UV, 1.0 - UV) * size;
	glow *= smoothstep(0.0, 22.0, min(rim.x, rim.y));
	COLOR.rgb = mix(vec3(0.16, 0.42, 1.0), COLOR.rgb, clamp(COLOR.a + 0.001, 0.0, 1.0));
	COLOR.a = max(COLOR.a, glow);
}
