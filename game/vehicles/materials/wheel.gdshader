shader_type spatial;
render_mode cull_disabled;

uniform float travel;
uniform float radius;
// Speed of the car in m/s. Spokes melt into a disc when they turn too fast to follow.
uniform float pace = 0.0;
uniform vec3 caliper : source_color = vec3(0.45, 0.03, 0.025);
varying vec3 point;
varying flat float part;
varying float face;

void vertex() {
	point = VERTEX;
	part = floor(UV.x + 0.5);
	face = UV.y;
	if (part < 4.5 || part > 5.5) {
		float angle = -travel / radius;
		mat2 spin = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		VERTEX.yz = spin * VERTEX.yz;
		NORMAL.yz = spin * NORMAL.yz;
	}
}

// Ordered threshold for a clean fade without sorting transparent parts.
float threshold(vec2 pixel) {
	return fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
}

void fragment() {
	float r = length(point.yz);
	float turn = atan(point.z, point.y);
	float blur = smoothstep(7.0, 20.0, pace);
	float cut = threshold(FRAGCOORD.xy);
	vec3 color = vec3(0.012);
	float metal = 0.0;
	float rough = 0.8;
	float shine = 0.25;
	if (part < 0.5) {
		// Matt rubber. Fine grooves run around the tread and blur with speed.
		color = vec3(0.016, 0.016, 0.018);
		float tread = smoothstep(0.336, 0.343, r);
		float groove = smoothstep(0.006, 0.0025, abs(abs(point.x) - 0.026));
		groove = max(groove, smoothstep(0.005, 0.002, abs(abs(point.x) - 0.062)));
		float sipe = smoothstep(0.80, 0.95, cos(turn * 92.0 + sign(point.x) * point.x * 90.0));
		groove = max(groove, 0.55 * sipe * step(0.032, abs(point.x)) * (1.0 - blur));
		color *= 1.0 - 0.75 * groove * tread;
		// The tread is worn a little lighter than the wall, with one thin ring on the wall.
		color += vec3(0.010) * tread * (1.0 - groove);
		color += vec3(0.008) * smoothstep(0.004, 0.001, abs(r - 0.300)) * (1.0 - tread);
		rough = mix(0.72, 0.94, tread);
		shine = 0.22;
	} else if (part < 1.5) {
		color = mix(vec3(0.07, 0.073, 0.08), vec3(0.34, 0.35, 0.37), smoothstep(0.243, 0.250, r));
		metal = 0.75;
		rough = 0.34;
		shine = 0.5;
	} else if (part < 2.5) {
		if (cut < blur && r > 0.058) {
			discard;
		}
		color = mix(vec3(0.06, 0.063, 0.070), vec3(0.25, 0.257, 0.27), face);
		metal = 0.7;
		rough = mix(0.5, 0.33, face);
		shine = 0.5;
	} else if (part < 3.5) {
		// What the eye keeps of the turning spokes: denser near the hub, faint rings.
		float cover = mix(0.62, 0.34, smoothstep(0.05, 0.23, r));
		if (cut >= blur * cover) {
			discard;
		}
		color = vec3(0.125, 0.129, 0.138) * (0.85 + 0.3 * smoothstep(0.17, 0.235, r));
		metal = 0.6;
		rough = 0.45;
		shine = 0.4;
	} else if (part < 4.5) {
		float ring = 0.85 + 0.15 * sin(r * 1500.0);
		// Stagger the drilled holes on the two rotor tracks and fade at speed.
		float track = step(0.149, r);
		float hole = length(vec2(fract(turn * 4.77465 + track * 0.5) - 0.5,
				(r - mix(0.131, 0.168, track)) * 34.0));
		float drill = (1.0 - smoothstep(0.09, 0.18, hole)) * (1.0 - blur);
		color = vec3(0.19, 0.184, 0.175) * ring * (1.0 - 0.92 * drill);
		metal = 0.85;
		rough = 0.36;
		shine = 0.5;
	} else if (part < 5.5) {
		color = caliper;
		rough = 0.4;
		shine = 0.4;
	}
	ALBEDO = color;
	// A trace of sky light, so a wheel in the shadow is dark but not a hole.
	float fill = part < 0.5 ? 0.10 : 0.26;
	if (part > 0.5 && part < 3.5) {
		float brushed = smoothstep(0.24, 0.251, r);
		fill += 0.21 + 0.25 * brushed;
		rough += 0.04 * cos(r * 1650.0) * (1.0 - smoothstep(0.001, 0.003, fwidth(r)));
	}
	EMISSION = color * fill;
	METALLIC = metal;
	SPECULAR = shine;
	ROUGHNESS = rough;
}
