// Skin: the painted picture as a difference from the chosen tone, with blotches, pores and light passing under the surface.
shader_type spatial;

uniform sampler2D face : filter_linear_mipmap_anisotropic;
uniform sampler2D mottle : filter_linear_mipmap, repeat_enable;
uniform sampler2D pores : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec3 skin : source_color, instance_index(0) = vec3(0.77, 0.58, 0.47);

uniform float view_fov = 0.0; // over 0 for the arms in first person, which are drawn like the gun
uniform float clip_scale = 1.0;
uniform float lip_colour = 1.0;

void vertex() {
	if (view_fov > 0.0) {
		float aspect = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
		float focal = 1.0 / tan(radians(view_fov) * 0.5);
		PROJECTION_MATRIX[1][1] = focal * sign(PROJECTION_MATRIX[1][1]);
		PROJECTION_MATRIX[0][0] = focal / aspect * sign(PROJECTION_MATRIX[0][0]);
		Z_CLIP_SCALE = clip_scale;
	}
}

// how far a point of the picture is inside a soft oval (the face lies on its side: chin to the right)
float oval(vec2 at, vec2 middle, vec2 size) {
	return 1.0 - smoothstep(0.35, 1.0, length((at - middle) / size));
}

void fragment() {
	vec3 painted = pow(texture(face, UV).rgb / 0.72, vec3(2.2));
	painted = max(mix(vec3(dot(painted, vec3(0.3, 0.6, 0.1))), painted, 1.25), vec3(0.0));
	vec3 soft = texture(mottle, UV * 2.0).rgb;
	vec3 tone = skin * COLOR.rgb * painted;
	tone *= 1.0 + (soft.r - 0.5) * vec3(0.06, 0.12, 0.12);
	// colour in the lips and cheeks, and a little shade under the cheekbones
	vec2 pair = vec2(UV.x, 0.5165 - abs(UV.y - 0.5165)); // both sides of the face at once
	tone *= mix(vec3(1.0), vec3(0.93, 0.66, 0.68), oval(UV, vec2(0.906, 0.516), vec2(0.017, 0.034)) * lip_colour);
	tone *= mix(vec3(1.0), vec3(1.03, 0.86, 0.84), oval(pair, vec2(0.866, 0.455), vec2(0.028, 0.032)));
	tone *= 1.0 - 0.12 * oval(pair, vec2(0.893, 0.447), vec2(0.022, 0.026));
	// pale tones are taken down and warmed, or full sun turns them white
	float pale = smoothstep(0.12, 0.45, dot(tone, vec3(0.3, 0.6, 0.1)));
	ALBEDO = clamp(tone * 0.86 * mix(vec3(1.0), vec3(0.75, 0.62, 0.55), pale), 0.0, 1.0);
	ROUGHNESS = 0.52 + 0.1 * pale + (soft.g - 0.5) * 0.18;
	SPECULAR = 0.35 - 0.12 * pale;
	NORMAL_MAP = texture(pores, UV * 9.0).rgb;
	NORMAL_MAP_DEPTH = 0.30;
	SSS_STRENGTH = 0.25;
}
