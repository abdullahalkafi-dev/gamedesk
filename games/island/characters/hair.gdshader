// Hair cards: strands cut out by the picture's alpha, dyed with the chosen colour, with a stretched highlight.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D strands : filter_linear_mipmap_anisotropic;
instance uniform vec3 hair : source_color, instance_index(1) = vec3(0.10, 0.07, 0.05);
// Under a cap or hat: nothing above height x + y * forward (metres of the body at rest) is drawn.
// z: the height above which the fringe in front of the forehead goes too.
instance uniform vec3 cover : instance_index(4) = vec3(10.0, 0.0, 10.0);
uniform float tip = -9.0; // height of the lowest ends at rest, which are cut unevenly
uniform float warm = 0.0; // 1 for hair that shall not turn blue under an open sky

// one even value for every narrow lock across the picture
float lock(float x) {
	float i = floor(x);
	float a = fract(sin(i * 91.7) * 4375.5);
	float b = fract(sin((i + 1.0) * 91.7) * 4375.5);
	return mix(a, b, smoothstep(0.0, 1.0, x - i));
}

void fragment() {
	float height = 1.0 - UV2.y;
	if (height > cover.x + cover.y * UV2.x || (UV2.x > 0.052 && height > cover.z)) {
		discard;
	}
	vec4 s = texture(strands, UV);
	float wide = lock(UV.x * 55.0 + UV2.x * 40.0);
	float fine = lock(UV.x * 240.0 + UV2.x * 170.0 + sin(height * 30.0) * 1.5);
	float ends = height - tip - 0.11 * wide - 0.05 * fine;
	// half from a blurred level, so the hairline fades into the skin
	ALPHA = smoothstep(0.04, 0.85, mix(s.a, texture(strands, UV, 2.5).a, 0.45)) * smoothstep(0.0, 0.025, ends);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float light = s.r / 0.45;
	// locks of different shade, lighter towards long ends, and a broken ring of shine round the crown
	float shade = 0.72 + 0.34 * wide + 0.3 * fine;
	float long_ends = tip > 0.0 ? 1.0 - smoothstep(tip, tip + 0.4, height) : 0.0;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float ring = exp(-pow((up - 0.42 - 0.12 * (fine - 0.5)) / 0.13, 2.0));
	ALBEDO = hair * (0.25 + 0.85 * light) * shade * (1.0 + 0.3 * long_ends) + (hair * 0.9 + 0.015) * ring * (0.3 + fine) * 0.45;
	ROUGHNESS = 0.4 + 0.2 * fine;
	SPECULAR = 0.3;
	ANISOTROPY = 0.6;
	ALBEDO *= mix(vec3(1.0), vec3(1.07, 0.97, 0.90), warm);
	SPECULAR = mix(SPECULAR, 0.08, warm);
	ROUGHNESS += 0.12 * warm;
	AO = 1.0 - 0.35 * warm;
	BACKLIGHT = hair * 0.3;
}
