shader_type spatial;
#include "res://zones/port/yard/baked_shade.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform float wetness;
uniform float always_wet = 0.28;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float macro = texture(noise_tex, world.xz * 0.021).r;
	float mid = texture(noise_tex, world.zx * 0.09).g;
	// two rotated samples hide the texture repeat
	vec2 uv_b = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * UV * 0.63;
	float blend = smoothstep(0.42, 0.58, mid);
	vec3 base = mix(texture(albedo_tex, UV).rgb, texture(albedo_tex, uv_b).rgb, blend);
	vec3 orm = mix(texture(orm_tex, UV).rgb, texture(orm_tex, uv_b).rgb, blend);
	vec4 n = mix(texture(normal_tex, UV), texture(normal_tex, uv_b), blend);

	float height = macro * 0.72 + mid * 0.2 + dot(base, vec3(0.333)) * 0.35;
	float level = mix(0.2, 0.66, max(wetness, always_wet));
	float puddle = 1.0 - smoothstep(level - 0.035, level, height);
	float damp = 1.0 - smoothstep(level, level + 0.16, height);

	ALBEDO = base * mix(0.8, 1.15, mid) * mix(1.0, 0.5, max(damp, puddle));
	n.xy = mix(n.xy, vec2(0.5), puddle);
	NORMAL_MAP = n.xyz;
	AO = mix(orm.r, 1.0, puddle) * open_sky(UV2);
	ROUGHNESS = mix(mix(orm.g, 0.42, damp * 0.8), 0.03, puddle);
	METALLIC = 0.0;
	AO_LIGHT_AFFECT = 0.15;
}
