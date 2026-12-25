// The ghost's white cloth, stained towards the hem. The loose sheets also have holes, a ragged edge, and they drift.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 colour : source_color = vec3(0.50, 0.52, 0.50);
uniform vec3 stain : source_color = vec3(0.22, 0.21, 0.17);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float loose = 1.0;     // 0 for clothes on the body, whose texture places are not laid out as a hem

void vertex() {
	float drift = UV.y * UV.y * loose;
	VERTEX.x += sin(TIME * 1.3 + VERTEX.y * 4.0 + VERTEX.z * 6.0) * 0.035 * drift;
	VERTEX.z += sin(TIME * 1.7 + VERTEX.y * 3.0 + VERTEX.x * 7.0) * 0.045 * drift;
}

void fragment() {
	float wrinkle = texture(noise_tex, UV * vec2(3.0, 1.3)).r;
	float holes = texture(noise_tex, UV * vec2(2.0, 2.6) + 0.37).r;
	float rag = texture(noise_tex, UV * vec2(7.0, 0.6)).r;
	if (loose > 0.5 && (UV.y > 0.86 + (rag - 0.5) * 0.55 || (holes > 0.70 && UV.y > 0.45))) {
		discard;
	}
	float dirt = clamp(smoothstep(0.35, 1.0, UV.y) * 0.8 * loose + (wrinkle - 0.5) * 0.9, 0.0, 1.0);
	ALBEDO = mix(colour, stain, dirt) * (0.82 + wrinkle * 0.36);
	ROUGHNESS = 0.95;
	BACKLIGHT = vec3(0.10);
	EMISSION = ALBEDO * 0.012;
}
