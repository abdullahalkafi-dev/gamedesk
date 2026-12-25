// Rain water left in the low places of the quay: a dark, glossy patch with a ragged edge.
shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float standing = 1.0;      // 1 is rain water, 0 an old oil stain
global uniform float wetness;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ragged = texture(noise_tex, world.xz * 0.23).r * 0.9 + texture(noise_tex, world.xz * 0.71).g * 0.35;
	float inside = 1.0 - length(UV) - (ragged - 0.55) * (1.0 - 0.3 * wetness);
	float water = smoothstep(0.08, 0.2, inside) * standing;
	float damp = smoothstep(-0.16, 0.1, inside);
	ALBEDO = mix(vec3(0.11, 0.105, 0.095), vec3(0.045, 0.055, 0.052), water);
	ROUGHNESS = mix(0.45, 0.03, water);
	METALLIC = 0.25 * water;
	ALPHA = max(damp * mix(0.55, 0.42, standing), water * 0.86);
}
