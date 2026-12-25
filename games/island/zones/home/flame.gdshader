shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// One tongue of fire on a cone: it sways, breaks up towards the tip and fades at the edges.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float phase = 0.0;

varying float height;

void vertex() {
	height = clamp(VERTEX.y / 0.9 + 0.5, 0.0, 1.0);
	VERTEX.x += sin(TIME * 5.1 + phase + height * 3.0) * 0.09 * height;
	VERTEX.z += cos(TIME * 4.3 + phase * 2.0 + height * 4.0) * 0.09 * height;
}

void fragment() {
	float n = texture(noise_tex, UV * vec2(1.0, 0.7) + vec2(phase, TIME * 0.9)).g;
	float edge = pow(abs(dot(NORMAL, VIEW)), 1.6);
	float body = smoothstep(height * 0.75, height * 0.75 + 0.2, n) * edge;
	ALBEDO = mix(vec3(1.0, 0.62, 0.16), vec3(0.85, 0.12, 0.02), height) * body * (1.6 - height);
}
