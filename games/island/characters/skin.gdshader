// Skin: the painted picture as a difference from the chosen tone, with blotches, pores and light passing under the surface.
shader_type spatial;

uniform sampler2D face : filter_linear_mipmap_anisotropic;
uniform sampler2D mottle : filter_linear_mipmap, repeat_enable;
uniform sampler2D pores : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec3 skin : source_color, instance_index(0) = vec3(0.77, 0.58, 0.47);

uniform float view_fov = 0.0; // over 0 for the arms in first person, which are drawn like the gun
uniform float clip_scale = 1.0;
uniform float lip_colour = 1.0;
// 1 on the made-up face: UV2 then says where a point lies on it (metres across, 1 - metres up from the eyes)
instance uniform float makeup : instance_index(6) = 0.0;

void vertex() {
	if (view_fov > 0.0) {
		float aspect = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
		float focal = 1.0 / tan(radians(view_fov) * 0.5);
		PROJECTION_MATRIX[1][1] = focal * sign(PROJECTION_MATRIX[1][1]);
		PROJECTION_MATRIX[0][0] = focal / aspect * sign(PROJECTION_MATRIX[0][0]);
		Z_CLIP_SCALE = clip_scale;
	}
}

// how far a point of the picture is inside a soft oval (the face lies on its side: chin to the right)
float oval(vec2 at, vec2 middle, vec2 size) {
	return 1.0 - smoothstep(0.35, 1.0, length((at - middle) / size));
}

// the made-up face's mouth: the height of the line between the lips and half their width
const float MOUTH = -0.0570;
const float LIP_HALF = 0.0195;

// 1 near the line through a, b and c, fading over width
float stroke(vec2 p, vec2 a, vec2 b, vec2 c, float width) {
	vec2 from = p.x < b.x ? a : b;
	vec2 to = p.x < b.x ? b : c;
	float t = clamp(dot(p - from, to - from) / dot(to - from, to - from), 0.0, 1.0);
	return 1.0 - smoothstep(0.4, 1.0, distance(p, mix(from, to, t)) / width);
}

vec3 made_up(vec3 tone, vec2 p) {
	// soft shading beside the nose, under its tip and under the lip, light on the bridge and chin
	tone *= mix(vec3(1.0), vec3(0.87, 0.77, 0.73), 0.3 * oval(p, vec2(0.0095, -0.018), vec2(0.0065, 0.024)));
	tone *= mix(vec3(1.0), vec3(0.82, 0.68, 0.64), 0.7 * oval(p, vec2(0.0, -0.0445), vec2(0.011, 0.005)));
	tone *= mix(vec3(1.0), vec3(0.84, 0.74, 0.70), 0.8 * oval(p, vec2(0.0, -0.0775), vec2(0.015, 0.0055)));
	tone *= 1.0 + 0.10 * oval(p, vec2(0.0, -0.022), vec2(0.006, 0.022)) + 0.08 * oval(p, vec2(0.0, -0.087), vec2(0.011, 0.008));
	// blush high on the cheeks
	tone *= mix(vec3(1.0), vec3(1.06, 0.84, 0.77), 0.5 * oval(p, vec2(0.046, -0.024), vec2(0.026, 0.015)));
	// warm lids, brows and the upper lid line with its wing
	tone *= mix(vec3(1.0), vec3(0.86, 0.66, 0.55), 0.6 * oval(p, vec2(0.036, 0.0045), vec2(0.022, 0.010)));
	float brow = stroke(p, vec2(0.012, 0.0062), vec2(0.035, 0.0090), vec2(0.053, 0.0064), mix(0.0028, 0.0010, smoothstep(0.012, 0.053, p.x)));
	tone = mix(tone, vec3(0.09, 0.045, 0.028), 0.6 * brow);
	float liner = stroke(p, vec2(0.018, 0.0004), vec2(0.032, 0.0040), vec2(0.045, 0.0022), 0.0018);
	liner = max(liner, stroke(p, vec2(0.040, 0.0028), vec2(0.046, 0.0028), vec2(0.0520, 0.0052), 0.0013));
	return mix(tone, vec3(0.035, 0.016, 0.012), 0.8 * liner);
}

