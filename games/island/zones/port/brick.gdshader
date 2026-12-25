shader_type spatial;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 p = UV * vec2(8.0, 27.0);
	p.x += floor(p.y) * 0.5;
	vec2 f = fract(p);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float mortar = 1.0 - smoothstep(0.045, 0.09, edge);
	float variation = texture(noise_tex, floor(p) * 0.079).r;
	vec3 brick = mix(vec3(0.25, 0.075, 0.045), vec3(0.55, 0.23, 0.13), variation);
	ALBEDO = mix(brick, vec3(0.34, 0.32, 0.26), mortar) * mix(0.7, 1.3, texture(albedo_tex, UV).r);
	ROUGHNESS = 0.86;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	AO = COLOR.r;
}
