shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cloth : source_color, filter_linear_mipmap, repeat_enable;

void fragment() {
	vec4 c = texture(cloth, UV * 0.34);
	ALBEDO = c.rgb;
	ROUGHNESS = 0.95;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	BACKLIGHT = c.rgb * 0.5;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
