// Walls, roofs, floors and wooden parts. Vertex colour: R = baked occlusion, G = grime, B = moss or damp.
// With EDGE: paths and yards, where A falls to 0 at the rim and noise breaks the border up.
global uniform float wetness;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 grime_color : source_color = vec3(0.16, 0.12, 0.09);
uniform vec3 moss_color : source_color = vec3(0.12, 0.17, 0.06);
uniform float uv_scale = 1.0;
uniform float normal_strength = 1.0;
uniform float roughness_scale = 1.0;
uniform float metallic_scale = 1.0;
uniform float variation = 0.18;        // large soft patches, so big walls do not look tiled
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 orm = texture(orm_tex, uv).rgb;
	vec3 patches = texture(noise_tex, world.xz * 0.05 + world.y * 0.07).rgb;
	float fine = texture(noise_tex, uv * 0.6).g;
	vec3 col = texture(albedo_tex, uv).rgb * tint * (1.0 + (patches.r - 0.5) * 2.0 * variation);
	col = mix(col, grime_color * (0.6 + fine), clamp(COLOR.g * (0.5 + patches.g), 0.0, 0.85));
	col = mix(col, moss_color * (0.6 + fine), smoothstep(0.35, 0.75, COLOR.b * (0.55 + fine)));
	float wet = wetness * smoothstep(0.1, 0.7, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = col * mix(1.0, 0.62, wet);
	NORMAL_MAP = texture(normal_tex, uv).xyz;
	NORMAL_MAP_DEPTH = normal_strength * mix(1.0, 0.5, wet);
	ROUGHNESS = mix(clamp(orm.g * roughness_scale, 0.05, 1.0), 0.18, wet * 0.8);
	METALLIC = orm.b * metallic_scale;
#ifdef EDGE
	float ragged = (texture(noise_tex, world.xz * 0.31).r - 0.5) * 1.5 + (texture(noise_tex, world.xz * 1.9).g - 0.5) * 0.7;
	ALPHA = (COLOR.a + ragged) * smoothstep(0.0, 0.2, COLOR.a);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#endif
	AO = orm.r * COLOR.r;
	AO_LIGHT_AFFECT = 0.25;
}
