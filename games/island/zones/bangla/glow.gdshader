shader_type spatial;
// Windows, bulbs and paper lanterns: dull by day, lit at night.
global uniform float night;
uniform vec3 color : source_color = vec3(1.0, 0.7, 0.4);
uniform float night_energy = 3.0;

void fragment() {
	ALBEDO = color * 0.3;
	ROUGHNESS = 0.35;
	EMISSION = color * (0.03 + night * night_energy);
}
