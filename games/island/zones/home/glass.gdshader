shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Thin window glass: almost clear, more of a mirror at a flat angle.

void fragment() {
	float flat_angle = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	ALBEDO = vec3(0.55, 0.68, 0.72);
	ROUGHNESS = 0.05;
	METALLIC = 0.2;
	ALPHA = 0.07 + 0.4 * flat_angle;
}
