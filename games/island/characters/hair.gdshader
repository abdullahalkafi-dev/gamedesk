// Hair cards: strands cut out by the picture's alpha, dyed with the chosen colour, with a stretched highlight.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D strands : filter_linear_mipmap_anisotropic;
instance uniform vec3 hair : source_color, instance_index(1) = vec3(0.10, 0.07, 0.05);

void fragment() {
	vec4 s = texture(strands, UV);
	// half from a blurred level, so the hairline fades into the skin
	ALPHA = smoothstep(0.04, 0.85, mix(s.a, texture(strands, UV, 2.5).a, 0.45));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float light = s.r / 0.45;
	ALBEDO = hair * (0.25 + 0.85 * light);
	ROUGHNESS = 0.48;
	SPECULAR = 0.3;
	ANISOTROPY = 0.5;
	BACKLIGHT = hair * 0.2;
}
