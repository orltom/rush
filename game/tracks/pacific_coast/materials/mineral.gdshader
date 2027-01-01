shader_type spatial;
render_mode cull_disabled;
#include "res://shared/shaders/twilight.gdshaderinc"
#include "res://shared/shaders/coast_noise.gdshaderinc"

uniform float wave_time = 0.0;
uniform vec2 tunnel;
uniform bool pavement = false;
// From the centre line to the edge of the road.
uniform float half_width = 10.0;
// Stations of the detailed road surface. The default disables it.
uniform vec2 study = vec2(-2000.0, -1900.0);
uniform float study_fade = 9.0;
// Sample the scanned aggregate as a mask, without colour conversion.
uniform sampler2D asphalt_scan : filter_linear_mipmap_anisotropic, repeat_enable;
// RG holds an OpenGL normal, B the roughness and A a tint per stone.
uniform sampler2D road_detail : filter_linear_mipmap_anisotropic, repeat_enable;
// Where wrecks hit the guard rail: station, side of the road, and 1 if the rail is torn open.
uniform vec3 rail_breaks[4];
// Stretches of road under ice, from station to station.
uniform vec2 ice[8];
// Seconds of wind that blows powder across frozen road.
uniform float powder_clock = 0.0;
// Wet stretches under a waterfall.
uniform vec2 soaked[4];
// Colours of the land. The defaults are the coast.
uniform vec3 scrub_tint = vec3(0.21, 0.24, 0.12);
// How much of the flatter ground is green, above the share on the coast.
uniform float scrub_cover = 0.0;
uniform vec3 haze_tint = vec3(0.35, 0.37, 0.46);
uniform vec3 ridge_haze = vec3(0.45, 0.40, 0.52);
// Flat ground above this height carries snow.
uniform float snow_line = 100000.0;
// Coloured layers in the rock.
uniform float bands = 0.0;
varying vec3 point;
// How close this piece of rail is to a hit, and whether that hit tore it open.
varying float wreckage;
varying float torn;

