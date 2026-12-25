shader_type spatial;
// A door curtain that stirs in the wind; its top edge stays still.
global uniform vec2 wind;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float low = 1.0 - smoothstep(0.0, 2.6, VERTEX.y - 0.4);
	VERTEX.z += sin(TIME * 1.7 + world.x * 2.3 + world.z) * 0.035 * length(wind) * low;
}

void fragment() {
	ALBEDO = texture(picture, UV).rgb;
	ROUGHNESS = 0.95;
}
