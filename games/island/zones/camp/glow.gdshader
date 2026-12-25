shader_type spatial;
// Lamps, lit windows and screens. They follow the generator: `power` is 0 when it stops.
global uniform float night;
uniform vec3 base : source_color = vec3(0.5);
uniform vec3 glow : source_color = vec3(1.0, 0.8, 0.5);
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap;
uniform float day_strength = 0.1;
uniform float night_strength = 4.0;
uniform float surface_roughness = 0.3;
uniform float power = 1.0;
uniform bool backup = false;    // red emergency lamps work the other way round

void fragment() {
	float on = backup ? 1.0 - power : power;
	vec3 pic = texture(picture, UV).rgb;
	ALBEDO = base * pic;
	ROUGHNESS = surface_roughness;
	EMISSION = glow * pic * mix(day_strength, night_strength, night) * on;
}
