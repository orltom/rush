shader_type spatial;
render_mode cull_disabled;
#include "res://shared/shaders/twilight.gdshaderinc"

uniform vec3 paint : source_color;
// Livery: 0 none, 1 twin stripes, 2 one stripe off the middle, 3 dark flank with a line.
uniform vec3 stripe : source_color = vec3(1.0);
uniform int stripe_kind = 0;
uniform int profile = 0;
uniform sampler2D grille_normal : repeat_enable, filter_linear_mipmap;
uniform sampler2D grille_orm : repeat_enable, filter_linear_mipmap;
uniform bool gt_panels = false;
uniform vec2 axles;
uniform float radius;
// Where the car is and which lights it passes, so the paint can mirror them.
uniform vec3 sun_direction = vec3(0.0, 0.2, 1.0);
uniform float station = 0.0;
uniform float lateral = 0.0;
uniform vec2 tunnel = vec2(-200.0, -100.0);
// x: spacing along the road, y: height, z: lateral position. Spacing 0 means no lamps.
uniform vec3 tunnel_lamps = vec3(0.0);
uniform vec3 street_lamps = vec3(0.0);
uniform vec2 street_span = vec2(0.0);
uniform vec2 street_strike = vec2(0.0);
uniform float portal_gap = 20.0;
uniform float lamp_clock = 100.0;
// Marks from contacts on the left, right, front and rear of the body, each from 0 to 1.
// They are cosmetic: scratches, dirt and a slight dent. The car drives as before.
uniform vec4 scuffs = vec4(0.0);
// Light of the nitro flames on the tail, from 0 to about 1.
uniform float nitro_glow = 0.0;
varying vec3 panel;

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 corners = fract(sin(vec4(
			dot(cell, vec2(127.1, 311.7)),
			dot(cell + vec2(1.0, 0.0), vec2(127.1, 311.7)),
			dot(cell + vec2(0.0, 1.0), vec2(127.1, 311.7)),
			dot(cell + vec2(1.0, 1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(corners.x, corners.y, f.x), mix(corners.z, corners.w, f.x), f.y);
}

// How strongly a point of the body is marked: x for the sides, y for the ends.
vec2 marked(vec3 p) {
	float side = p.x < 0.0 ? scuffs.x : scuffs.y;
	float end = p.z < 0.0 ? scuffs.z : scuffs.w;
	float belt = 1.0 - smoothstep(0.75, 1.05, p.y);
	return vec2(side * smoothstep(0.6, 0.95, abs(p.x)), end * smoothstep(1.35, 2.05, abs(p.z))) * belt;
}

float arch(vec3 p) {
	float dz = min(abs(p.z - axles.x), abs(p.z - axles.y));
	return length(vec2(dz, max(0.0, p.y - radius))) - radius;
}

// Mirror image of the nearest lamp of a row in the paint. `from` is the surface point
// and `ray` the mirrored view direction, both in the car's frame. Returns the strength
// and writes the station of that lamp.
float mirrored_lamp(vec3 lamps, float origin, float side, vec3 from, vec3 ray, out float lamp) {
	float reach = (lamps.y - from.y) / max(ray.y, 0.08);
	float along = station - (from.z + ray.z * reach) - origin;
	float across = lateral + from.x + ray.x * reach - side * lamps.z;
	float nearest = floor(along / lamps.x + 0.5) * lamps.x;
	lamp = nearest + origin;
	float off = along - nearest;
	return exp(-(off * off + across * across) / 3.5) * smoothstep(0.02, 0.22, ray.y);
}

float street_lit(float lamp) {
	float on_road = step(street_span.x - 1.0, lamp) * step(lamp, street_span.y + 1.0);
	float covered = step(tunnel.x - portal_gap, lamp) * step(lamp, tunnel.y + portal_gap);
	float strike = street_strike.x + street_strike.y * (lamp - street_span.x) / street_lamps.x;
	return street_intensity() * on_road * (1.0 - covered) * smoothstep(0.0, 1.5, lamp_clock - strike);
}

void vertex() {
	panel = VERTEX;
	float flank = smoothstep(0.61, 0.92, abs(panel.x));
	float haunch = 1.0 - smoothstep(0.05, 0.42, arch(panel));
	float waist = 1.0 - smoothstep(0.0, 0.38, abs(panel.y - 0.47));
	VERTEX.x += sign(panel.x) * flank * (0.05 * haunch - 0.045 * waist);
	// A slight dent where the body was hit.
	vec2 hit = marked(panel);
	float dent = smoothstep(0.35, 0.8, grain(panel.zy * 2.6 + 3.0));
	VERTEX.x -= sign(panel.x) * hit.x * dent * 0.045;
	VERTEX.z -= sign(panel.z) * hit.y * dent * 0.05;
}

// Rounded door cut, flush handle and hatch shut line in metres.
// Average the dark edge over the pixel footprint at a distance.
float panel_join(vec3 p) {
	vec2 door = abs(vec2(p.z - 0.1 - 0.13 * (p.y - 0.6), p.y - 0.65)) - vec2(0.69, 0.28);
	float seam = abs(length(max(door, vec2(0.0))) + min(max(door.x, door.y), 0.0) - 0.08);
	vec2 handle = vec2(max(abs(p.z - 0.63) - 0.073, 0.0), p.y - 0.79);
	float flank = min(seam, length(handle) - 0.008) + max(0.0, 0.91 - abs(p.x));
	float hatch = abs(abs(p.x) - 0.69 - 0.32 * (p.y - 0.87));
	hatch += max(0.0, 1.49 - p.z) + max(0.0, 0.83 - p.y) + max(0.0, p.y - 0.97);
	if (profile >= 3) {
		float side = max(0.0, 0.93 - abs(p.x));
		float split = abs(p.z - 0.22 + 0.08 * p.y);
		float rear_handle = length(vec2(max(abs(p.z - 0.98) - 0.073, 0.0), p.y - 0.8));
		flank = min(flank, side + min(split, rear_handle - 0.009));
	}
	float gap = min(flank, hatch);
	float pixel = max(0.002, fwidth(gap));
	return (1.0 - smoothstep(0.001, 0.004 + pixel, gap)) * min(1.0, 0.007 / pixel);
}

void fragment() {
	float gap = arch(panel);
	if (gap < 0.047 && abs(panel.x) > 0.52) {
		discard;
	}
	float height = smoothstep(0.2, 0.94, panel.y);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float sky = smoothstep(-0.15, 0.6, ray.y);
	float strip = exp(-abs(ray.y - 0.12) * 12.0);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float line = 0.0;
	float soft = max(fwidth(panel.x), 0.002);
	if (stripe_kind == 1) {
		line = 1.0 - smoothstep(0.105 - soft, 0.105 + soft, abs(abs(panel.x) - 0.17));
	} else if (stripe_kind == 2) {
		line = 1.0 - smoothstep(0.17 - soft, 0.17 + soft, abs(panel.x - 0.34));
		line = max(line, 1.0 - smoothstep(0.022 - soft, 0.022 + soft, abs(panel.x - 0.08)));
	} else if (stripe_kind == 3) {
		float rise = fwidth(panel.y);
		line = 1.0 - smoothstep(0.03 - rise, 0.03 + rise, abs(panel.y - 0.64));
		line = max(line, 1.0 - smoothstep(0.045 - soft, 0.045 + soft, abs(panel.x)));
	}
	vec3 coat = mix(paint, stripe, line) * mix(vec3(0.4, 0.31, 0.37), vec3(1.1, 1.17, 1.25), height);
	float lip = smoothstep(0.055, 0.077, gap);
	coat *= 0.36 + 0.64 * lip;
	// Scratches run along the body on the sides and across it on the ends.
	vec2 hit = marked(panel);
	float lines = hit.x * smoothstep(0.58, 0.74, grain(vec2(panel.z * 1.1, panel.y * 46.0)));
	lines = max(lines, hit.y * smoothstep(0.58, 0.74, grain(vec2(panel.x * 1.4, panel.y * 46.0))));
	float dirt = max(hit.x, hit.y) * smoothstep(0.3, 0.75, grain(panel.zy * 6.0 + panel.x * 4.0));
	float worn = clamp(max(lines, 0.8 * dirt), 0.0, 1.0);
	coat = mix(coat, vec3(0.06, 0.055, 0.05), 0.6 * dirt);
	coat = mix(coat, vec3(0.34, 0.35, 0.37), lines);
	float joint = gt_panels ? panel_join(panel) : 0.0;
	ALBEDO = coat * (1.0 - 0.8 * joint);
	METALLIC = 0.6 * (1.0 - worn);
	ROUGHNESS = mix(0.2, 0.8, worn);
	CLEARCOAT = 0.75 * (1.0 - worn);
	CLEARCOAT_ROUGHNESS = 0.18;
	// Under the tunnel roof the sky disappears from the paint.
	float cover = smoothstep(tunnel.x - 3.0, tunnel.x + 5.0, station)
			* (1.0 - smoothstep(tunnel.y - 5.0, tunnel.y + 3.0, station));
	// The side of the car that faces the low sun mirrors its warm glow.
	float toward = max(dot(normalize(ray.xz + vec2(1e-4)), normalize(sun_direction.xz)), 0.0);
	vec3 sky_tint = mix(vec3(0.62, 0.76, 1.0), vec3(1.0, 0.66, 0.4), toward * toward * sun_glint());
	vec3 sheen = sky_tint * (0.085 * sky + 0.16 * strip + 0.07 * edge);
	sheen += sun_glint() * vec3(1.0, 0.52, 0.22) * 0.3 * exp(-abs(ray.y - 0.05) * 9.0) * pow(toward, 6.0);
	// Grade the sky before adding local lights, which keep their own intensity.
	sheen *= sky_fade() * (1.0 - cover);
	vec3 fill = mix(sky_fade(), vec3(1.0), cover);
	vec3 local_ray = ray * mat3(MODEL_MATRIX);
	vec3 lamp_tint = vec3(1.0, 0.82, 0.56);
	float lamp = 0.0;
	if (tunnel_lamps.x > 0.0) {
		float rows = mirrored_lamp(tunnel_lamps, 0.0, -1.0, panel, local_ray, lamp)
				+ mirrored_lamp(tunnel_lamps, 0.0, 1.0, panel, local_ray, lamp);
		sheen += lamp_tint * cover * (0.75 * rows + 0.05);
	}
	if (street_lamps.x > 0.0) {
		float spot = mirrored_lamp(street_lamps, street_span.x, 1.0, panel, local_ray, lamp);
		sheen += lamp_tint * 0.6 * spot * street_lit(lamp);
		// Passing below a lamp washes the whole body with a little warm light.
		float under = (station - street_span.x) / street_lamps.x;
		float nearest = floor(under + 0.5) * street_lamps.x + street_span.x;
		float pass = exp(-pow(station - nearest, 2.0) / 40.0) * street_lit(nearest);
		sheen += coat * lamp_tint * 0.5 * pass;
	}
	float shoulder = exp(-abs(panel.y - 0.71 - 0.025 * panel.z) * 16.0);
	sheen += fill * vec3(0.10, 0.069, 0.046) * shoulder * smoothstep(0.76, 1.0, abs(panel.x));
	// Strongest around the two exhausts, fading up over the bumper and along the sills.
	vec2 pipe = vec2(abs(panel.x) - 0.64, panel.y - 0.31);
	float lit = exp(-9.0 * dot(pipe, pipe)) * smoothstep(1.2, 2.1, panel.z);
	sheen += nitro_glow * lit * vec3(0.05, 0.17, 0.5);
	if (gt_panels) {
		// Fine metallic flakes in the clear coat, filtered away at chase distance.
		vec2 flake_uv = vec2(panel.x + panel.z * 0.57, panel.y + panel.z) * 220.0;
		float flake = grain(flake_uv) - 0.5;
		flake *= 1.0 - smoothstep(0.28, 1.1, length(fwidth(flake_uv)));
		ROUGHNESS += flake * 0.095 * (1.0 - worn);
		sheen *= 1.0 + flake * 0.24;
		// Perforated surround with a satin bevel and a solid central plate mount.
		vec2 uv = vec2(abs(panel.x), panel.y - 0.543);
		float slope = profile == 1 ? -0.46 : (profile == 2 ? 0.91 : 0.34);
		float span = profile >= 3 ? 0.315 : profile == 1 ? 0.375 : (profile == 2 ? 0.805 : 0.776);
		vec2 q = vec2(uv.x + uv.y * slope, abs(uv.y)) - vec2(span, 0.072);
		float dist = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 0.046;
		float mask = step(1.8, panel.z) * (1.0 - smoothstep(-0.003, 0.003, dist));
		// Four cells per repeat. The bake faces +Z with +Y up in vehicle space.
		vec2 tile = vec2(panel.x / 0.152, -panel.y / 0.13164);
		vec3 orm = texture(grille_orm, tile).rgb;
		vec2 xy = texture(grille_normal, tile).rg * 2.0 - 1.0;
		float bevel = smoothstep(-0.018, -0.009, dist);
		float mesh = smoothstep(0.255, 0.27, uv.x) * (1.0 - bevel);
		float weight = mask * mesh;
		vec3 relief = mat3(VIEW_MATRIX * MODEL_MATRIX) * vec3(xy, 0.0);
		NORMAL = normalize(NORMAL + relief * weight * 0.78);
		AO = mix(1.0, orm.r, weight);
		METALLIC = mix(METALLIC, orm.b, weight);
		vec3 trim = vec3(0.14, 0.16, 0.19) * (0.075 + mesh * orm.b * orm.r + bevel);
		ALBEDO = mix(ALBEDO, trim, mask);
		ROUGHNESS = mix(ROUGHNESS, mix(0.56 - bevel * 0.28, orm.g, mesh), mask);
		coat = mix(coat, trim, mask);
		sheen *= 1.0 - mask * (0.92 - 0.52 * bevel);
		sheen += mask * trim * fill * 0.95;
	}
	sheen *= 1.0 - 0.8 * worn;
	EMISSION = (coat * fill * 0.13 + sheen * (OUTPUT_IS_SRGB ? 1.0 : 0.32)) * (1.0 - 0.8 * joint);
}
