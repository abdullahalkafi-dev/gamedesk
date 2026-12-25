shader_type spatial;
render_mode depth_draw_always, specular_schlick_ggx;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D bumps : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.25, 0.78, 0.76);
uniform vec3 deep : source_color = vec3(0.02, 0.24, 0.42);
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	vec3 bed = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float depth = max(world.y - bed.y, 0.0);
	vec2 p = world.xz;
	float n = texture(grain, p * 0.035 + TIME * 0.008).r;
	// waves rolling onto the beach
	float roll = sin(depth * 5.5 + TIME * 1.1 + n * 7.0) * 0.5 + 0.5;
	float foam = smoothstep(0.62, 0.95, roll) * (1.0 - smoothstep(0.25, 1.15, depth)) * smoothstep(0.32, 0.62, texture(grain, p * 0.4 + TIME * 0.03).r + 0.12);
	foam = max(foam, 1.0 - smoothstep(0.02, 0.10 + 0.08 * sin(TIME * 0.9 + n * 6.0), depth));
	float dark = 1.0 - exp(-depth * 0.42);
	ALBEDO = mix(mix(shallow, deep, dark), vec3(0.93), foam);
	ALPHA = clamp(max(1.0 - exp(-depth * 1.3), foam) * smoothstep(0.0, 0.05, depth), 0.0, 0.97);
	vec3 a = texture(bumps, p * 0.055 + TIME * vec2(0.010, 0.006)).rgb;
	vec3 b = texture(bumps, p * 0.019 - TIME * vec2(0.004, 0.007)).rgb;
	NORMAL_MAP = mix(a, b, 0.5);
	NORMAL_MAP_DEPTH = 0.55;
	ROUGHNESS = mix(0.10, 0.8, foam);
	SPECULAR = 0.5;
}
