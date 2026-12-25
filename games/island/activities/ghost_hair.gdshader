// Strands of wet black hair that stir a little. Red in the vertex colour runs from root to tip, green is the shade.
shader_type spatial;
render_mode cull_disabled;

instance uniform float flung = 0.0;       // the hair flies off her face when she screams

void vertex() {
	float face = flung * smoothstep(0.02, 0.06, VERTEX.z) * smoothstep(1.40, 1.48, VERTEX.y) * (1.0 - smoothstep(1.68, 1.74, VERTEX.y));
	float side = VERTEX.x - 0.008;
	VERTEX.x += clamp(side / 0.02, -1.0, 1.0) * face * max(0.07 - abs(side), 0.0) * 0.7;
	float loose = COLOR.r * COLOR.r;
	VERTEX.x += sin(TIME * 1.1 + VERTEX.y * 9.0 + VERTEX.z * 23.0 + COLOR.g * 11.0) * 0.009 * loose;
	VERTEX.z += sin(TIME * 0.8 + VERTEX.y * 7.0 + VERTEX.x * 19.0 + COLOR.g * 7.0) * 0.007 * loose;
}

void fragment() {
	ALBEDO = vec3(0.007, 0.006, 0.007) * COLOR.g;
	ROUGHNESS = 0.34;
	SPECULAR = 0.22;
}
