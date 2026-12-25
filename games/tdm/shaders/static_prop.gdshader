shader_type spatial;
#include "res://shaders/baked_light.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness_scale = 1.0;
uniform float metallic_scale = 1.0;
uniform float occlusion = 1.0;
uniform vec3 glow = vec3(0.0);

void fragment() {
	vec4 n = texture(normal_tex, UV);
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = texture(albedo_tex, UV).rgb * tint;
	NORMAL_MAP = n.xyz;
	AO = mix(1.0, orm.r, occlusion);
	ROUGHNESS = orm.g * roughness_scale;
	METALLIC = orm.b * metallic_scale;
	EMISSION = glow;
	IRRADIANCE = baked_light(UV2, unpack_bump(n, 1.0), TANGENT, BINORMAL, NORMAL, VIEW_MATRIX);
}
