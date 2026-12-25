shader_type spatial;
// Trunks and limbs up close: bark photo or painted stem with its normal map, moss on old flat places.
// Vertex colour: R crown shade, G sway. UV2: atlas layer, tint.
#include "res://nature/common.gdshaderinc"

uniform sampler2DArray atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normals : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float moss = 0.5;

const float FIRST_BARK = 24.0;

varying flat float away;
varying flat vec4 instance_tint;
varying vec3 local;
varying float upward;

void vertex() {
	away = distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	instance_tint = INSTANCE_CUSTOM;
	local = VERTEX;
	upward = NORMAL.y;
	VERTEX = sway(VERTEX, COLOR, MODEL_MATRIX, TIME);
}

void fragment() {
	if (faded(away, FRAGCOORD.xy)) {
		discard;
	}
	float layer = round(UV2.x);
	vec3 color = vec3(1.0);
	// Fruit and coconuts use the plain white layer.
	if (layer < FIRST_BARK + 6.5) {
		color = texture(atlas, vec3(UV, layer)).rgb * (layer < FIRST_BARK + 0.5 ? 0.75 : 1.0);
		NORMAL_MAP = texture(normals, vec3(UV, layer - FIRST_BARK)).rgb;
		NORMAL_MAP_DEPTH = 1.6;
	}
	color *= TINTS[int(round(UV2.y))] * mix(vec3(1.0), instance_tint.rgb, instance_tint.a);
	float patches = sin(local.x * 5.3 + sin(local.y * 3.1) * 2.0) * sin(local.z * 4.7 + local.y * 2.3);
	float green = moss * smoothstep(0.15, 0.75, patches + upward * 0.6) * smoothstep(3.0, 0.2, local.y);
	color = mix(color, vec3(0.055, 0.085, 0.02), green);
	ALBEDO = color * mix(1.0, COLOR.r, 0.55) * (1.0 - 0.3 * wetness);
	AO = COLOR.r;
	ROUGHNESS = mix(0.93, 0.45, wetness);
	SPECULAR = 0.25;
}
