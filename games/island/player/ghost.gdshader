shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;
// A person as mist: brightest at the outline, fading towards the feet.
uniform vec3 tint : source_color = vec3(0.62, 0.86, 0.95);
varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.7);
	float wave = 0.85 + 0.15 * sin(height * 9.0 - TIME * 2.4);
	ALBEDO = tint * (0.75 + rim * 0.9) * wave;
	ALPHA = clamp(0.30 + rim * 0.75, 0.0, 0.92) * smoothstep(-0.05, 0.75, height) * wave;
}
