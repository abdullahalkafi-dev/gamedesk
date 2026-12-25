shader_type spatial;
// The relics' one material: a painted atlas. Vertex colour R = baked occlusion.
// ORM map: R = glow, G = roughness, B = metal.
uniform sampler2D colour_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float normal_strength = 0.8;
uniform float glow = 1.6;

void fragment() {
	vec3 col = texture(colour_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = col * mix(0.6, 1.0, COLOR.r);
	NORMAL_MAP = texture(normal_tex, UV).xyz;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = col * orm.r * glow;
}
