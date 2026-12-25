shader_type spatial;
render_mode unshaded, cull_disabled;
// Draws a tree's plain colour or its normals as seen by the baking camera.
#include "res://nature/common.gdshaderinc"

uniform sampler2DArray atlas : source_color, filter_linear_mipmap, repeat_enable;
uniform bool wood = false;
uniform bool normals = false;

varying vec3 local;
varying float upward;

void vertex() {
	local = VERTEX;
	upward = NORMAL.y;
}

// The viewport stores sRGB, so the normal is bent the other way first.
vec3 to_linear(vec3 v) {
	return mix(v / 12.92, pow((v + 0.055) / 1.055, vec3(2.4)), step(0.04045, v));
}

void fragment() {
	vec4 tex = texture(atlas, vec3(UV, round(UV2.x)));
	if (UV2.x < FIRST_BARK - 0.5 && tex.a < 0.45) {
		discard;
	}
	vec3 normal = normalize(NORMAL);
	if (!FRONT_FACING && !wood) {
		normal = -normal;
	}
	if (normals) {
		ALBEDO = to_linear(normal * 0.5 + 0.5);
	} else if (wood) {
		ALBEDO = bark_color(tex.rgb, UV2, COLOR, local, upward, 0.5);
	} else {
		ALBEDO = leaf_color(tex.rgb, UV2, COLOR);
	}
}
