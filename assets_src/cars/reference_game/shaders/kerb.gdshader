shader_type spatial;
void fragment() {
	float s = step(0.5, fract(UV.y / 3.0));
	ALBEDO = mix(vec3(0.62, 0.02, 0.02), vec3(0.82), s);
	ROUGHNESS = 0.7;
}
