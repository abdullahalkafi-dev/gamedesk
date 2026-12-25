shader_type sky;
// Clear or cloudy sky with sun, moon and stars. daylight.gd sets the colours for the time of day.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 below : source_color;
uniform vec3 cloud_light : source_color = vec3(1.0);
uniform vec3 cloud_shade : source_color = vec3(0.5);
uniform vec3 moon_direction = vec3(0.0, 1.0, 0.0);
uniform float clouds = 0.35;
uniform float stars = 0.0;
uniform float drift = 0.0;

float cloud(vec2 uv) {
	float n = texture(noise_tex, uv + drift).r * 0.55 + texture(noise_tex, uv * 2.3 + 0.31 + drift * 1.4).g * 0.28;
	return n + texture(noise_tex, uv * 6.1 + 0.7 + drift * 2.0).b * 0.17;
}

void sky() {
	float h = EYEDIR.y;
	vec3 col = mix(horizon, top, pow(clamp(h, 0.0, 1.0), 0.48));
	if (h < 0.0) col = mix(horizon, below, clamp(-h * 6.0, 0.0, 1.0));
	vec3 sun = vec3(0.0);
	float near = 0.0;
	if (LIGHT0_ENABLED && stars < 0.5) {
		near = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		sun = LIGHT0_COLOR * LIGHT0_ENERGY;
		col += sun * (pow(near, 700.0) * 0.9 + pow(near, 24.0) * 0.05 + pow(near, 5.0) * 0.022);
		if (!AT_CUBEMAP_PASS) col += sun * smoothstep(0.99984, 0.99994, near) * 7.0;
	}
	float m = max(dot(EYEDIR, moon_direction), 0.0);
	float face = 0.75 + 0.5 * texture(noise_tex, EYEDIR.xy * 3.1).r;
	col += vec3(0.80, 0.86, 1.0) * stars * (smoothstep(0.99965, 0.99975, m) * 2.2 * face + pow(m, 500.0) * 0.10);
	if (h > 0.0) {
		vec2 uv = EYEDIR.xz / (h + 0.12) * 0.075;
		float cover = smoothstep(0.64 - clouds * 0.34, 0.86 - clouds * 0.30, cloud(uv)) * smoothstep(0.0, 0.16, h);
		float thick = cloud(uv + LIGHT0_DIRECTION.xz * 0.02);
		vec3 puff = mix(cloud_light, cloud_shade, smoothstep(0.42, 0.72, thick));
		puff += sun * pow(near, 8.0) * 0.12 * (1.0 - cover * 0.6);
		vec3 cell = floor(EYEDIR * 230.0);
		float star = fract(sin(dot(cell, vec3(12.99, 78.23, 37.72))) * 43758.5);
		col += vec3(0.9, 0.95, 1.0) * step(0.9972, star) * stars * smoothstep(0.02, 0.3, h) * star * 0.9;
		col = mix(col, puff, cover * 0.92);
	}
	COLOR = col;
}
