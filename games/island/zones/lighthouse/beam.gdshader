shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, shadows_disabled, fog_disabled;
// The shaft of light: bright at the lamp, gone at its far end, soft at its sides.
global uniform float night;
uniform float reach = 260.0;

varying float along;

void vertex() {
	along = clamp(0.5 - VERTEX.y / reach, 0.0, 1.0);
}

void fragment() {
	float soft = pow(abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = vec3(1.0, 0.9, 0.68) * night * soft * pow(1.0 - along, 1.6) * 0.32;
}
