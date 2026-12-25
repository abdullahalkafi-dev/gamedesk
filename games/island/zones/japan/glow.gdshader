shader_type spatial;
// Paper windows, lanterns, signs and embers: they light up when the sun is gone.
global uniform float night;
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 colour : source_color = vec3(1.0);
uniform vec3 glow_colour : source_color = vec3(1.0, 0.6, 0.25);
uniform float day = 0.0;
uniform float night_glow = 2.0;

void fragment() {
	vec3 tex = texture(picture, UV).rgb;
	float fibre = 0.94 + 0.06 * sin(UV.y * 310.0) * sin(UV.x * 97.0);
	ALBEDO = tex * colour * COLOR.r * fibre;
	ROUGHNESS = 0.9;
	EMISSION = glow_colour * tex * mix(day, night_glow, night) * (0.75 + 0.25 * fibre);
}
