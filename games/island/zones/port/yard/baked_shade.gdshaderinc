// Light baked in Blender, stored on UV2. Only its darkness is used: how much open sky a point sees.
// So corners and shutters stay dark at every time of day, while the sky gives the colour.
uniform sampler2D lightmap : filter_linear, repeat_disable;

float open_sky(vec2 uv2) {
	float light = dot(texture(lightmap, uv2).rgb, vec3(0.333));
	return clamp(pow(light / 0.42, 0.8), 0.07, 1.0);
}
