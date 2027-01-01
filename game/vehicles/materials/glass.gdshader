shader_type spatial;
render_mode cull_disabled;

uniform bool detailed;
uniform bool privacy_glass = false;
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float sky = smoothstep(-0.1, 0.95, reflected.y);
	float rim = pow(max(0.0, 1.0 - abs(dot(VIEW, NORMAL))), 3.0);
	float edge = smoothstep(0.60, 0.76, abs(local_position.x));
	float trim = max(edge, 1.0 - smoothstep(0.96, 0.982, local_position.y));
	vec3 tint = mix(vec3(0.012, 0.017, 0.030), vec3(0.085, 0.109, 0.165), sky);
	float sheen = smoothstep(0.24, 0.48, reflected.y + reflected.x * 0.25);
	tint += vec3(0.035, 0.031, 0.035) * (1.0 - sheen) + rim * 0.08;

	if (detailed) {
		float horizon = reflected.y + 0.14 * reflected.x;
		tint += vec3(0.10, 0.066, 0.046) * exp(-abs(horizon - 0.35) * 5.0);
		tint += vec3(0.04, 0.053, 0.084) * sky * sky;
		float pillar = smoothstep(0.68, 0.73, abs(local_position.x));
		trim = max(trim, pillar * (1.0 - smoothstep(0.02, 0.09, abs(local_position.z - 0.58))));
	}

	// Fade the rear defroster wires before their spacing falls below two pixels.
	float row = (local_position.y - 0.96) * 23.0;
	float footprint = max(fwidth(row), 0.001);
	float wire = 1.0 - smoothstep(0.0, 0.5 * footprint, abs(fract(row) - 0.5));
	wire *= (1.0 - smoothstep(0.29, 0.5, footprint)) * smoothstep(0.74, 0.92, local_position.z);
	ALBEDO = vec3(0.008, 0.012, 0.021);
	EMISSION = (tint + vec3(0.035, 0.024, 0.016) * wire) * (1.0 - 0.76 * trim);
	// Opaque smoked rear glass keeps the cabin hidden while retaining sky reflections.
	float rear = privacy_glass ? smoothstep(0.2, 0.62, local_position.z) : 0.0;
	EMISSION *= 1.0 - 0.57 * rear;
	ALBEDO *= 1.0 - 0.52 * rear;
	ROUGHNESS = 0.13;
}
