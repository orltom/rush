shader_type canvas_item;
render_mode unshaded;

// GO as a race number: heavy, angular, cut by a blade. The letters are slammed together
// from slices, stand for a moment while light runs over the edges, and are torn away.
uniform float age = 0.0;
uniform vec2 size = vec2(1500.0, 520.0);
uniform vec4 signal : source_color = vec4(1.0, 0.76, 0.13, 1.0);
uniform vec4 paper : source_color = vec4(0.95, 0.96, 0.97, 1.0);

float jitter(float band) {
	return fract(sin(band * 91.7 + 4.1) * 4375.5) * 2.0 - 1.0;
}

// A box with cut corners. Negative inside, in pixels.
float plate(vec2 p, vec2 half_size, float cut) {
	vec2 q = abs(p);
	float box = max(q.x - half_size.x, q.y - half_size.y);
	return max(box, (q.x + q.y - half_size.x - half_size.y + cut) * 0.7071);
}

float ring(vec2 p) {
	return max(plate(p, vec2(190.0, 150.0), 74.0), -plate(p, vec2(108.0, 82.0), 34.0));
}

float letters(vec2 p) {
	vec2 g = p + vec2(214.0, 0.0);
	// The G opens above its bar.
	float mouth = max(-(g.x - 34.0), max(g.y - 14.0, -g.y - 72.0));
	float bar = plate(g - vec2(108.0, 44.0), vec2(82.0, 32.0), 0.0);
	float shape_g = min(max(ring(g), -mouth), bar);
	float shape = min(shape_g, ring(p - vec2(214.0, 0.0)));
	// One blade cut runs through both letters.
	float blade = abs(dot(p, normalize(vec2(0.16, 1.0))) + 26.0) - 5.0;
	return max(shape, -blade);
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	// Lean forward, as fast things do.
	p.x += p.y * 0.30;
	float slam = 1.0 - smoothstep(0.0, 0.13, age);
	float tear = smoothstep(0.52, 0.95, age);
	float band = floor((p.y + 260.0) / 24.0);
	float away = jitter(band);
	// Above and below the blade cut the halves move against each other.
	float half_side = sign(dot(p, normalize(vec2(0.16, 1.0))) + 26.0);
	float shift = slam * slam * away * 620.0 + half_side * 7.0 * (1.0 - slam);
	shift -= tear * tear * (520.0 + 520.0 * abs(away));
	vec2 at = vec2(p.x + shift, p.y) / (1.0 + 0.42 * slam + 0.10 * age);
	float shape = letters(at);
	float soft = 1.6;
	float fill = 1.0 - smoothstep(-soft, soft, shape);
	// Speed smears the trailing side of every slice.
	float smear = 0.0;
	float pull = 34.0 * slam + 60.0 * tear + 7.0;
	for (int i = 1; i <= 7; i++) {
		float back = float(i) * pull * 0.5;
		smear = max(smear, (1.0 - smoothstep(-soft, soft, letters(at + vec2(back, 0.0))))
				* (1.0 - float(i) / 8.0));
	}
	// A narrow gleam crosses once, and the rim stays lit.
	float gleam = exp(-pow((at.x - at.y * 0.5 - mix(-620.0, 760.0, smoothstep(0.10, 0.48, age))) / 46.0, 2.0));
	float rim = fill * smoothstep(-9.0, -3.0, shape);
	vec3 color = mix(signal.rgb, paper.rgb, clamp(slam + 0.85 * gleam + 0.55 * rim, 0.0, 1.0));
	float dark = 1.0 - smoothstep(0.0, 26.0, shape);
	float alpha = max(fill, 0.42 * smear * step(0.0, shape));
	// A thin dark edge keeps the sign readable in front of the sun.
	color = mix(vec3(0.04, 0.045, 0.055), color, clamp(alpha * 1.6, 0.0, 1.0));
	alpha = max(alpha, 0.34 * dark * (1.0 - slam));
	COLOR = vec4(color, alpha * (1.0 - smoothstep(0.72, 0.98, age)));
}
