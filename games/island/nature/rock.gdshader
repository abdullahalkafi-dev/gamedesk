shader_type spatial;
// Stone seen from three sides without unwrapping, with moss on top.
// Vertex colour: R shade, G how much moss.
#include "res://nature/common.gdshaderinc"

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scale = 0.42;

varying vec3 world;
varying vec3 world_normal;
varying flat float away;
varying flat vec4 instance_tint;

void vertex() {
	away = distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	instance_tint = INSTANCE_CUSTOM;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	// Copies outside their distance band cost no pixels at all.
	if (away < fade_in.x || away > fade_out.y) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (faded(away, FRAGCOORD.xy)) {
		discard;
	}
	vec3 n = normalize(world_normal);
	vec3 weight = pow(abs(n), vec3(4.0));
	weight /= weight.x + weight.y + weight.z;
	vec3 p = world * scale;
	vec3 color = texture(albedo_map, p.zy).rgb * weight.x + texture(albedo_map, p.xz).rgb * weight.y + texture(albedo_map, p.xy).rgb * weight.z;
	vec3 arm = texture(arm_map, p.zy).rgb * weight.x + texture(arm_map, p.xz).rgb * weight.y + texture(arm_map, p.xy).rgb * weight.z;
	// Each side's bumps are laid onto the surface normal.
	vec2 bx = texture(normal_map, p.zy).rg * 2.0 - 1.0;
	vec2 by = texture(normal_map, p.xz).rg * 2.0 - 1.0;
	vec2 bz = texture(normal_map, p.xy).rg * 2.0 - 1.0;
	vec3 bumped = normalize(n + vec3(0.0, bx.y, bx.x) * weight.x + vec3(by.x, 0.0, -by.y) * weight.y + vec3(bz.x, bz.y, 0.0) * weight.z);

	color = mix(color, vec3(dot(color, vec3(0.3, 0.55, 0.15))), 0.55) * 1.4;
	vec3 moss = texture(moss_map, world.xz * 0.9).rgb * vec3(0.5, 0.75, 0.28);
	float grain = dot(color, vec3(0.33));
	float cover = smoothstep(0.35, 0.75, bumped.y * 0.8 + COLOR.g * 0.65 - 0.4 + (0.22 - grain) * 1.2) * step(0.05, COLOR.g);
	color = mix(color, moss, cover);
	color *= mix(vec3(1.0), instance_tint.rgb, instance_tint.a);

	NORMAL = normalize(mat3(VIEW_MATRIX) * bumped);
	ALBEDO = color * mix(1.0, COLOR.r, 0.6) * (1.0 - 0.35 * wetness);
	AO = COLOR.r * arm.r;
	ROUGHNESS = mix(mix(arm.g, 0.95, cover), 0.35, wetness);
	SPECULAR = 0.3;
}
