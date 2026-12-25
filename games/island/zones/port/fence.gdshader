shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

void fragment() {
	vec2 grid = UV * 7.0;
	float a = abs(fract(grid.x + grid.y) - 0.5);
	float b = abs(fract(grid.x - grid.y) - 0.5);
	ALBEDO = vec3(0.28, 0.31, 0.29);
	METALLIC = 0.35;
	ROUGHNESS = 0.65;
	ALPHA = 1.0 - smoothstep(0.035, 0.065, min(a, b));
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
