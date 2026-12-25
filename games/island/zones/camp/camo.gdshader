shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cloth : source_color, filter_linear_mipmap, repeat_enable;

void fragment() {
	vec4 c = texture(cloth, UV * 0.85);
	// the cords of the net show between the patches
	vec2 cord = abs(fract(UV * 5.0) - 0.5);
	float net = step(0.47, max(cord.x, cord.y));
	ALBEDO = mix(vec3(0.02, 0.025, 0.015), c.rgb, c.a);
	ROUGHNESS = 0.95;
	ALPHA = max(c.a, net);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	BACKLIGHT = c.rgb * 0.5;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
