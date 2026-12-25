shader_type spatial;
// Land: grass or snow on flat parts, rock on steep parts, sand near the sea, gravel beside the road.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler2D ground_map : repeat_disable, filter_linear;
uniform vec2 map_origin;
uniform vec2 map_size;
uniform float map_cell = 2.0;
uniform vec3 low : source_color;
uniform vec3 high : source_color;
uniform vec3 rock : source_color;
uniform vec3 sand : source_color;
uniform float sand_level = -999.0;
uniform vec3 litter : source_color;
uniform float litter_amount = 0.0;
uniform vec3 forest : source_color;
uniform float forest_amount = 0.0;    // distant woods, painted on the far hills
uniform float snow = 0.0;
uniform float snow_line = 9999.0;
varying vec3 world;
varying vec3 wn;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = world.xz;
	float fine = texture(grain, p * 0.31).r;
	float mid = texture(grain, p * 0.043 + 0.3).r;
	float broad = texture(grain, p * 0.0061 + 0.7).r;
	vec3 col = mix(low, high, clamp(fine * 0.55 + mid * 0.5 + (broad - 0.5) * 1.1 - 0.05, 0.0, 1.0));
	col *= mix(0.78, 1.12, fine);
	// fallen leaves painted on the ground
	float spots = texture(grain, p * 0.9 + 0.13).r;
	float heap = smoothstep(0.62 - litter_amount * 0.25, 0.68, spots * 0.6 + mid * 0.45);
	col = mix(col, litter * mix(0.6, 1.15, fine), heap * litter_amount);
	float steep = 1.0 - normalize(wn).y;
	float away = smoothstep(260.0, 620.0, length(world - CAMERA_POSITION_WORLD));
	float woods = smoothstep(0.42, 0.56, broad * 0.6 + mid * 0.45) * mix(0.75, 1.0, fine);
	col = mix(col, forest * mix(0.65, 1.25, texture(grain, p * 0.021).r), woods * away * forest_amount * (1.0 - smoothstep(170.0, 260.0, world.y)));
	float stone = smoothstep(mix(0.16, 0.27, snow), mix(0.30, 0.44, snow), steep + (mid - 0.5) * 0.12 + (broad - 0.5) * 0.2 * snow);
	vec3 rocky = rock * mix(0.55, 1.2, texture(grain, vec2(p.x + p.y, world.y * 2.2) * 0.012).r) * mix(0.7, 1.25, texture(grain, vec2(p.x - p.y, world.y * 1.5) * 0.045).r) * mix(0.8, 1.1, fine);
	col = mix(col, rocky, stone);
	float shore = 1.0 - smoothstep(sand_level - 0.8, sand_level + 0.5, world.y + (mid - 0.5) * 2.2);
	vec3 beach = sand * mix(0.90, 1.05, fine) * mix(0.62, 1.0, smoothstep(0.15, 0.75, world.y));
	col = mix(col, beach, shore);
	float white = smoothstep(snow_line - 30.0, snow_line + 40.0, world.y + (mid - 0.5) * 90.0) * (1.0 - stone * 0.45);
	white = max(white, 0.0);
	col = mix(col, vec3(0.88, 0.91, 0.96), white);
	// gravel and dust next to the asphalt
	vec2 uv = ((p - map_origin) / map_cell + 0.5) / map_size;
	if (all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)))) {
		float d = texture(ground_map, uv).g;
		float edge = 1.0 - smoothstep(6.4, 7.7, d + (mid - 0.5) * 1.8);
		vec3 gravel = mix(vec3(0.16, 0.14, 0.12), vec3(0.34, 0.30, 0.25), spots);
		col = mix(col, gravel, edge * (1.0 - snow * 0.75));
	}
	ALBEDO = col;
	NORMAL_MAP = texture(bumps, p * 0.31).rgb;
	NORMAL_MAP_DEPTH = mix(0.55, 0.25, max(snow, white));
	ROUGHNESS = mix(1.0, 0.72, max(snow, white));
	SPECULAR = mix(0.12, 0.35, max(snow, white));
}
