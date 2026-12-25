shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// The mist wall round the safe circle. The mesh has a radius of 1 and is scaled to the circle.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.85, 0.30, 0.38);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float around = atan(world.x - NODE_POSITION_WORLD.x, world.z - NODE_POSITION_WORLD.z) * length(world.xz - NODE_POSITION_WORLD.xz);
	vec2 p = vec2(around, world.y) * 0.012;
	float n = texture(noise_tex, p + vec2(TIME * 0.010, -TIME * 0.016)).r * 0.6 + texture(noise_tex, p * 2.7 + vec2(-TIME * 0.02, -TIME * 0.03)).g * 0.4;
	float height = 1.0 - smoothstep(20.0, 150.0, world.y);
	float near = smoothstep(2.0, 25.0, distance(world, CAMERA_POSITION_WORLD));
	ALBEDO = mix(tint, vec3(0.95, 0.85, 0.88), n * 0.6);
	ALPHA = height * smoothstep(0.25, 0.75, n) * 0.62 * mix(0.4, 1.0, near);
}
