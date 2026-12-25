shader_type spatial;
global uniform float night;
uniform float strength = 7.0;

void fragment() {
	ALBEDO = vec3(0.67, 0.61, 0.48);
	ROUGHNESS = 0.4;
	EMISSION = vec3(1.0, 0.87, 0.64) * mix(0.07, 1.0, night) * strength;
}
