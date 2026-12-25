shader_type spatial;
// The glass of the lamps: nearly clear in front, brighter at the edges.
render_mode blend_mix, depth_draw_never, cull_disabled;

void fragment() {
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = vec3(0.75, 0.86, 0.84);
	ROUGHNESS = 0.04;
	SPECULAR = 0.8;
	ALPHA = 0.1 + edge * 0.45;
}
