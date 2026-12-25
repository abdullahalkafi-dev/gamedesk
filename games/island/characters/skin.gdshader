// Skin: the painted face colours times the chosen tone, with blotches, pores and light passing under the surface.
shader_type spatial;

uniform sampler2D mottle : filter_linear_mipmap, repeat_enable;
uniform sampler2D pores : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec3 skin : source_color, instance_index(0) = vec3(0.77, 0.58, 0.47);

void fragment() {
	vec3 soft = texture(mottle, UV * 0.45).rgb;
	float fine = texture(mottle, UV * 2.3).b;
	vec3 tone = skin * COLOR.rgb;
	tone *= 1.0 + (soft.r - 0.5) * vec3(0.10, 0.20, 0.20) + (soft.g - 0.5) * vec3(0.03, -0.03, -0.05);
	ALBEDO = tone * (1.0 - smoothstep(0.78, 0.92, fine) * 0.10);
	ROUGHNESS = 0.50 + (soft.g - 0.5) * 0.18;
	SPECULAR = 0.35;
	NORMAL_MAP = texture(pores, UV * 1.6).rgb;
	NORMAL_MAP_DEPTH = 0.40;
	SSS_STRENGTH = 0.30;
}
