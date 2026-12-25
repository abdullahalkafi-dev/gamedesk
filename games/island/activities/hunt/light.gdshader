shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// A column of light that only ghosts see.
uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.55);

void fragment() {
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float stripe = 0.75 + 0.25 * sin(UV.x * 38.0 + TIME * 1.3) * sin(UV.x * 17.0 - TIME);
	ALBEDO = tint * stripe * 1.4;
	ALPHA = pow(rim, 1.6) * pow(UV.y, 1.5) * 0.55;
}
