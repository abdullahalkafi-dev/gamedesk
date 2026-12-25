shader_type spatial;
// Still water in ponds, channels and baths: two slow ripple layers, clearer when seen from above.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 colour : source_color = vec3(0.05, 0.12, 0.1);
uniform float clear = 0.7;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 slope(vec2 p) {
	float a = texture(noise_tex, p).g;
	return vec2(texture(noise_tex, p + vec2(0.012, 0.0)).g - a, texture(noise_tex, p + vec2(0.0, 0.012)).g - a);
}

void fragment() {
	vec2 s = slope(world.xz * 0.23 + TIME * 0.011) + slope(world.xz * 0.51 - TIME * 0.017);
	NORMAL = normalize((VIEW_MATRIX * vec4(-s.x * 0.9, 1.0, -s.y * 0.9, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = colour;
	ALPHA = mix(1.0, clear, facing);
	ROUGHNESS = 0.04;
	SPECULAR = 0.6;
}
