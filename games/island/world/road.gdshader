shader_type spatial;
// Asphalt with worn paint, patches, cracks and dusty edges. UV is in metres: x across from the middle, y along.
global uniform float wetness;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 dust : source_color = vec3(0.46, 0.38, 0.28);
varying vec2 across;

float stripe(float x, float at, float half_width) {
	float soft = max(fwidth(x), 0.004);
	return 1.0 - smoothstep(half_width - soft, half_width + soft, abs(x - at));
}

void fragment() {
	vec2 p = UV;
	vec3 big = texture(noise_tex, p * vec2(0.09, 0.021)).rgb;
	vec3 mid = texture(noise_tex, p * 0.23).rgb;
	vec3 orm = texture(orm_tex, p * 0.36).rgb;
	vec3 col = texture(albedo_tex, p * 0.36).rgb * mix(0.72, 1.22, big.r);
	float tracks = exp(-pow((abs(abs(p.x) - 1.9) - 0.75) * 2.4, 2.0));     // smoother where tyres run
	col *= mix(1.0, 0.84, tracks);
	float crack = smoothstep(0.035, 0.0, abs(mid.g - 0.5)) * smoothstep(0.50, 0.66, big.g);
	col *= 1.0 - crack * 0.6;
	float dash = step(fract(p.y / 9.0), 0.42);
	float paint = max(stripe(p.x, 0.0, 0.07) * dash, stripe(abs(p.x), 3.15, 0.06));
	paint *= smoothstep(0.34, 0.52, mid.b * 0.5 + orm.g * 0.35 + big.b * 0.25) * 0.88;
	col = mix(col, vec3(0.80, 0.79, 0.74), paint);
	float side = smoothstep(2.9, 4.1, abs(p.x) + (mid.r - 0.5) * 1.6);
	col = mix(col, dust * mix(0.6, 1.1, mid.g), side * 0.85);
	float puddle = smoothstep(0.54, 0.62, big.b * 0.6 + mid.r * 0.4) * wetness;
	ALBEDO = col * mix(1.0, 0.55, wetness);
	NORMAL_MAP = texture(normal_tex, p * 0.36).xyz;
	NORMAL_MAP_DEPTH = mix(1.0, 0.05, puddle);
	ROUGHNESS = mix(mix(orm.g * mix(1.0, 0.86, tracks), 0.38, wetness * 0.8), 0.03, puddle);
	SPECULAR = 0.4;
}
