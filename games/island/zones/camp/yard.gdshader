shader_type spatial;
// The ground of the camp: gravel, trodden mud and concrete, painted by a mask of the whole yard.
global uniform float wetness;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 mask_rect;
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec2 p = spot.xz;
	vec4 m = texture(mask, (p - mask_rect.xy) / mask_rect.zw);
	float big = texture(noise_tex, p * 0.021).r;
	float mid = texture(noise_tex, p * 0.13).g;
	float fine = texture(noise_tex, p * 0.9).b;
	float soil = clamp(m.g * 1.2 + smoothstep(0.52, 0.72, big * 0.6 + mid * 0.4), 0.0, 1.0);
	vec3 stones = texture(gravel, p * 0.3).rgb;
	stones = mix(vec3(dot(stones, vec3(0.3, 0.6, 0.1))), stones, 0.25) * vec3(0.72, 0.72, 0.68);
	vec3 earth = texture(mud, p * 0.27).rgb * vec3(0.62, 0.56, 0.47);
	vec3 col = mix(stones, earth, soil);
	vec3 bump = mix(texture(gravel_normal, p * 0.3).rgb, texture(mud_normal, p * 0.27).rgb, soil);
	float slab = smoothstep(0.35, 0.65, m.r + (fine - 0.5) * 0.3);
	vec2 joint = abs(fract(p / 3.0) - 0.5);
	float seam = smoothstep(0.493, 0.498, max(joint.x, joint.y));
	vec3 paved = texture(concrete, p * 0.35).rgb * vec3(0.8, 0.79, 0.76) * (1.0 - seam * 0.55);
	col = mix(col, paved * mix(1.0, 0.7, smoothstep(0.55, 0.8, mid)), slab);
	bump = mix(bump, texture(concrete_normal, p * 0.35).rgb, slab);
	col *= (0.82 + big * 0.36) * (1.0 - smoothstep(0.62, 0.95, m.g) * 0.4 * (1.0 - slab));
	float puddle = wetness * smoothstep(0.5, 0.62, mid + m.g * 0.2);
	ALBEDO = col * mix(1.0, 0.55, wetness);
	NORMAL_MAP = mix(bump, vec3(0.5, 0.5, 1.0), puddle);
	ROUGHNESS = mix(mix(0.96, 0.8, slab), 0.06, puddle);
	// the edge breaks up into the grass around it
	ALPHA = step(0.5, m.a + (mid - 0.5) * 0.7 + (fine - 0.5) * 0.45);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
