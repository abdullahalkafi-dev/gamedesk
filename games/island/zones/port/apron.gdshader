shader_type spatial;

global uniform float wetness;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world.xz * 0.32;
	float broad = texture(noise_tex, world.xz * 0.027).r;
	float mid = texture(noise_tex, world.zx * 0.11).g;
	vec2 rotated = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv * 0.71;
	float blend = smoothstep(0.36, 0.66, mid);
	vec3 base = mix(texture(albedo_tex, uv).rgb, texture(albedo_tex, rotated).rgb, blend);
	vec3 orm = mix(texture(orm_tex, uv).rgb, texture(orm_tex, rotated).rgb, blend);
	vec3 n = mix(texture(normal_tex, uv).rgb, texture(normal_tex, rotated).rgb, blend);
	float height = broad * 0.72 + mid * 0.20 + dot(base, vec3(0.11));
	float waterline = mix(0.08, 0.70, wetness);
	float puddle = 1.0 - smoothstep(waterline - 0.028, waterline, height);
	float damp = 1.0 - smoothstep(waterline, waterline + 0.16, height);
	// Each poured slab aged its own way.
	float slab = texture(noise_tex, (floor(world.xz / 8.0) + 0.5) * 0.137).r;
	ALBEDO = base * vec3(1.18, 1.12, 1.02) * mix(0.84, 1.14, slab) * mix(0.86, 1.14, mid) * mix(1.0, 0.64, max(puddle, damp));
	NORMAL_MAP = mix(n, vec3(0.5, 0.5, 1.0), puddle);
	ROUGHNESS = mix(mix(orm.g, 0.40, damp), 0.035, puddle);
	AO = mix(orm.r, 1.0, puddle);
	SPECULAR = 0.55;
}
