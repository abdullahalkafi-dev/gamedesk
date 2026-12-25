shader_type spatial;
#include "res://zones/port/yard/baked_shade.gdshaderinc"

// Paint over steel: scratches from the paint texture, rust that gathers near the ground and in patches.
uniform sampler2D paint_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 paint : source_color = vec3(0.5);
uniform float rust = 0.5;
uniform float base_height = 3.0;    // the ground of the port

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 flat_pos = vec2(world.x + world.z, world.y);
	float patches = texture(noise_tex, flat_pos * vec2(0.31, 0.19) + world.xz * 0.013).r;
	float fine = texture(noise_tex, flat_pos * vec2(2.3, 1.3)).g;
	float streaks = texture(noise_tex, vec2(flat_pos.x * 1.3, flat_pos.y * 0.05)).b;
	float ground = 1.0 - smoothstep(0.0, 0.7, world.y - base_height);
	float wear = patches * 0.42 + fine * 0.42 + streaks * 0.26 + ground * 0.16;
	float rust_mask = smoothstep(0.02, 0.1, wear - (1.0 - rust * 0.62));
	float stain = smoothstep(-0.2, 0.05, wear - (1.0 - rust * 0.62));

	vec3 scratch = texture(paint_tex, UV * 0.8).rgb;
	float shade = clamp(dot(scratch, vec3(0.333)) / 0.075, 0.55, 1.6);
	vec3 painted = paint * mix(1.0, shade, 0.55) * mix(0.82, 1.12, patches);
	painted = mix(painted, painted * vec3(0.62, 0.5, 0.42), stain * 0.75);
	painted *= 1.0 - 0.45 * ground * fine;
	vec3 rusty = texture(rust_tex, UV * 0.9).rgb;
	rusty = mix(vec3(dot(rusty, vec3(0.3, 0.5, 0.2))), rusty, 0.8) * vec3(0.62, 0.42, 0.3);

	vec4 n_paint = texture(paint_normal, UV * 0.8);
	vec4 n_rust = texture(rust_normal, UV * 0.9);
	vec4 n = mix(n_paint, n_rust, rust_mask);

	ALBEDO = mix(painted, rusty, rust_mask);
	NORMAL_MAP = n.xyz;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = mix(0.36 + 0.22 * fine + 0.2 * stain, 0.88, rust_mask);
	METALLIC = 0.0;
	SPECULAR = 0.5;
	AO = open_sky(UV2);
	AO_LIGHT_AFFECT = 0.15;
}
