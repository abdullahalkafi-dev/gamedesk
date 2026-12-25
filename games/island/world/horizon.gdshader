shader_type spatial;
render_mode fog_disabled, shadows_disabled, specular_disabled;
// Far mountains and islands. They mix with the sky's own haze colour, so they look far away in every weather.
global uniform vec4 haze : source_color;
global uniform float wetness;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float n = texture(noise_tex, world.xz * 0.0011).r * 0.6 + texture(noise_tex, world.xz * 0.006 + world.y * 0.004).g * 0.4;
	vec3 wood = mix(vec3(0.030, 0.065, 0.032), vec3(0.070, 0.115, 0.045), n);
	vec3 rock = mix(vec3(0.10, 0.095, 0.10), vec3(0.20, 0.18, 0.17), n);
	vec3 col = mix(rock, wood, smoothstep(0.42, 0.30, COLOR.r + (n - 0.5) * 0.3) * smoothstep(0.55, 0.75, up));
	float snow = smoothstep(COLOR.g - 0.06, COLOR.g + 0.10, COLOR.r + (n - 0.5) * 0.45 + (up - 0.8) * 0.5);
	col = mix(col, vec3(0.86, 0.90, 0.96), snow);
	float far = length(world - CAMERA_POSITION_WORLD);
	float thick = 1.0 - exp(-far * mix(0.00020, 0.0016, wetness));
	thick = max(thick, exp(-max(world.y, 0.0) * 0.012) * smoothstep(600.0, 2600.0, far) * 0.9);
	ALBEDO = col * (1.0 - thick);
	EMISSION = haze.rgb * thick;
	ROUGHNESS = 1.0;
}
