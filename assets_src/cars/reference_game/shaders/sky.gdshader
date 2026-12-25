shader_type sky;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 below : source_color;
uniform float clouds = 0.35;
uniform float light = 1.0;            // brightness of the clouds
uniform float stars = 0.0;
void sky() {
	float h = EYEDIR.y;
	vec3 col = mix(horizon, top, pow(clamp(h, 0.0, 1.0), 0.52));
	if (h < 0.0) col = mix(horizon, below, clamp(-h * 5.0, 0.0, 1.0));
	vec3 sun = vec3(0.0);
	float near = 0.0;
	if (LIGHT0_ENABLED) {
		near = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		sun = LIGHT0_COLOR * LIGHT0_ENERGY;
		col += sun * (pow(near, 900.0) * 1.6 + pow(near, 14.0) * 0.07);
		col += sun * smoothstep(0.99985, 0.99995, near) * 6.0;
	}
	if (h > 0.0) {
		vec2 uv = EYEDIR.xz / (h + 0.13) * 0.085;
		float n = texture(grain, uv).r * 0.6 + texture(grain, uv * 2.7 + 0.31).r * 0.28 + texture(grain, uv * 7.1 + 0.7).r * 0.12;
		float cover = smoothstep(0.66 - clouds * 0.42, 0.92 - clouds * 0.36, n) * smoothstep(0.0, 0.14, h);
		float thick = texture(grain, uv + LIGHT0_DIRECTION.xz * 0.012).r;
		vec3 puff = mix(vec3(1.0), horizon * 0.75, clamp(thick * 1.3 - 0.35, 0.0, 0.8)) * light;
		puff += sun * pow(near, 10.0) * 0.16;
		col = mix(col, puff, cover * 0.88);
		vec3 s = floor(EYEDIR * 210.0);
		float star = fract(sin(dot(s, vec3(12.99, 78.23, 37.72))) * 43758.5);
		col += vec3(0.9, 0.95, 1.0) * step(0.9975, star) * stars * (1.0 - cover) * smoothstep(0.02, 0.3, h) * star;
	}
	COLOR = col;
}
