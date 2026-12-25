// Clothes: one dyed fabric. Weave from a picture; folds, hems, seams, pockets and buttons are drawn from the rest
// position (UV2: across, +10 behind, and height) and raised so that the light catches them.
shader_type spatial;

uniform sampler2D weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shades : filter_linear_mipmap, repeat_enable;
uniform int pattern = 0; // 0 plain, 1 happi, 2 panjabi, 3 kameez, 4 vest, 5 scarf, 6 rash guard, 7 trousers, 8 uniform shirt, 9 T-shirt, 10 halter top, 11 bomber, 12 shorts, 13 socks
uniform float roughness = 0.9;
uniform float sheen = 0.15;
uniform float hem = -9.0;  // height of the lower edge
uniform float cuff = 9.0;  // metres along the arm where the sleeve ends
instance uniform vec3 tint : source_color, instance_index(2) = vec3(0.3, 0.4, 0.55);
instance uniform vec3 trim : source_color, instance_index(3) = vec3(0.9, 0.86, 0.76);
// Nothing above this height of the body at rest is drawn: what a long top covers cannot come through it.
instance uniform float covered_from : instance_index(5) = 10.0;

uniform float view_fov = 0.0; // over 0 for the arms in first person, which are drawn like the gun
uniform float clip_scale = 1.0;

float band(float d, float half_width) {
	float soft = max(fwidth(d), 0.0005);
	return 1.0 - smoothstep(half_width - soft, half_width + soft, abs(d));
}

float near(float d, float wide) {
	return exp(-d * d / (wide * wide));
}

void vertex() {
	if (view_fov > 0.0) {
		float aspect = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
		float focal = 1.0 / tan(radians(view_fov) * 0.5);
		PROJECTION_MATRIX[1][1] = focal * sign(PROJECTION_MATRIX[1][1]);
		PROJECTION_MATRIX[0][0] = focal / aspect * sign(PROJECTION_MATRIX[0][0]);
		Z_CLIP_SCALE = clip_scale;
	}
}

