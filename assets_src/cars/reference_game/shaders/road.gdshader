shader_type spatial;
// UV.x runs across the road (0..1), UV.y is the distance in metres.
uniform float width = 12.0;
uniform float snow = 0.0;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;

void vertex() {
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float across = UV.x * width;
	vec2 p = vec2(across, UV.y);
	float mid_x = abs(across - width * 0.5);
	float stones = texture(grain, p * 1.35).r;
	float fine = texture(grain, p * 0.35).r;
	float broad = texture(grain, p * 0.021).r;
	vec3 col = mix(vec3(0.030), vec3(0.105), stones * 0.6 + fine * 0.4) * mix(0.75, 1.25, broad);
	// repaired patches of newer asphalt
	vec2 cell = floor(p / vec2(3.0, 17.0));
	float pick = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5);
	vec2 in_cell = abs(fract(p / vec2(3.0, 17.0)) - 0.5);
	float patch_ = step(0.90, pick) * step(in_cell.x, 0.46) * step(in_cell.y, 0.10 + pick * 0.2);
	col *= 1.0 - 0.38 * patch_;
	// thin cracks where the noise crosses its middle value
	float c = abs(texture(grain, p * 0.055 + 0.37).r - 0.5) / max(fwidth(texture(grain, p * 0.055 + 0.37).r), 0.0035);
	float crack = (1.0 - smoothstep(0.5, 1.6, c)) * smoothstep(0.60, 0.70, texture(grain, p * 0.009 + 0.6).r) * (1.0 - patch_);
	col *= 1.0 - 0.45 * crack;
	// darker rubber where cars drive
	float groove = exp(-pow((mid_x - 1.0) / 0.9, 2.0));
	col *= 1.0 - 0.28 * groove;
	float edge = min(across, width - across);
	float aa = fwidth(across);
	float line = smoothstep(0.30 - aa, 0.30 + aa, edge) * (1.0 - smoothstep(0.46 - aa, 0.46 + aa, edge));
	float dash = step(fract(UV.y / 9.0), 0.36) * (1.0 - smoothstep(0.07 - aa, 0.07 + aa, mid_x));
	float paint = max(line, dash) * smoothstep(0.18, 0.42, fine + 0.12);
	col = mix(col, vec3(0.76), paint);
	// snow lies at the sides and between the wheel tracks
	float lane = abs(mid_x - 0.85);
	float lies = smoothstep(0.35, 0.95, smoothstep(0.35, 1.6, lane) * 0.55 + smoothstep(1.6, 5.2, mid_x) * 0.75 + (fine - 0.5) * 0.9 + (broad - 0.5) * 0.9) * snow;
	col = mix(col, vec3(0.84, 0.88, 0.94) * mix(0.86, 1.03, stones), lies);
	ALBEDO = col;
	NORMAL_MAP = texture(bumps, p * 1.35).rgb;
	NORMAL_MAP_DEPTH = 0.45 * (1.0 - 0.6 * paint);
	ROUGHNESS = mix(mix(0.86, 0.55, paint) - 0.16 * groove, 0.75, lies);
	SPECULAR = 0.35;
}
