// Wind, instance distance fading and the tint palette shared by the plant shaders.
global uniform vec2 wind;
global uniform float wetness;

// Distances from the camera over which a whole instance appears or disappears.
uniform vec2 fade_in = vec2(-2.0, -1.0);
uniform vec2 fade_out = vec2(100000.0, 200000.0);

// The order is shared with art/nature_lib.py.
const vec3 TINTS[8] = {
	vec3(1.0), vec3(0.62, 0.055, 0.03), vec3(0.20, 0.36, 0.055), vec3(1.25, 1.35, 1.45),
	vec3(1.25, 0.62, 0.82), vec3(0.9, 0.42, 0.2), vec3(1.5, 1.45, 0.7), vec3(0.45, 0.45, 0.45)
};

// Bends the upper and outer parts with the wind and lets leaf edges tremble. Returns the new local position.
vec3 sway(vec3 vertex, vec4 data, mat4 model, float time) {
	float strength = length(wind);
	float phase = model[3].x * 0.13 + model[3].z * 0.17;
	float gust = 0.45 + 0.55 * sin(time * 1.1 + phase) + 0.22 * sin(time * 2.3 + phase * 1.7 + vertex.y * 0.4);
	vec3 push = vec3(wind.x, 0.0, wind.y) * gust * data.g * 0.16;
	float tremble = data.b * strength * 0.022;
	push += vec3(
		sin(time * 5.3 + vertex.z * 7.0 + data.a * 40.0),
		sin(time * 6.1 + vertex.x * 8.0 + data.a * 25.0),
		sin(time * 4.7 + vertex.y * 9.0 + data.a * 33.0)) * tremble;
	mat3 basis = mat3(model);
	return vertex + transpose(basis) * push / dot(basis[0], basis[0]);
}

// Screen noise for dissolving: stable while the camera stands still, so nothing sparkles.
float dither(vec2 pixel) {
	return fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
}

bool faded(float distance_to_camera, vec2 pixel) {
	float d = dither(pixel);
	return d < smoothstep(fade_out.x, fade_out.y, distance_to_camera)
		|| d >= smoothstep(fade_in.x, fade_in.y, distance_to_camera);
}

const float FIRST_BARK = 24.0;
// Atlas layers below this one are blossoms.
const float BLOSSOM_END = 2.5;

// The colour of a leaf, blossom or distant wood before weather. The far pictures are baked with the same.
vec3 leaf_color(vec3 tex, vec2 info, vec4 data) {
	vec3 color = tex * TINTS[int(round(info.y))];
	bool wood = info.x > FIRST_BARK - 0.5;
	bool blossom = info.x < BLOSSOM_END;
	if (!wood) {
		color *= mix(vec3(0.90, 0.88, 0.90), vec3(1.06, 1.07, 1.04), data.a);
		color *= blossom ? vec3(0.97, 0.89, 0.91) : vec3(0.82);
	}
	return color * mix(1.0, data.r, blossom ? 0.4 : 0.55);
}

// The colour of bark photos and stems, with moss on old places near the ground.
vec3 bark_color(vec3 tex, vec2 info, vec4 data, vec3 local, float upward, float moss) {
	vec3 color = tex * TINTS[int(round(info.y))] * (info.x < FIRST_BARK + 0.5 ? 0.75 : 1.0);
	float patches = sin(local.x * 5.3 + sin(local.y * 3.1) * 2.0) * sin(local.z * 4.7 + local.y * 2.3);
	float green = moss * smoothstep(0.15, 0.75, patches + upward * 0.6) * smoothstep(3.0, 0.2, local.y);
	return mix(color, vec3(0.055, 0.085, 0.02), green) * mix(1.0, data.r, 0.55);
}
