shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shared/shaders/coast_noise.gdshaderinc"

// Brush strokes around a car under nitro. Black ink with a cold rim, so it reads on dark
// asphalt. The strokes are redrawn a few times a second, as if by hand.
uniform float power = 0.0;
uniform float flare = 0.0;
uniform float clock = 0.0;
uniform float roof = 1.3;
uniform float cabin = 0.0;
uniform int flank_strokes = 14;
const float REDRAWN_HZ = 12.0;
varying float mark;
varying float bold;

float chance(float number, float channel) {
	return fract(sin(number * 12.9898 + channel * 78.233) * 43758.5453);
}

// The outline of the car from behind, from one sill over the roof to the other.
vec3 outline(float s, float off) {
	float side = sign(s);
	float a = abs(s);
	vec2 p = a > 0.62 ? mix(vec2(1.05, 0.78), vec2(1.0, 0.26), (a - 0.62) / 0.38)
			: a > 0.34 ? mix(vec2(0.80, roof - 0.16), vec2(1.05, 0.78), (a - 0.34) / 0.28)
			: mix(vec2(0.0, roof + 0.02), vec2(0.80, roof - 0.16), smoothstep(0.0, 1.0, a / 0.34));
	vec2 out_ward = normalize(vec2(p.x, max(p.y - 0.55, 0.0) + 0.02));
	p += out_ward * off;
	return vec3(p.x * side, p.y, mix(cabin + 0.4, 1.2, smoothstep(0.3, 0.7, a)));
}

vec3 stroke(float n, float along) {
	float bend = 0.06 * sin(along * 3.0 + mark * 9.0) + 0.05 * (coast_noise(vec2(along * 5.0, mark * 31.0)) - 0.5);
	if (int(n) <= flank_strokes) {
		float side = mod(n, 2.0) < 0.5 ? -1.0 : 1.0;
		float high = chance(mark, 1.0);
		vec3 from = vec3(mix(1.06, 0.86, high * high), mix(0.30, roof - 0.18, high), mix(0.1, 1.5, chance(mark, 2.0)));
		vec3 way = vec3(mix(0.10, 0.34, chance(mark, 3.0)), mix(-0.10, 0.10, high) - 0.04, 1.0);
		float reach = mix(0.9, 2.0, bold) * (0.8 + 0.4 * flare);
		vec3 at = from + way * along * reach;
		at.x += bend * along + 0.05;
		// After the release the strokes tear off backwards.
		at.z += (1.0 - power) * 1.8;
		at.x *= side;
		return at;
	}
	float middle = mix(-0.7, 0.7, chance(mark, 4.0));
	float half_length = mix(0.16, 0.42, bold);
	float s = clamp(middle + (along - 0.5) * 2.0 * half_length, -1.0, 1.0);
	return outline(s + 0.0001, 0.05 + 0.10 * chance(mark, 5.0) + bend);
}

void vertex() {
	float n = float(INSTANCE_ID) + 1.0;
	// Neighbours are redrawn at different moments.
	float beat = floor(clock * REDRAWN_HZ + chance(n, 9.0));
	mark = n + 37.0 * mod(beat, 61.0);
	bold = chance(mark, 6.0);
	float since = fract(clock * REDRAWN_HZ + chance(n, 9.0));
	vec3 at = stroke(n, UV.y);
	vec3 along = normalize(stroke(n, UV.y + 0.02) - at);
	vec3 eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX[3]).xyz;
	float taper = smoothstep(0.0, 0.14, UV.y) * pow(1.0 - UV.y, 0.7);
	float girth = mix(0.030, 0.075, bold * bold) * (1.0 + 0.4 * flare) * taper;
	if (int(n) > flank_strokes) {
		girth = mix(0.014, 0.032, bold) * (1.0 + 0.4 * flare) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y);
	}
	// Most strokes rest between two redraws, except right after the ignition.
	bool resting = chance(mark, 7.0) > 0.36 + 0.44 * flare;
	VERTEX = power <= 0.0 || resting ? vec3(0.0) : at + normalize(cross(along, eye - at)) * girth * (UV.x * 2.0 - 1.0);
	COLOR.a = smoothstep(0.0, 0.25, since + 0.35) * power;
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float ragged = (coast_noise(vec2(UV.y * 8.0, mark * 7.0 + sign(UV.x - 0.5) * 3.0)) - 0.5) * 0.42;
	float edge = across + ragged;
	float whole = 1.0 - smoothstep(0.86, 0.98, edge);
	// The brush runs dry towards the end and leaves gaps along its bristles.
	float bristle = coast_noise(vec2(UV.x * 11.0 + mark * 3.0, UV.y * 3.2 + mark));
	float dry = smoothstep(0.18, 1.0, UV.y) * 0.95;
	whole *= 1.0 - smoothstep(bristle - 0.06, bristle + 0.10, dry * 0.86);
	float rim = smoothstep(0.52, 0.70, edge) + 0.55 * smoothstep(bristle - 0.26, bristle - 0.05, dry * 0.86);
	ALBEDO = mix(vec3(0.006, 0.007, 0.011), vec3(0.22, 0.46, 0.68), clamp(rim, 0.0, 1.0));
	ALPHA = clamp(whole * COLOR.a, 0.0, 1.0) * 0.72;
}
