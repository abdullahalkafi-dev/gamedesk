shader_type spatial;
// Trunks and limbs up close: bark photo or painted stem with its normal map, moss on old flat places.
// Vertex colour: R crown shade, G sway. UV2: atlas layer, tint.
#include "res://nature/common.gdshaderinc"

uniform sampler2DArray atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normals : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float moss = 0.5;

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
	// Copies outside their distance band cost no pixels at all.
	if (away < fade_in.x || away > fade_out.y) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (faded(away, FRAGCOORD.xy)) {
		discard;
	}
	float layer = round(UV2.x);
	vec3 tex = vec3(1.0);
	// Fruit and coconuts use the plain white layer.
	if (layer < FIRST_BARK + 6.5) {
		tex = texture(atlas, vec3(UV, layer)).rgb;
		NORMAL_MAP = texture(normals, vec3(UV, layer - FIRST_BARK)).rgb;
		NORMAL_MAP_DEPTH = 1.6;
	}
	vec3 color = bark_color(tex, UV2, COLOR, local, upward, moss);
	color *= mix(vec3(1.0), instance_tint.rgb, instance_tint.a);
	ALBEDO = color * (1.0 - 0.3 * wetness);
	AO = COLOR.r;
	ROUGHNESS = mix(0.93, 0.45, wetness);
	SPECULAR = 0.25;
}
