shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, shadows_disabled, fog_disabled;
// The shaft of light of a searchlight in the night air: brightest at the lamp, gone at the far end.
uniform float strength = 0.09;

varying float along;

void vertex() {
	along = VERTEX.y / 34.0 + 0.5;
}

void fragment() {
	float side = pow(abs(dot(NORMAL, VIEW)), 1.5);
	ALBEDO = vec3(0.55, 0.65, 0.85) * strength * side * pow(1.0 - along, 1.4);
}
