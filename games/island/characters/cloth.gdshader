// Clothes: one dyed fabric with a weave, plus the bands and buttons some garments carry, drawn from their rest position (UV2).
shader_type spatial;

uniform sampler2D weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int pattern = 0; // 0 plain, 1 happi, 2 panjabi, 3 kameez, 4 vest, 5 scarf, 6 rash guard, 7 trousers, 8 uniform shirt
uniform float roughness = 0.9;
instance uniform vec3 tint : source_color, instance_index(2) = vec3(0.3, 0.4, 0.55);
instance uniform vec3 trim : source_color, instance_index(3) = vec3(0.9, 0.86, 0.76);
// Nothing above this height of the body at rest is drawn: what a long top covers cannot come through it.
instance uniform float covered_from : instance_index(5) = 10.0;

float band(float d, float half_width) {
	float soft = max(fwidth(d), 0.0005);
	return 1.0 - smoothstep(half_width - soft, half_width + soft, abs(d));
}

uniform float view_fov = 0.0; // over 0 for the arms in first person, which are drawn like the gun
uniform float clip_scale = 1.0;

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
	vec3 colour = tint;
	float front = step(UV2.x, 5.0);
	float x = abs(UV2.x);
	float z = 1.0 - UV2.y;
	if (z > covered_from) {
		discard;
	}
	if (pattern == 1) {
		float edge = 0.014 + max(z - 1.08, 0.0) * 0.17;
		float inner = front * step(1.10, z) * (1.0 - smoothstep(edge - 0.018, edge - 0.016, x));
		colour = mix(colour, vec3(0.82, 0.80, 0.74), inner);
		colour = mix(colour, trim, front * step(0.70, z) * band(x - edge, 0.017));
		colour = mix(colour, trim * 0.55, band(z - 1.02, 0.028));
		float wave = sin((UV.x + UV.y) * 90.0) * 0.008;
		colour = mix(colour, trim, band(z - 0.775 + wave, 0.008));
	} else if (pattern == 2 || pattern == 3) {
		float placket = front * step(1.22, z) * band(UV2.x, 0.016);
		colour = mix(colour, colour * 0.72, placket);
		float buttons = front * step(1.23, z) * step(z, 1.47) * band(length(vec2(UV2.x, mod(z, 0.062) - 0.031)), 0.0058);
		colour = mix(colour, trim, buttons);
		float hem = pattern == 2 ? 0.525 : 0.55;
		float zig = abs(fract(UV2.x * 30.0) - 0.5) * 0.018;
		float stitch = band(z - hem - zig, 0.004) + band(z - hem - 0.030, 0.003);
		if (pattern == 3) {
			float yoke = front * step(1.27, z);
			float neckline = abs(length(vec2(UV2.x * 1.25, z - 1.50)) - 0.125);
			stitch += yoke * (band(neckline, 0.006) + band(neckline - 0.022 - zig * 0.6, 0.003));
		}
		colour = mix(colour, trim, clamp(stitch, 0.0, 1.0));
	} else if (pattern == 4) {
		float rows = step(1.05, z) * step(z, 1.30) * band(mod(z, 0.045) - 0.022, 0.008);
		colour *= 1.0 - rows * 0.35;
		colour = mix(colour, trim, front * band(z - 1.375, 0.016) * step(x, 0.085));
	} else if (pattern == 5) {
		float border = band(UV2.x - 0.09, 0.035) + band(UV2.x - 0.91, 0.035);
		float dots = band(length(fract(vec2(UV2.x * 6.0, z * 34.0)) - 0.5), 0.13);
		colour = mix(colour, trim, clamp(border + dots, 0.0, 1.0) * 0.85);
	} else if (pattern == 6) {
		colour = mix(colour, trim, band(x - 0.115, 0.014) * step(z, 1.34));
	} else if (pattern == 7) {
		// waistband, fly, pocket mouths and the seam above the hem
		float seams = band(z - 0.985, 0.002) + front * band(z - 0.93 - (x - 0.09) * 1.1, 0.0022) * step(0.07, x) * step(x, 0.16);
		seams += front * band(UV2.x - 0.014, 0.0018) * step(0.87, z) * step(z, 0.985) + band(z - 0.16, 0.002);
		colour *= (1.0 - clamp(seams, 0.0, 1.0) * 0.45) * (1.0 - step(0.985, z) * 0.12);
	} else if (pattern == 8) {
		// button placket, two flap pockets, shoulder seams and sleeve ends
		float seams = front * step(1.0, z) * band(x - 0.018, 0.0018);
		float flap = front * step(0.045, x) * step(x, 0.125) * step(1.33, z) * step(z, 1.365);
		seams += front * step(0.045, x) * step(x, 0.125) * (band(z - 1.33, 0.002) + band(z - 1.255, 0.002));
		seams += front * step(1.255, z) * step(z, 1.365) * (band(x - 0.045, 0.002) + band(x - 0.125, 0.002)) + band(x - 0.165, 0.0022) * step(1.25, z);
		colour *= (1.0 - clamp(seams, 0.0, 1.0) * 0.5) * (1.0 - flap * 0.15);
		float buttons = front * step(1.03, z) * step(z, 1.46) * band(length(vec2(UV2.x, mod(z, 0.085) - 0.04)), 0.0065);
		buttons += front * band(length(vec2(x - 0.085, z - 1.345)), 0.0065);
		colour = mix(colour, trim, clamp(buttons, 0.0, 1.0));
	}
	vec3 cloth = texture(weave, UV * 1.5).rgb;
	ALBEDO = colour * COLOR.r * (FRONT_FACING ? 1.0 : 0.5);
	AO = COLOR.r;
	ROUGHNESS = roughness;
	SPECULAR = 0.2;
	NORMAL_MAP = cloth;
	NORMAL_MAP_DEPTH = 0.7;
}
