// Skin: the painted picture as a difference from the chosen tone, with blotches, pores and light passing under the surface.
shader_type spatial;

uniform sampler2D face : filter_linear_mipmap_anisotropic;
uniform sampler2D mottle : filter_linear_mipmap, repeat_enable;
uniform sampler2D pores : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec3 skin : source_color, instance_index(0) = vec3(0.77, 0.58, 0.47);

uniform float view_fov = 0.0; // over 0 for the arms in first person, which are drawn like the gun
uniform float clip_scale = 1.0;

void vertex() {
	if (view_fov > 0.0) {
		float aspect = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
		float focal = 1.0 / tan(radians(view_fov) * 0.5);
		PROJECTION_MATRIX[1][1] = focal * sign(PROJECTION_MATRIX[1][1]);
		PROJECTION_MATRIX[0][0] = focal / aspect * sign(PROJECTION_MATRIX[0][0]);
		Z_CLIP_SCALE = clip_scale;
	}
}

void fragment() {
	vec3 painted = pow(texture(face, UV).rgb / 0.72, vec3(2.2));
	vec3 soft = texture(mottle, UV * 2.0).rgb;
	vec3 tone = skin * COLOR.rgb * painted;
	tone *= 1.0 + (soft.r - 0.5) * vec3(0.06, 0.12, 0.12);
	// pale tones are taken down and warmed, or full sun turns them white
	float pale = smoothstep(0.12, 0.45, dot(tone, vec3(0.3, 0.6, 0.1)));
	ALBEDO = clamp(tone * 0.86 * mix(vec3(1.0), vec3(0.78, 0.66, 0.60), pale), 0.0, 1.0);
	ROUGHNESS = 0.52 + 0.1 * pale + (soft.g - 0.5) * 0.18;
	SPECULAR = 0.35 - 0.12 * pale;
	NORMAL_MAP = texture(pores, UV * 9.0).rgb;
	NORMAL_MAP_DEPTH = 0.30;
	SSS_STRENGTH = 0.25;
}
