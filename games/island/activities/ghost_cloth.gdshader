// The ghost's old white cloth: weave, stains, dirt that climbs from the hem and a ragged, holed edge.
// The mesh carries the way down the garment in red, the dirt in green, the border in blue, and in UV2 the place on the body.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 colour : source_color = vec3(0.58, 0.59, 0.56);
uniform vec3 stain : source_color = vec3(0.19, 0.16, 0.11);
uniform vec3 border : source_color = vec3(0.58, 0.59, 0.56);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

void vertex() {
	float loose = smoothstep(0.45, 1.0, COLOR.r);
	VERTEX.x += sin(TIME * 1.3 + VERTEX.y * 4.0 + VERTEX.z * 6.0) * 0.022 * loose;
	VERTEX.z += sin(TIME * 1.7 + VERTEX.y * 3.0 + VERTEX.x * 7.0) * 0.028 * loose;
}

void fragment() {
	float wrinkle = texture(noise_tex, UV2 * vec2(3.0, 1.1)).r;
	float patches = texture(noise_tex, UV2 * 1.7 + 0.31).r;
	float rag = texture(noise_tex, UV2 * vec2(11.0, 0.7)).r;
	float weave = texture(noise_tex, UV2 * 23.0).r;
	if (UV2.y < 0.10 + rag * 0.30 - 0.06 && COLOR.r > 0.8) {
		discard;
	}
	vec3 cloth = mix(colour, border, step(0.5, COLOR.b));
	float dirt = clamp(COLOR.g * (0.5 + wrinkle) + smoothstep(0.56, 0.74, patches) * 0.7, 0.0, 1.0);
	ALBEDO = mix(cloth, stain * (0.5 + weave), dirt) * (0.66 + wrinkle * 0.45 + weave * 0.22);
	ROUGHNESS = 0.96;
	BACKLIGHT = vec3(0.08);
	EMISSION = ALBEDO * 0.01;
}
