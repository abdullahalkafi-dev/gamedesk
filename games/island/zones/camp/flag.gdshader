shader_type spatial;
render_mode cull_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap;

void vertex() {
	float wave = sin(UV.x * 9.0 - TIME * 4.0 + UV.y * 2.0) * 0.16 + sin(UV.x * 15.0 - TIME * 6.3) * 0.05;
	VERTEX.z += wave * UV.x;
	VERTEX.y -= UV.x * UV.x * 0.18;
	NORMAL = normalize(vec3(-cos(UV.x * 9.0 - TIME * 4.0 + UV.y * 2.0) * 0.6 * UV.x, 0.0, 1.0));
}

void fragment() {
	ALBEDO = texture(picture, UV).rgb;
	ROUGHNESS = 0.8;
	BACKLIGHT = ALBEDO * 0.4;
}
