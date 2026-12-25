shader_type spatial;
// Every part of a vehicle in one surface: the colour, metal and roughness come with the vertices, and each
// vehicle gives its own paint, so that all of one kind are drawn together.
render_mode cull_disabled;

instance uniform vec4 paint : source_color = vec4(0.5, 0.5, 0.5, 1.0);

void fragment() {
	// alpha 0 marks what is painted
	ALBEDO = COLOR.a < 0.5 ? paint.rgb : pow(COLOR.rgb, vec3(2.2));
	METALLIC = UV2.x;
	ROUGHNESS = UV2.y;
}
