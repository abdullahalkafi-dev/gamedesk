shader_type spatial;
render_mode cull_disabled;
// A far tree: one square that turns to the camera and shows the baked picture of the side seen.
#include "res://nature/common.gdshaderinc"

global uniform float night;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_map : filter_linear_mipmap, repeat_disable;
uniform float backlight = 0.55;

const float VIEWS = 8.0;
const float CELL = 256.0;

varying flat float away;
varying flat float view;
varying flat vec4 instance_tint;

void vertex() {
	away = distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	instance_tint = INSTANCE_CUSTOM;
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, 1.0)).xyz;
	vec2 toward = normalize(eye.xz + vec2(0.0, 0.00001));
	view = mod(round(atan(toward.x, toward.y) / TAU * VIEWS), VIEWS);
	vec3 right = vec3(toward.y, 0.0, -toward.x);
	VERTEX = right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	NORMAL = vec3(toward.x, 0.0, toward.y);
	TANGENT = right;
	BINORMAL = vec3(0.0, 1.0, 0.0);
	if (away < fade_in.x || away > fade_out.y) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (faded(away, FRAGCOORD.xy)) {
		discard;
	}
	vec2 cells = vec2(textureSize(albedo_map, 0)) / CELL;
	vec2 uv = (vec2(UV2.x + view, UV2.y) + clamp(UV, 0.004, 0.996)) / cells;
	vec2 dx = dFdx(UV * CELL);
	vec2 dy = dFdy(UV * CELL);
	// Gradients of the picture itself, so the jump between views picks no wrong mip level.
	vec4 tex = textureGrad(albedo_map, uv, dFdx(UV) / cells, dFdy(UV) / cells);
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = tex.a * (1.0 + mip * 0.22);
	ALPHA_SCISSOR_THRESHOLD = 0.45;

	vec3 color = tex.rgb * 0.87 * mix(vec3(1.0), instance_tint.rgb, instance_tint.a) * (1.0 - 0.22 * wetness);
	vec3 n = textureGrad(normal_map, uv, dFdx(UV) / cells, dFdy(UV) / cells).rgb * 2.0 - 1.0;
	NORMAL = normalize(TANGENT * n.x + BINORMAL * n.y + NORMAL * n.z);
	ALBEDO = color;
	AO = 0.8;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	BACKLIGHT = color * backlight * mix(0.75, 1.1, COLOR.r);
	EMISSION = color * vec3(0.09, 0.042, 0.035) * COLOR.r * (1.0 - night * 0.93);
}
