shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx, shadows_disabled;
// Clear running water that turns white where it falls. UV is metres across and along, UV2 is (steepness, distance from the middle).
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bump_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	float steep = UV2.x;
	float speed = mix(1.3, 7.0, steep);
	vec2 near = vec2(UV.x * mix(0.35, 0.55, steep), (UV.y - TIME * speed) * mix(0.30, 0.055, steep));
	vec2 wide = vec2(UV.x * 0.16 + 0.3, (UV.y - TIME * speed * 0.8) * mix(0.12, 0.028, steep));
	float strands = texture(noise_tex, near).r * 0.6 + texture(noise_tex, wide).g * 0.6;
	float white = smoothstep(mix(0.75, 0.30, steep), mix(1.0, 0.72, steep), strands);
	vec2 n = texture(bump_tex, near * 1.7).xy * 2.0 - 1.0;
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + (TANGENT * n.x + BINORMAL * n.y) * 0.25);
	ALBEDO = mix(vec3(0.05, 0.13, 0.12), vec3(0.88, 0.93, 0.95), white);
	EMISSION = vec3(0.0);
	ROUGHNESS = mix(0.08, 0.75, white);
	BACKLIGHT = vec3(0.35) * white;
	float rim = 1.0 - smoothstep(0.72, 1.0, UV2.y + (strands - 0.5) * 0.35);
	ALPHA = mix(0.55, mix(0.35, 0.96, white), steep) * rim;
}
