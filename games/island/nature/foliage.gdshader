shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Leaves and blossoms (and, on the lighter level, the wood): picture cards with rounded crown normals.
// Vertex colour: R crown shade, G sway, B flutter, A random. UV2: atlas layer, tint.
#include "res://nature/common.gdshaderinc"

uniform sampler2DArray atlas : source_color, filter_linear_mipmap, repeat_enable;
global uniform float night;

uniform float backlight = 0.55;
// Rise and fall of things that float on water, in metres.
uniform float bob = 0.0;
const float TEXELS = 512.0;

varying flat float away;
varying flat vec4 instance_tint;

void vertex() {
	away = distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	instance_tint = INSTANCE_CUSTOM;
	VERTEX = sway(VERTEX, COLOR, MODEL_MATRIX, TIME);
	// Copies outside their distance band cost no pixels at all.
	if (away < fade_in.x || away > fade_out.y) {
		VERTEX = vec3(0.0);
	}
	VERTEX.y += bob * sin(TIME * 1.4 + MODEL_MATRIX[3].x * 2.1 + MODEL_MATRIX[3].z * 1.7 + VERTEX.x * 1.3);
}

void fragment() {
	if (faded(away, FRAGCOORD.xy)) {
		discard;
	}
	bool wood = UV2.x > FIRST_BARK - 0.5;
	// Cards seen edge-on would show as thin flat slivers, so they are left out.
	float facing = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
	if (!wood && facing < 0.13) {
		discard;
	}
	vec2 uv = wood ? UV : clamp(UV, 0.003, 0.997);
	vec4 tex = texture(atlas, vec3(uv, round(UV2.x)));
	// Small mip levels lose coverage; this keeps distant crowns as full as close ones.
	vec2 dx = dFdx(UV * TEXELS);
	vec2 dy = dFdy(UV * TEXELS);
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	// The palm frond's gaps are its shape, so it gets less.
	ALPHA = tex.a * (1.0 + mip * (abs(UV2.x - 8.0) < 0.5 ? 0.1 : 0.28));
	ALPHA_SCISSOR_THRESHOLD = 0.45;

	float shade = COLOR.r;
	bool blossom = UV2.x < BLOSSOM_END;
	vec3 color = leaf_color(tex.rgb, UV2, COLOR) * (1.0 - 0.22 * wetness);
	color *= mix(vec3(1.0), instance_tint.rgb, instance_tint.a);
	if (blossom) {
		// Petals pass light around, so their shaded side stays warm and not sky blue.
		EMISSION = color * vec3(0.17, 0.08, 0.065) * shade * (1.0 - night * 0.93);
	}
	ALBEDO = color;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(0.82, 0.55, wetness);
	SPECULAR = 0.2;
	BACKLIGHT = wood ? vec3(0.0) : color * backlight * (blossom ? 1.4 : 1.0) * mix(0.4, 1.0, shade);
	// Back faces keep the crown's rounded normal instead of the flipped one.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
