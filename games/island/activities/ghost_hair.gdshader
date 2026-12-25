// Strands of wet black hair that stir a little. Red in the vertex colour runs from root to tip, green is the shade.
shader_type spatial;
render_mode cull_disabled;

void vertex() {
	float loose = COLOR.r * COLOR.r;
	VERTEX.x += sin(TIME * 1.1 + VERTEX.y * 9.0 + VERTEX.z * 23.0 + COLOR.g * 11.0) * 0.009 * loose;
	VERTEX.z += sin(TIME * 0.8 + VERTEX.y * 7.0 + VERTEX.x * 19.0 + COLOR.g * 7.0) * 0.007 * loose;
}

void fragment() {
	ALBEDO = vec3(0.007, 0.006, 0.007) * COLOR.g;
	ROUGHNESS = 0.34;
	SPECULAR = 0.22;
}
