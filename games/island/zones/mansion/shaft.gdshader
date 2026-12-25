shader_type spatial;
// A shaft of moon light through a window. UV.y runs from the window to the floor. It shows at night only.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
global uniform float night;
uniform vec3 tint : source_color = vec3(0.34, 0.47, 0.75);
uniform float strength = 0.06;

void fragment() {
	float edge = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x);
	float along = (1.0 - UV.y) * smoothstep(0.0, 0.08, UV.y);
	float dust = 0.8 + 0.2 * sin(UV.x * 23.0 + TIME * 0.15) * sin(UV.x * 9.0 - TIME * 0.1);
	float near_camera = smoothstep(0.4, 2.5, -VERTEX.z);
	ALBEDO = tint;
	ALPHA = strength * edge * along * dust * near_camera * night;
}
