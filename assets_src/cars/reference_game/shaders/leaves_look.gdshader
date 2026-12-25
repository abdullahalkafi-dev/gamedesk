shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaf : source_color, repeat_disable, filter_linear_mipmap;
uniform bool flake = false;
void vertex() { VERTEX.y += (UV.x - 0.5) * (UV.x - 0.5) * 0.7; }
void fragment() {
	vec4 t = flake ? vec4(1.0, 1.0, 1.0, 1.0 - step(0.5, length(UV - 0.5))) : texture(leaf, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALBEDO = t.rgb * COLOR.rgb;
	BACKLIGHT = ALBEDO * 0.5;
	EMISSION = flake ? vec3(0.12) : vec3(0.0);
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