void fragment() {
	float front = step(UV2.x, 5.0);
	float across = UV2.x > 5.0 ? UV2.x - 10.0 : UV2.x;
	float z = 1.0 - UV2.y;
	float shade = COLOR.r;
	if (pattern == 10) {  // the halter top is cut out of a layer on the skin
		front = step(0.47, COLOR.g);
		shade = 1.0;
		float side = abs(UV2.x);
		float edge = 0.046 + clamp(1.455 - z, 0.0, 0.2) * 0.85 + smoothstep(1.36, 1.325, z) * 0.2;
		bool collar_ring = z > 1.462 && z < 1.515 && side < 0.09;
		bool breast = front > 0.5 && z <= 1.465 && side < edge;
		bool band_behind = front < 0.5 && z < 1.245 + 0.075 * smoothstep(0.10, 0.125, side);
		if (z < hem || !(collar_ring || breast || band_behind)) {
			discard;
		}
	}
	float x = abs(across);
	if (z > covered_from) {
		discard;
	}
	vec3 colour = tint;
	float relief = 0.0;  // metres out of the surface
	float stitch = 0.0;  // sewn lines, a little darker

	// folds where the cloth bunches: elbows, armpits, waist, knees, above the hems and between the legs
	vec3 rough_1 = texture(shades, vec2(across, z) * 1.7).rgb;
	float wobble = texture(shades, vec2(across, z) * 0.25).g * 8.0;
	float deep = smoothstep(0.35, 0.65, texture(shades, vec2(z, across) * 0.3).g);  // no two folds alike
	float arm = dot(vec2(x - 0.184, z - 1.426), vec2(0.707, -0.707));
	float on_arm = smoothstep(0.17, 0.22, x) * step(1.0, z);
	float elbow = near(arm - 0.29, 0.05) * on_arm;
	float knee = near(z - 0.50, 0.05) * step(z, 0.8);
	float folds = sin(arm * 170.0 + wobble + across * 25.0) * elbow;
	folds += sin((x - z) * 150.0 + wobble) * near(length(vec2(x - 0.16, z - 1.31)), 0.06);
	folds += 0.7 * sin(z * 160.0 + wobble + across * 40.0) * near(z - 1.08, 0.045) * (1.0 - on_arm);
	folds += sin(z * 150.0 + wobble + x * 30.0) * knee;
	folds += 0.8 * sin(z * 175.0 + wobble + across * 25.0) * near(z - hem - 0.10, 0.04) * step(z, 0.4);
	folds += 0.8 * sin((z + x * 0.9) * 180.0 + wobble) * near(length(vec2(x - 0.05, z - 0.87)), 0.065);
	relief += 0.0022 * folds * deep;
	// hems and cuffs: a doubled edge with a row of stitches
	relief += 0.0014 * band(z - hem - 0.014, 0.013);
	stitch += band(z - hem - 0.024, 0.0011);
	relief += 0.0012 * band(arm - cuff + 0.012, 0.012) * on_arm;
	stitch += band(arm - cuff + 0.023, 0.0011) * on_arm;

	if (pattern == 1) {
		float edge = 0.014 + max(z - 1.08, 0.0) * 0.17;
		float inner = front * step(1.10, z) * (1.0 - smoothstep(edge - 0.018, edge - 0.016, x));
		colour = mix(colour, vec3(0.82, 0.80, 0.74), inner);
		float lapel = front * step(0.70, z) * band(x - edge, 0.017);
		colour = mix(colour, trim, lapel);
		colour = mix(colour, trim * 0.55, band(z - 1.02, 0.028));
		relief += 0.002 * lapel + 0.0025 * band(z - 1.02, 0.028);
		float wave = sin((UV.x + UV.y) * 90.0) * 0.008;
		colour = mix(colour, trim, band(z - 0.775 + wave, 0.008));
	} else if (pattern == 2 || pattern == 3) {
		float placket = front * step(1.22, z) * band(across, 0.016);
		colour = mix(colour, colour * 0.85, placket);
		relief += 0.0016 * placket;
		float button = front * step(1.23, z) * step(z, 1.47) * band(length(vec2(across, mod(z, 0.062) - 0.031)), 0.0058);
		colour = mix(colour, trim, button);
		relief += 0.0022 * button;
		float zig = abs(fract(across * 30.0) - 0.5) * 0.018;
		float embroidery = band(z - hem - 0.025 - zig, 0.004) + band(z - hem - 0.055, 0.003);
		if (pattern == 3) {
			float yoke = front * step(1.27, z);
			float neckline = abs(length(vec2(across * 1.25, z - 1.50)) - 0.125);
			embroidery += yoke * (band(neckline, 0.006) + band(neckline - 0.022 - zig * 0.6, 0.003));
		}
		colour = mix(colour, trim, clamp(embroidery, 0.0, 1.0));
		relief += 0.0009 * clamp(embroidery, 0.0, 1.0);
	} else if (pattern == 4) {
		float rows = step(1.05, z) * step(z, 1.30) * band(mod(z, 0.045) - 0.022, 0.008);
		colour *= 1.0 - rows * 0.25;
		relief += 0.0025 * rows;
		colour = mix(colour, trim, front * band(z - 1.375, 0.016) * step(x, 0.085));
	} else if (pattern == 5) {
		float border = band(UV2.x - 0.09, 0.035) + band(UV2.x - 0.91, 0.035);
		float dots = band(length(fract(vec2(UV2.x * 6.0, z * 34.0)) - 0.5), 0.13);
		colour = mix(colour, trim, clamp(border + dots, 0.0, 1.0) * 0.85);
	} else if (pattern == 6) {
		colour = mix(colour, trim, band(x - 0.115, 0.014) * step(z, 1.34));
		stitch += band(x - 0.132, 0.0011) * step(z, 1.34);
	} else if (pattern == 7) {
		float waist = step(0.985, z);
		relief += 0.0018 * waist + 0.0022 * step(0.982, z) * band(mod(across, 0.085) - 0.04, 0.007);
		stitch += band(z - 0.985, 0.0014) + band(z - 1.02, 0.001);
		// fly, slanted front pockets and patch pockets behind
		float fly = front * step(0.87, z) * step(z, 0.985);
		relief += 0.0012 * fly * band(across - 0.008, 0.012);
		stitch += fly * band(across - 0.022, 0.0012);
		float mouth = front * band(z - 0.93 - (x - 0.09) * 1.1, 0.0022) * step(0.07, x) * step(x, 0.16);
		relief += 0.002 * mouth;
		stitch += mouth;
		vec2 pocket = vec2(x - 0.082, z - 0.875);
		float low = 0.052 - 0.014 * (1.0 - min(abs(pocket.x) / 0.045, 1.0));
		float patch_ = (1.0 - front) * step(abs(pocket.x), 0.045) * step(pocket.y, 0.05) * step(-low, pocket.y);
		relief += 0.0018 * patch_;
		stitch += patch_ * (1.0 - step(abs(pocket.x), 0.040) * step(pocket.y, 0.043) * step(-low + 0.006, pocket.y));
		// a pressed crease down the leg
		relief += 0.0016 * band(x - 0.108, 0.005) * step(z, 0.76) * step(hem + 0.03, z) * (1.0 - knee);
	} else if (pattern == 8) {
		float placket = front * step(1.0, z) * band(across, 0.018);
		relief += 0.0014 * placket;
		stitch += front * step(1.0, z) * band(x - 0.018, 0.0014);
		float pocket = front * step(0.045, x) * step(x, 0.125) * step(1.255, z) * step(z, 1.365);
		float flap = pocket * step(1.33, z);
		relief += 0.0014 * pocket + 0.0018 * flap;
		stitch += front * step(0.045, x) * step(x, 0.125) * (band(z - 1.33, 0.002) + band(z - 1.255, 0.002));
		stitch += front * step(1.255, z) * step(z, 1.365) * (band(x - 0.045, 0.002) + band(x - 0.125, 0.002));
		stitch += band(x - 0.165, 0.0022) * step(1.25, z);
		// two collar points
		float collar = front * step(1.455 - (x - 0.02) * 0.5, z) * step(x, 0.085) * step(0.012, x) * step(z, 1.52);
		relief += 0.003 * collar;
		float button = front * step(1.03, z) * step(z, 1.44) * band(length(vec2(across, mod(z, 0.085) - 0.04)), 0.0065);
		button += front * band(length(vec2(x - 0.085, z - 1.345)), 0.0065);
		colour = mix(colour, trim, clamp(button, 0.0, 1.0));
		relief += 0.0025 * clamp(button, 0.0, 1.0);
	} else if (pattern == 9) {
		// darker raglan shoulders and sleeves, piped, with a ribbed collar and sleeve ends in the trim colour
		float raglan = x - 0.075 - (1.48 - z) * 0.55;
		float shoulder = step(0.0, raglan) * step(1.27, z);
		float whole = step(fwidth(UV2.x), 0.5);  // no lines where front and back meet
		colour *= 1.0 - 0.45 * shoulder;
		colour = mix(colour, trim, 0.6 * band(raglan, 0.003) * step(1.27, z) * whole);
		float rib = (band(arm - cuff + 0.012, 0.01) * on_arm + step(1.502, z) * step(x, 0.09)) * whole;
		colour = mix(colour, trim, clamp(rib, 0.0, 1.0));
		relief += 0.001 * clamp(rib, 0.0, 1.0);
	} else if (pattern == 10) {
		// halter top: a hem band under the ribs, a zip, seams round where the sheet has its opening, small red marks
		float whole = step(fwidth(UV2.x), 0.5);
		float hem_band = band(z - hem - 0.018, 0.015);
		relief += 0.0016 * hem_band;
		stitch += band(z - hem - 0.035, 0.001) + band(z - hem - 0.004, 0.001);
		vec2 drop = vec2(across, (z - 1.352) * (z > 1.352 ? 0.62 : 1.0));
		float outline = length(drop) - 0.028;
		relief += 0.0016 * front * band(outline, 0.003);
		stitch += front * band(outline - 0.007, 0.001);
		float zip = front * band(across, 0.0022) * step(z, 1.31) * step(hem, z);
		colour = mix(colour, vec3(0.18), zip * step(0.5, fract(z * 220.0)));
		relief += 0.0008 * zip;
		float seam = band(x - 0.040 - (1.47 - z) * 0.55, 0.0016) * step(z, 1.47) * step(1.21, z);
		relief += 0.001 * seam;
		float red = front * (seam * step(1.375, z) + band(outline - 0.001, 0.0012) * step(z, 1.34));
		red += band(z - 1.510, 0.0022) * step(x, 0.05) * front;
		red += front * band(z - hem - 0.018, 0.004) * step(0.072, x) * step(x, 0.095);
		colour = mix(colour, trim, clamp(red * whole, 0.0, 1.0));
	} else if (pattern == 11) {
		// piping round the sleeves and the lower edge, ribbed rolled ends and a patch
		float whole = step(fwidth(UV2.x), 0.5);
		float lines = (band(arm - 0.215, 0.0032) + band(arm - 0.345, 0.0045)) * on_arm;
		lines += band(z - 1.108, 0.003) * step(x, 0.15) * (1.0 - front);
		float patch_ = front * step(abs(arm - 0.280), 0.016) * step(0.2, x) * (1.0 - step(abs(arm - 0.280), 0.009));
		colour = mix(colour, trim, clamp(lines * whole + patch_, 0.0, 1.0));
		relief += 0.0016 * sin(arm * 900.0) * step(0.355, arm) * on_arm + 0.001 * lines;
	} else if (pattern == 12) {
		float waist = step(0.985, z);
		relief += 0.0018 * waist;
		stitch += band(z - 0.985, 0.0014) + front * band(across - 0.012, 0.0012) * step(0.86, z);
		float mouth = front * band(z - 0.945 - (x - 0.09) * 1.1, 0.0022) * step(0.06, x) * step(x, 0.16);
		stitch += mouth;
		relief += 0.002 * mouth;
		stitch += step(0.155, x) * (band(z - 0.865, 0.0016) + band(z - 0.782, 0.0016));
		colour = mix(colour, trim, step(0.19, x) * band(z - 0.858, 0.004));
		colour = mix(colour, trim, 0.8 * front * band(z - hem - 0.030, 0.0018) * step(0.13, x));
	} else if (pattern == 13) {
		// ribbed socks with a band at the top
		float top_band = band(z - 0.450, 0.014);
		colour = mix(colour, colour * 0.4, top_band);
		relief += 0.0012 * top_band + 0.0004 * sin(across * 900.0);
	}

	// dye is never even, threads differ, and cloth fades where it rubs
	vec3 rough_2 = texture(shades, UV * 2.3).rgb;
	float wear = max(knee, elbow) * (0.4 + rough_2.g) + 0.6 * band(z - hem - 0.014, 0.013);
	colour *= 1.0 + (rough_1.r - 0.5) * 0.14 + (rough_2.b - 0.5) * 0.16;
	colour = mix(colour, vec3(dot(colour, vec3(0.3, 0.6, 0.1))) * 1.35 + 0.02, clamp(wear, 0.0, 1.0) * 0.14 * (pattern >= 10 ? 0.15 : 1.0));
	if (fwidth(UV2.x) >= 0.5) {  // where front and back meet there is no true place across
		stitch = 0.0;
		relief = 0.0;
	}
	colour *= 1.0 - clamp(stitch, 0.0, 1.0) * 0.3;
	relief -= 0.0006 * clamp(stitch, 0.0, 1.0);

	vec3 by_x = dFdx(VERTEX);
	vec3 by_y = dFdy(VERTEX);
	vec3 side_x = cross(by_y, NORMAL);
	vec3 side_y = cross(NORMAL, by_x);
	float area = dot(by_x, side_x);
	vec3 slope = sign(area) * (dFdx(relief) * side_x + dFdy(relief) * side_y);
	NORMAL = normalize(abs(area) * NORMAL - slope);
	ALBEDO = colour * shade * (FRONT_FACING ? 1.0 : 0.5);
	AO = shade;
	ROUGHNESS = roughness;
	SPECULAR = 0.15;
	RIM = sheen;
	RIM_TINT = 0.8;
	NORMAL_MAP = texture(weave, UV * 1.5).rgb;
	NORMAL_MAP_DEPTH = 1.0;
}
