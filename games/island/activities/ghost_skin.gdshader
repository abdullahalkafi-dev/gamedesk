// Dead skin: pale and blotched, dark veins under it, fine cracks in it, black hollows round the eyes.
// The mesh carries the hollows in red, the lips in green, the finger tips in blue, and in UV2 the place on the body.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 colour : source_color = vec3(0.55, 0.56, 0.53);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float blotch(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.3) * 0.3 + noise(p * 5.1) * 0.15;
}

// Distance to the nearest border between cells.
float crack(vec2 p) {
	vec2 i = floor(p);
	float first = 8.0;
	float second = 8.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 cell = i + vec2(float(x), float(y));
			float d = distance(p, cell + vec2(hash(cell), hash(cell + 19.3)));
			if (d < first) {
				second = first;
				first = d;
			} else {
				second = min(second, d);
			}
		}
	}
	return second - first;
}

void fragment() {
	vec2 at = UV2;
	vec2 warp = vec2(blotch(at * 38.0), blotch(at * 38.0 + 7.7)) - 0.5;
	float wide = 1.0 - smoothstep(0.0, 0.035, abs(blotch(at * 26.0 + warp * 2.2) - 0.5));
	float fine = 1.0 - smoothstep(0.0, 0.03, abs(blotch(at * 70.0 + warp * 3.0) - 0.5));
	float vein = max(wide * smoothstep(0.35, 0.65, blotch(at * 9.0 + 3.1)), fine * 0.5);
	float broken = (1.0 - smoothstep(0.0, 0.08, crack(at * 85.0 + warp * 2.0))) * smoothstep(0.38, 0.56, blotch(at * 14.0 + 11.0));
	vec3 tone = colour * (0.72 + 0.5 * blotch(at * 17.0));
	tone = mix(tone, vec3(0.27, 0.22, 0.29), smoothstep(0.45, 0.8, blotch(at * 8.0 + 5.0)) * 0.45);
	tone = mix(tone, vec3(0.07, 0.09, 0.13), vein * 0.95);
	tone = mix(tone, vec3(0.05, 0.025, 0.02), broken);
	tone = mix(tone, vec3(0.035, 0.018, 0.025), smoothstep(0.05, 0.85, COLOR.r));
	tone = mix(tone, vec3(0.07, 0.025, 0.035), COLOR.g * 0.92);
	tone = mix(tone, vec3(0.05, 0.035, 0.035), COLOR.b * 0.75);
	ALBEDO = tone;
	ROUGHNESS = 0.42 + 0.3 * blotch(at * 50.0);
	SPECULAR = 0.35;
}
