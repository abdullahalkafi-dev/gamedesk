// Hair ribbons: strands cut out of each ribbon, with a stretched highlight.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool solid = false;
instance uniform vec3 hair : source_color, instance_index(1) = vec3(0.10, 0.07, 0.05);

void fragment() {
	vec4 s = texture(strands, solid ? UV * vec2(2.0, 0.8) : UV);
	ALPHA = solid ? 1.0 : s.a;
	ALPHA_SCISSOR_THRESHOLD = solid ? 0.0 : 0.30;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(strands, 0));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float streak = solid ? mix(0.75, s.r, s.a) : s.r;
	ALBEDO = hair * COLOR.r * (0.35 + 1.05 * streak);
	ROUGHNESS = 0.46 + (1.0 - streak) * 0.2;
	SPECULAR = 0.25;
	ANISOTROPY = 0.6;
	ANISOTROPY_FLOW = vec2(1.0, 0.0);
	BACKLIGHT = hair * 0.25;
}