// rose red lips: a bow above, a full curve below, darker where they meet
vec3 lipstick(vec3 colour, vec2 p) {
	float wide = clamp(1.0 - pow(p.x / LIP_HALF, 2.0), 0.0, 1.0);
	float mouth = MOUTH + 0.0006 * smoothstep(0.008, LIP_HALF, p.x);
	float above = 0.0076 * pow(wide, 0.8) - 0.0015 * exp(-pow(p.x / 0.0032, 2.0));
	float below = 0.0100 * pow(wide, 0.7);
	float lips = smoothstep(-0.0014, 0.0012, mouth + above - p.y) * smoothstep(-0.0016, 0.0016, p.y - mouth + below) * step(0.001, wide);
	vec3 rose = mix(vec3(0.46, 0.062, 0.050), vec3(0.58, 0.100, 0.075), oval(p, vec2(0.0, MOUTH - 0.0055), vec2(0.011, 0.0045)));
	rose *= 1.0 - 0.4 * (1.0 - smoothstep(0.0, 0.0018, abs(p.y - mouth))) * wide;
	return mix(colour, rose, 0.92 * lips);
}

void fragment() {
	vec3 painted = pow(texture(face, UV).rgb / 0.72, vec3(2.2));
	painted = max(mix(vec3(dot(painted, vec3(0.3, 0.6, 0.1))), painted, 1.25), vec3(0.0));
	vec3 soft = texture(mottle, UV * 2.0).rgb;
	vec3 tone = skin * COLOR.rgb * painted;
	tone *= 1.0 + (soft.r - 0.5) * vec3(0.06, 0.12, 0.12);
	// colour in the lips and cheeks, and a little shade under the cheekbones
	vec2 pair = vec2(UV.x, 0.5165 - abs(UV.y - 0.5165)); // both sides of the face at once
	tone *= mix(vec3(1.0), vec3(0.93, 0.66, 0.68), oval(UV, vec2(0.906, 0.516), vec2(0.017, 0.034)) * lip_colour);
	tone *= mix(vec3(1.0), vec3(1.03, 0.86, 0.84), oval(pair, vec2(0.866, 0.455), vec2(0.028, 0.032)));
	tone *= 1.0 - 0.12 * oval(pair, vec2(0.893, 0.447), vec2(0.022, 0.026));
	vec2 place = vec2(abs(UV2.x), 1.0 - UV2.y);
	if (makeup > 0.5) {
		tone = made_up(mix(tone, skin * COLOR.rgb * dot(painted, vec3(0.3, 0.6, 0.1)), 0.35), place) * vec3(1.02, 0.96, 0.89);
	}
	// pale tones are taken down and warmed, or full sun turns them white
	float pale = smoothstep(0.12, 0.45, dot(tone, vec3(0.3, 0.6, 0.1)));
	ALBEDO = clamp(tone * 0.86 * mix(vec3(1.0), vec3(0.75, 0.62, 0.55), pale), 0.0, 1.0);
	if (makeup > 0.5) {
		ALBEDO = lipstick(ALBEDO, place);
	}
	ROUGHNESS = 0.52 + 0.1 * pale + (soft.g - 0.5) * 0.18;
	SPECULAR = 0.35 - 0.12 * pale;
	NORMAL_MAP = texture(pores, UV * 9.0).rgb;
	NORMAL_MAP_DEPTH = 0.30;
	SSS_STRENGTH = 0.25;
	if (makeup > 0.5) {
		// smoother skin, and a gloss on the lips
		NORMAL_MAP_DEPTH = 0.12;
		SPECULAR *= 0.6;
		SSS_STRENGTH = 0.45;
		BACKLIGHT = vec3(0.15, 0.085, 0.06);     // a warm glow when the sun is behind
		ROUGHNESS -= 0.06 * oval(place, vec2(0.0, MOUTH - 0.006), vec2(0.018, 0.006));
	}
}