void vertex() {
	wreckage = 0.0;
	torn = 0.0;
	if (pavement && UV.y > 2.5 && UV.y < 3.5) {
		for (int i = 0; i < 4; i++) {
			vec3 hit = rail_breaks[i];
			float near = 1.0 - smoothstep(1.5, 7.0, abs(UV2.x - hit.x));
			if (hit.y * UV.x > 0.0 && near > wreckage) {
				wreckage = near;
				torn = hit.z;
			}
		}
		// The beam sags and buckles towards the hit. The foot of each post stays put.
		VERTEX.y -= wreckage * UV2.y * (0.42 + 0.16 * sin(UV2.x * 2.3));
	}
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Interpolate between noise slices so leaves on steep banks never stretch into bands.
float canopy_noise(vec3 p) {
	vec2 layer = p.xz + floor(p.y) * vec2(17.0, 31.0);
	return mix(coast_noise(layer), coast_noise(layer + vec2(17.0, 31.0)),
			smoothstep(0.0, 1.0, fract(p.y)));
}

void fragment() {
	vec3 color = COLOR.rgb;
	if (wreckage > 0.0) {
		// A torn rail leaves a ragged gap. What is left around it is scraped dark.
		float ragged = coast_noise(vec2(UV2.x * 1.7, UV2.y * 9.0));
		if (torn > 0.5 && wreckage + 0.25 * ragged > 0.93) {
			discard;
		}
		color *= 1.0 - 0.62 * wreckage;
	}
	float d = distance(point, CAMERA_POSITION_WORLD);
	vec2 uv = point.xz + point.y * vec2(0.8, 0.4);
	float roughness = 0.86;
	float specular = 0.13;
	float metal = 0.0;
	if (pavement) {
		// On the right the road is wider in places by UV2.y.
		float edge_distance = abs(UV.x) - (UV.x > 0.0 ? UV2.y : 0.0);
		// UV.y matches the Finish enum in coastal_route.gd.
		float near_detail = 1.0 - smoothstep(8.0, 42.0, d);
		// Lateral offset and station follow the road through bends.
		vec2 lane_uv = vec2(UV.x, UV2.x);
		float worked = smoothstep(study.x - study_fade, study.x + study_fade, UV2.x)
				* (1.0 - smoothstep(study.y - study_fade, study.y + study_fade, UV2.x));
		// Take derivatives before branching so texture lookups stay defined.
		vec2 stone_uv = lane_uv / 2.0;
		vec2 stone_dx = dFdx(stone_uv);
		vec2 stone_dy = dFdy(stone_uv);
		vec3 across = dFdx(VERTEX) * stone_dy.y - dFdy(VERTEX) * stone_dx.y;
		vec3 along = dFdy(VERTEX) * stone_dx.x - dFdx(VERTEX) * stone_dy.x;
		if (UV.y > 5.5 && study.x >= 0.0) {
			// Radial joints between arch blocks. Runoff follows gravity across the face.
			float joint = abs(fract(UV2.x + 0.5) - 0.5);
			float block = hash_cell(vec2(floor(UV2.x), 17.0));
			float runoff = layers(vec2(UV.x * 2.5, point.y * 0.38));
			float stain = smoothstep(0.40, 0.76, runoff) * smoothstep(0.08, 0.95, UV2.y);
			float grain = layers(vec2(UV.x, point.y) * 8.0);
			color *= mix(vec3(0.59, 0.61, 0.64), vec3(0.86, 0.82, 0.76), block);
			color *= 0.84 + 0.31 * grain - 0.32 * stain;
			color *= 0.45 + 0.55 * smoothstep(0.006, 0.044, joint);
			color *= 0.56 + 0.44 * smoothstep(0.01, 0.16, UV2.y);
			color *= 1.0 - 0.28 * smoothstep(0.84, 1.0, UV2.y);
		} else if (UV.y > 4.5) {
			float weather = layers(uv * vec2(2.0, 0.65));
			color *= 0.57 + 0.48 * weather + 0.21 * layers(uv * 13.0);
		} else if (UV.y > 3.5) {
			// Precast panels, salt leaching from joints and soot along the arch.
			float seam = abs(mod(UV2.x + 2.0, 4.0) - 2.0);
			float joint = abs(fract(UV2.y * 0.83) - 0.5);
			float stain = layers(vec2(UV2.x * 1.8, point.y * 0.25));
			color *= 0.48 + 0.44 * stain + 0.28 * layers(uv * 7.0);
			if (study.x < 0.0) {
				color *= 0.62 + 0.38 * smoothstep(0.012, 0.068, min(seam, joint));
			} else {
				float panel = hash_cell(vec2(floor(UV2.x / 4.0), floor(UV2.y * 0.83 + 0.5)));
				color *= mix(vec3(0.79, 0.86, 0.96), vec3(1.09, 1.02, 0.90), panel);
				float leak = (1.0 - smoothstep(0.04, 0.56, seam)) * smoothstep(0.35, 0.68, stain);
				// Damp bays vary independently on each side, spanning multiple panel joints.
				vec2 wall = UV2 + vec2(71.0 * sign(UV.x), 0.0);
				float bay = layers(wall * vec2(0.083, 0.28));
				float wash = layers(wall * vec2(1.15, 0.23));
				float wet = smoothstep(0.47, 0.70, bay + 0.29 * (wash - 0.5));
				float salt = smoothstep(0.61, 0.79, wash) * (1.0 - wet);
				color *= mix(vec3(1.04, 0.99, 0.91), vec3(0.51, 0.62, 0.67), wet);
				color += vec3(0.075, 0.067, 0.050) * salt;
				float soot = smoothstep(3.0, 7.0, UV2.y);
				color *= 1.0 - leak * 0.43 - soot * 0.27;
				color *= 0.67 + 0.33 * smoothstep(0.012,0.068,min(seam,joint));
				// Guide strip above the concrete curb. Keep the existing amber safety rail.
				float trim = 1.0 - smoothstep(0.115, 0.14, abs(UV2.y - 1.62));
				color = mix(color, vec3(0.12, 0.26, 0.30) * (0.74 + stain), trim);
				color *= 0.58 + 0.42 * smoothstep(0.1, 1.05, UV2.y + stain * 0.24);
				roughness = 0.78 - leak * 0.24 - wet * 0.19;
			}
		} else if (UV.y > 2.5) {
			float fold = smoothstep(0.48, 0.76, point.y);
			color *= 0.51 + 0.83 * fold + 0.17 * coast_noise(uv * 12.0);
			if (worked > 0.0) {
				// Galvanised steel. Each sheet between two posts ages differently.
				float side = UV.x > 0.0 ? 3.0 : 7.0;
				float sheet = hash_cell(vec2(floor(UV2.x * 0.25), side));
				float streak = layers(vec2(UV2.x * 4.6 + side, UV2.y * 1.1 + sheet * 9.0));
				float post = 1.0 - smoothstep(0.0, 0.45, abs(mod(UV2.x + 2.0, 4.0) - 2.0));
				float low = 1.0 - smoothstep(0.40, 0.68, UV2.y);
				float rust = smoothstep(0.56, 0.84, streak + 0.12 * post + 0.16 * low - 0.04);
				float spangle = layers(vec2(UV2.x * 9.0 + side, UV2.y * 14.0));
				vec3 zinc = vec3(0.56, 0.58, 0.60) * (0.82 + 0.2 * sheet) * (0.9 + 0.2 * spangle);
				// The two crowns of the W profile catch the sky. The valley stays darker.
				float wave = cos((UV2.y - 0.46) / 0.34 * 12.566);
				zinc *= 0.86 + 0.16 * wave * smoothstep(0.44, 0.50, UV2.y);
				vec3 aged = mix(zinc, vec3(0.30, 0.165, 0.095) * (0.55 + 0.9 * streak), 0.45 * rust);
				aged *= 1.0 - 0.25 * low * streak;
				color = mix(color, aged, worked);
				metal = worked * (1.0 - rust) * 0.85;
				roughness = mix(roughness, 0.46 + 0.4 * rust + 0.1 * spangle, worked);
				specular = mix(specular, 0.5, worked);
			}
		} else if (UV.y > 1.5) {
			float chips = layers(uv * 31.0);
			float patch = layers(uv * 1.6);
			float coverage = smoothstep(0.49, 0.78, chips + patch * 0.55);
			color *= mix(0.90, 0.35 + coverage * 0.61, near_detail);
		} else if (UV.y > 0.5) {
			float drift = coast_noise(point.xz * 0.14) - 0.5;
			float lane = abs(mod(UV.x + half_width + drift * 0.33, 5.0) - 2.5);
			float wear = 1.0 - smoothstep(0.03, 0.54, abs(lane - 0.81));
			float grain = coast_noise(uv * 62.0) - 0.5;
			float detail = 0.25 * grain + 0.21 * (layers(uv * 5.0) - 0.5);
			color *= 0.87 + 0.27 * layers(uv * 0.54) + detail * near_detail;
			color *= 1.0 - 0.075 * wear * (0.8 + drift);
			if (worked > 0.0) {
				vec4 fine = textureGrad(road_detail, stone_uv, stone_dx, stone_dy);
				vec4 broad = textureGrad(road_detail, stone_uv.yx * 0.19 + 0.37,
						stone_dx.yx * 0.19, stone_dy.yx * 0.19);
				float close = worked * (1.0 - smoothstep(12.0, 60.0, d));
				// Pale stones of warm and cool rock sit in the darker binder.
				float chip = clamp((0.95 - fine.b) / 0.3, 0.0, 1.0);
				vec3 stone = mix(vec3(0.84, 0.92, 1.08), vec3(1.30, 1.10, 0.86), fine.a);
				vec3 paved = color * mix(vec3(1.0), mix(vec3(0.74), 1.42 * stone, chip), close);
				// Traffic drags lighter and darker runs along the lanes.
				float run = layers(lane_uv * vec2(1.3, 0.045)) - 0.5;
				paved *= 1.0 + 0.24 * run * worked;
				paved *= mix(vec3(1.0), vec3(1.08, 1.0, 0.9), worked * (broad.b - 0.55) * 1.4);
				// Dust and dry grit collect along both shoulders.
				float shoulder = smoothstep(half_width - 1.4, half_width - 0.1, edge_distance + 0.5 * (broad.a - 0.5));
				paved = mix(paved, vec3(0.34, 0.29, 0.22) * (0.7 + 0.5 * fine.b), 0.5 * shoulder * worked);
				// Tyres polish the wheel tracks. Loose grit stays between them.
				float polish = clamp(wear * (0.75 + drift), 0.0, 1.0);
				// Asphalt 02 supplies aggregate and tar seams. Break the repeat with a
				// broad mask and suppress fine contrast outside the foreground.
				vec2 scan_uv = stone_uv * 0.22;
				float scan = textureGrad(asphalt_scan, scan_uv, stone_dx * 0.22, stone_dy * 0.22).g;
				float aggregate = clamp((scan - 0.32) * 2.6, -0.70, 0.42);
				paved *= 1.0 + close * aggregate * (0.65 + 0.35 * run);
				// Two local resurfacing decals, with broken edges in road coordinates.
				vec2 repair = abs(lane_uv - vec2(-4.2, 209.0)) - vec2(1.75, 3.3);
				vec2 repair_b = abs(lane_uv - vec2(3.3, 263.0)) - vec2(1.4, 4.1);
				float border = min(max(repair.x, repair.y), max(repair_b.x, repair_b.y));
				float fill = 1.0 - smoothstep(-0.04, 0.06, border + 0.14 * (fine.b - 0.6));
				paved *= mix(vec3(1.0), vec3(0.70, 0.74, 0.79), fill);
				paved *= 1.0 - close * 0.24 * (1.0 - smoothstep(0.02, 0.095, abs(border)));
				color = mix(color, paved, worked);
				roughness = mix(roughness, 0.77 + 0.20 * fine.b - 0.13 * polish - 0.09 * fill, worked);
				specular = mix(specular, 0.19, worked);
				vec2 tilt = (fine.rg * 2.0 - 1.0) * 0.55 + (broad.rg * 2.0 - 1.0) * 0.2;
				NORMAL = normalize(NORMAL + close * (tilt.x * normalize(across)
						+ tilt.y * normalize(along)));
			}
		}
		if (UV.y > 0.5 && UV.y < 2.5) {
			float frozen = 0.0;
			for (int i = 0; i < 8; i++) {
				if (ice[i].y > 0.0) {
					frozen = max(frozen, smoothstep(ice[i].x - 6.0, ice[i].x + 14.0, UV2.x)
							* (1.0 - smoothstep(ice[i].y - 14.0, ice[i].y + 6.0, UV2.x)));
				}
			}
			for (int i = 0; i < 4; i++) {
				if (soaked[i].y > 0.0) {
					float water = smoothstep(soaked[i].x, soaked[i].x + 22.0, UV2.x)
							* (1.0 - smoothstep(soaked[i].y - 34.0, soaked[i].y, UV2.x));
					float pool = smoothstep(0.38, 0.62, layers(lane_uv * vec2(0.5, 0.21)));
					color *= 1.0 - water * (0.35 + 0.25 * pool);
					roughness = mix(roughness, mix(0.42, 0.06, pool), water);
					specular = mix(specular, 0.7, water);
				}
			}
			if (frozen > 0.0) {
				// Clear ice over dark asphalt, white where it is cracked, snow along the rails.
				float sheet = layers(vec2(UV.x * 0.35, UV2.x * 0.11));
				float cover = frozen * smoothstep(0.24, 0.44, sheet + 0.2 * frozen);
				float crack = 1.0 - smoothstep(0.01, 0.06, abs(layers(lane_uv * vec2(0.9, 0.5)) - 0.5));
				float powder = smoothstep(half_width - 2.6, half_width - 0.6, edge_distance + 2.4 * (sheet - 0.5));
				vec3 glaze = mix(vec3(0.30, 0.40, 0.49), vec3(0.62, 0.72, 0.80), sheet);
				glaze = mix(glaze, vec3(0.86, 0.92, 0.97), 0.55 * crack * near_detail);
				color = mix(color, glaze, 0.80 * cover);
				color = mix(color, vec3(0.72, 0.77, 0.84) * (0.85 + 0.3 * sheet), frozen * powder);
				// Snakes of powder run across the ice with the wind.
				float snake = layers(vec2(UV2.x * 0.16 - UV.x * 0.10 - powder_clock * 0.9, UV.x * 0.55 - powder_clock * 1.9));
				float blown = frozen * smoothstep(0.52, 0.74, snake) * step(0.01, powder_clock);
				color = mix(color, vec3(0.74, 0.79, 0.86), 0.62 * blown);
				powder = max(powder, 0.7 * blown);
				roughness = mix(roughness, 0.10, cover * (1.0 - powder));
				specular = mix(specular, 0.75, cover * (1.0 - powder));
			}
		}
		// Match the eight-metre pitch of the paired luminaires.
		float depth = min(UV2.x - tunnel.x, tunnel.y - UV2.x);
		if (UV.y > 0.5 && UV.y < 1.5) {
			color *= mix(1.0, 0.53, smoothstep(-8.0, 5.0, depth));
		}
		if (depth > 0.0 && UV.y < 4.5) {
			vec2 delta = vec2(mod(UV2.x+4.0,8.0)-4.0,abs(UV.x)-half_width*0.645);
			float pool = exp(-dot(delta,delta)*0.068);
			float ceiling = smoothstep(2.0,6.0,point.y);
			float halo = exp(-dot(delta,delta)*0.52)*ceiling;
			// Indirect bounce on the lining only. Leave asphalt and portal exposure alone.
			float bounce = UV.y > 3.5 && study.x >= 0.0 ? 0.055 : 0.0;
			EMISSION = smoothstep(0.0, 3.0, depth) * vec3(1.0,0.72,0.41) * (color * (0.12 + bounce + pool * 0.72) + 0.46 * halo);
		}
	} else if (UV.x > 3.5) {
		// Broad gullies remain visible after the smaller beds have faded.
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 weight = pow(abs(n), vec3(4.0));
		weight /= dot(weight, vec3(1.0));
		float beds = 1.0 - smoothstep(110.0, 510.0, d);
		float close = 1.0 - smoothstep(32.0, 105.0, d);
		float ravine = layers(point.xz * 0.058 + point.y * vec2(0.013, -0.009));
		float shelf = point.y + point.x * 0.19 + point.z * 0.09 + ravine * 5.0;
		float seam = coast_noise(vec2(shelf * 0.72, ravine * 3.0));
		color *= 0.58 + 0.78 * ravine + beds * 0.38 * (seam - 0.5);
		vec2 rock = vec2(point.x + 0.6 * point.z - shelf * 0.32, shelf);
		float joint = layers(rock * vec2(0.36, 0.078) + ravine * 1.5);
		float cleft = 1.0 - smoothstep(0.015, 0.085, abs(joint - 0.42));
		float chips = canopy_noise(point * 1.25);
		float bedding = layers(rock * vec2(0.58, 1.16) + vec2(joint, 2.4 * ravine));
		float flakes = smoothstep(0.29, 0.73, bedding + 0.38 * (chips - 0.5));
		color *= mix(1.0, 0.41 + 0.54 * joint + 0.45 * flakes - 0.29 * cleft, beds);
		float scrub = smoothstep(0.29, 0.65, n.y) * smoothstep(0.49, 0.63, joint + 0.2 * (chips - 0.5) + scrub_cover);
		color = mix(color, scrub_tint * (0.65 + chips), scrub * beds);
		if (bands > 0.0) {
			float layer = coast_noise(vec2(point.y * 0.42 + 1.6 * ravine, 3.0));
			float thin = coast_noise(vec2(point.y * 1.9 + ravine, 11.0));
			vec3 stripe = mix(vec3(0.66, 0.46, 0.40), vec3(1.28, 1.06, 0.84), 0.7 * layer + 0.3 * thin);
			color *= mix(vec3(1.0), stripe, bands * (1.0 - 0.7 * smoothstep(0.6, 0.95, n.y)));
		}
		float white = smoothstep(snow_line - 10.0, snow_line + 16.0, point.y + 26.0 * (ravine - 0.5));
		white *= smoothstep(0.42, 0.72, n.y + 0.25 * (chips - 0.5));
		color = mix(color, vec3(0.80, 0.85, 0.93) * (0.9 + 0.2 * chips), white);
		if (d < 105.0) {
			vec3 p = point * 2.6;
			float grain = dot(weight, vec3(coast_noise(p.yz), coast_noise(p.xz), coast_noise(p.xy)));
			color *= 1.0 + (grain - 0.5) * 0.34 * close;
			roughness -= grain * close * 0.14;
			vec3 bump = vec3(grain, chips, seam) - 0.5;
			vec3 tangent = bump - n * dot(n, bump);
			NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * tangent * (0.24 * close));
		}
		float haze = smoothstep(65.0, 840.0, d);
		color = mix(color, haze_tint, haze * 0.86);
		color *= mix(vec3(1.0), sky_fade(), 0.65 * haze);
	} else if (UV.x > 2.5) {
		vec2 slope = vec2(point.x + point.y * 0.55,point.y);
		float fold = layers(slope * vec2(0.082,0.022));
		color *= 0.61 + 1.12 * fold + 0.31 * layers(slope * 0.21);
		float cap = smoothstep(snow_line, snow_line + 70.0, point.y + 60.0 * (fold - 0.5));
		color = mix(color, vec3(0.82, 0.86, 0.94) * (0.72 + 0.5 * fold), cap);
		color = mix(color, ridge_haze, 0.45 * smoothstep(320.0, 1120.0, d));
		color *= mix(vec3(1.0), sky_fade(), 0.65);
	} else if (UV.x > 1.5) {
		// The surge breaks into small streaks and recedes over the rock shelf.
		float phase = wave_time * 1.62 + dot(point.xz, vec2(0.12, 0.28));
		float surge = 0.5 + 0.5 * sin(phase);
		float flow = 0.19 * sin(phase - UV.y * 2.4);
		float froth = layers(point.xz * vec2(0.85, 1.6) + vec2(flow, 0.26 * wave_time));
		float edge = UV.y + 0.43 * (0.5 - froth);
		if (edge > 0.54 + 0.37 * surge || froth < 0.23 + 0.22 * UV.y) {
			discard;
		}
		color = vec3(0.42, 0.62, 0.70) * sky_fade();
		EMISSION = sky_fade() * sky_fade() * vec3(0.87, 0.93, 1.0) * smoothstep(0.24,0.67,froth + 0.13 * surge);
	} else if (UV.x > 0.5) {
		float leaf = canopy_noise(point * 15.0);
		float clump = canopy_noise(point * 4.0);
		if (leaf + clump < 0.76 - smoothstep(30.0,85.0,d)*0.44) {
			discard;
		}
		color *= 0.37 + smoothstep(0.32,0.73,leaf)*0.50 + 0.22*clump;
		color += vec3(0.07,0.06,0.015)*smoothstep(0.55,0.85,leaf);
	} else {
		// Oblique beds cut across vertical fractures. Use both projections on ledges.
		vec2 face = vec2(point.x*0.63 + point.z,point.y + point.x*0.34);
		face.x -= face.y*0.47;
		face += 0.52 * layers(uv * 0.8);
		float seam = layers(face * vec2(1.05,0.23));
		float strata = layers(face * vec2(0.35,2.1));
		float edge = smoothstep(0.25,0.43,seam);
		float split = layers(face * vec2(4.6, 1.2));
		float ledge = smoothstep(0.44,0.48, split + 0.14 * strata);
		float close = 1.0 - smoothstep(24.0, 110.0, d);
		color *= 1.0 + close * 0.28 * (ledge - 0.60);
		color *= mix(vec3(0.78,0.83,0.92),vec3(1.14,1.02,0.91),strata);
		float grain = layers(uv * 10.0);
		color *= (0.30 + edge * 0.54 + seam * 0.23) * (0.49 + strata * 0.75);
		float fissures = 1.0 - smoothstep(0.008, 0.048, abs(seam + strata * 0.12 - 0.47));
		float relief = 0.52 + grain * 0.9 - 0.28 * fissures;
		color *= mix(relief, 0.96, smoothstep(20.0, 105.0, d));
		float moss = smoothstep(0.49,0.67,layers(uv * 0.37) - 0.18*seam + 0.2*(grain-0.5));
		color = mix(color,vec3(0.17,0.19,0.085)*(0.35+grain), moss);
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(color,vec3(0.0)),vec3(2.2));
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = metal;
}
