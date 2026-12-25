shader_type spatial;
uniform sampler2D paint_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 paint : source_color = vec3(0.5);
uniform float rust = 0.36;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 flat_pos = vec2(world.x + world.z, world.y);
	float patches = texture(noise_tex, flat_pos * vec2(0.31, 0.19) + world.xz * 0.013).r;
	float fine = texture(noise_tex, flat_pos * vec2(2.3, 1.3)).g;
	float streaks = texture(noise_tex, flat_pos * vec2(1.3, 0.05)).b;
	float wear = patches * 0.47 + fine * 0.42 + streaks * 0.24 + COLOR.g * 0.2;
	float rust_mask = smoothstep(0.02, 0.13, wear - (1.0 - rust * 0.67));
	float stain = smoothstep(-0.2, 0.08, wear - (1.0 - rust * 0.67));
	vec3 scratch = texture(paint_tex, UV * 0.8).rgb;
	float shade = clamp(dot(scratch, vec3(0.333)) / 0.075, 0.58, 1.58);
	vec3 painted = paint * mix(1.0, shade, 0.45) * mix(0.77, 1.18, patches);
	painted = mix(painted, painted * vec3(0.62, 0.50, 0.42), stain * 0.66);
	vec3 rusty = texture(rust_tex, UV * 0.9).rgb * vec3(0.72, 0.53, 0.4);
	ALBEDO = mix(painted, rusty, rust_mask);
	NORMAL_MAP = mix(texture(paint_normal, UV * 0.8).rgb, texture(rust_normal, UV * 0.9).rgb, rust_mask);
	NORMAL_MAP_DEPTH = 0.65;
	ROUGHNESS = mix(0.37 + 0.22 * fine, 0.89, rust_mask);
	METALLIC = 0.10 * (1.0 - rust_mask);
	AO = COLOR.r;
}
