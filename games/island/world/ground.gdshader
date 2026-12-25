shader_type spatial;
render_mode world_vertex_coords;
// Lifts the flat blocks to the height map and mixes eight ground materials by height, slope and masks.
global uniform float wetness;
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D mask_map : filter_linear, repeat_disable;
uniform sampler2D grass_map : filter_linear, repeat_disable;
uniform sampler2D shape_map : filter_linear, repeat_disable;
uniform sampler2DArray albedo_maps : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_maps : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

const float SIZE = 2048.0;
const float COUNT = 1025.0;
const int GRASS = 0; const int MEADOW = 1; const int WOODS = 2; const int ROCK = 3;
const int SAND = 4; const int MUD = 5; const int DIRT = 6; const int STONE = 7;
const float TILE[8] = {3.4, 3.8, 3.2, 11.0, 3.0, 3.2, 2.6, 2.4};
const float ROUGH[8] = {1.0, 1.0, 1.0, 0.92, 0.95, 0.85, 1.0, 0.9};
varying vec3 world;

vec2 map_uv(vec2 p) {
	return ((p + SIZE * 0.5) / 2.0 + 0.5) / COUNT;
}

void vertex() {
	VERTEX.y += texture(height_map, map_uv(VERTEX.xz)).r;
	world = VERTEX;
}

void add_layer(int layer, float weight, vec2 p, vec2 dx, vec2 dy, inout vec3 color, inout vec3 bump, inout float total) {
	if (weight < 0.02) return;
	float s = 1.0 / TILE[layer];
	vec3 uv = vec3(p * s, float(layer));
	vec3 c = textureGrad(albedo_maps, uv, dx * s, dy * s).rgb;
	vec3 n = textureGrad(normal_maps, uv, dx * s, dy * s).rgb;
	float w = weight * (0.35 + dot(c, vec3(0.9)));    // bright bumps win, so borders follow stones and leaves
	w *= w;
	color += c * w;
	bump += vec3(n.xy * 2.0 - 1.0, n.z * ROUGH[layer]) * w;
	total += w;
}

void fragment() {
	vec2 uv = map_uv(world.xz);
	vec4 mask = texture(mask_map, uv);
	vec4 shape = texture(shape_map, uv);
	vec2 flat_n = shape.xy * 2.0 - 1.0;
	vec3 normal = vec3(flat_n.x, sqrt(max(0.05, 1.0 - dot(flat_n, flat_n))), flat_n.y);
	vec2 p = world.xz;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	vec3 big = texture(noise_tex, p * 0.0071).rgb;
	vec3 mid = texture(noise_tex, p * 0.043).rgb;

	float steep = 1.0 - normal.y;
	float rock = smoothstep(0.20, 0.34, steep + (mid.r - 0.5) * 0.14);
	float sand = (1.0 - smoothstep(0.9, 1.9, world.y + (mid.g - 0.5) * 1.1)) * (1.0 - mask.a);
	float under = 1.0 - smoothstep(-1.4, -0.4, world.y);
	float w[8];
	float open = (1.0 - rock) * (1.0 - sand);
	float worn = 1.0 - smoothstep(0.12, 0.42, texture(grass_map, world.xz / SIZE + 0.5).r + (mid.b - 0.5) * 0.35);
	float path = max(mask.r, worn * mask.a * 0.85);    // bare earth beside houses and paths
	float grass = open * (1.0 - mask.g) * (1.0 - shape.b);
	w[DIRT] = grass * path;
	grass *= 1.0 - path;
	w[WOODS] = grass * smoothstep(0.45, 0.9, mask.b + (mid.r - 0.5) * 0.6);
	grass -= w[WOODS];
	w[MEADOW] = grass * smoothstep(0.50, 0.78, big.g * 0.6 + mid.b * 0.5);
	w[GRASS] = grass - w[MEADOW];
	w[ROCK] = rock;
	w[SAND] = (1.0 - rock) * sand * (1.0 - under * 0.6);
	w[MUD] = open * mask.g + (1.0 - rock) * sand * under * 0.6;
	w[STONE] = open * shape.b;

	vec3 color = vec3(0.0);
	vec3 bump = vec3(0.0);
	float total = 0.0001;
	for (int i = 0; i < 8; i++) {
		vec2 at = p;
		vec2 ddx = dx;
		vec2 ddy = dy;
		if (i == ROCK) {    // steep rock is mapped from the side
			bool from_x = abs(normal.x) > abs(normal.z);
			at = from_x ? world.zy : world.xy;
			ddx = dFdx(at);
			ddy = dFdy(at);
		}
		if (i == ROCK || i == GRASS) {    // a second, larger copy hides the repetition from far away
			float share = smoothstep(18.0, 90.0, length(world - CAMERA_POSITION_WORLD)) * 0.7;
			add_layer(i, w[i] * (1.0 - share), at, ddx, ddy, color, bump, total);
			add_layer(i, w[i] * share, at.yx * 0.21 + 3.7, ddx.yx * 0.21, ddy.yx * 0.21, color, bump, total);
		} else {
			add_layer(i, w[i], at, ddx, ddy, color, bump, total);
		}
	}
	color /= total;
	bump /= total;

	float far = smoothstep(60.0, 420.0, length(world - CAMERA_POSITION_WORLD));
	color *= mix(0.80, 1.22, big.r) * mix(0.90, 1.10, mid.g);
	color = mix(color, color * vec3(1.10, 1.02, 0.80), smoothstep(0.45, 0.75, big.b) * (w[GRASS] + w[MEADOW]) * 0.7);
	bump.xy *= mix(1.0, 0.35, far);

	float damp = (1.0 - smoothstep(0.0, 0.55, world.y + (mid.r - 0.5) * 0.3)) * 0.8;     // wet edge of the water
	float puddle = smoothstep(0.56, 0.66, mid.b * 0.55 + big.r * 0.45 + mask.g * 0.5) * (1.0 - smoothstep(0.02, 0.06, steep));
	float field = mask.g * smoothstep(0.35, 0.55, mid.r);
	float wet = max(damp, wetness * 0.75);
	float mirror = max(puddle * wetness, field * 0.85);
	ALBEDO = color * mix(1.0, 0.55, wet) * mix(1.0, 0.45, mirror);
	vec3 n = normalize(vec3(bump.x + normal.x, normal.y, -bump.y + normal.z));
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), mirror * 0.95));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = mix(mix(bump.z, 0.45, wet), 0.04, mirror);
	SPECULAR = mix(0.25, 0.5, max(wet, mirror));
	AO = 1.0;
}
