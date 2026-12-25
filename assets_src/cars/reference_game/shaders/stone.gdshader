shader_type spatial;
// Rocks and bark, with optional snow on top.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D bumps : repeat_enable, filter_linear_mipmap, hint_normal;
uniform vec3 tint : source_color = vec3(0.45);
uniform float snow = 0.0;
uniform float scale = 0.35;
varying vec3 world;
varying vec3 wn;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 k = pow(abs(normalize(wn)), vec3(4.0));
	k /= k.x + k.y + k.z;
	float n = texture(grain, world.zy * scale).r * k.x + texture(grain, world.xz * scale).r * k.y + texture(grain, world.xy * scale).r * k.z;
	float m = texture(grain, world.xz * 0.11 + world.y * 0.07).r;
	vec3 col = tint * mix(0.45, 1.35, n) * mix(0.8, 1.15, m);
	float white = snow * smoothstep(0.35, 0.62, normalize(wn).y + (n - 0.5) * 0.5);
	ALBEDO = mix(col, vec3(0.88, 0.92, 0.97), white);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
