shader_type spatial;
render_mode world_vertex_coords, depth_draw_always, cull_disabled, specular_schlick_ggx;
// River, ponds and sea in one surface at y = 0: current, waves, foam, refraction, and reflections of what is on screen.
global uniform float wetness;
global uniform vec2 wind;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D flow_map : filter_linear, repeat_disable;
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bump_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 absorb = vec3(0.50, 0.24, 0.30);        // how fast each colour is lost per metre
uniform vec3 river_tint : source_color = vec3(0.13, 0.22, 0.15);
uniform vec3 sea_tint : source_color = vec3(0.02, 0.20, 0.27);
uniform int mirror_steps = 24;                       // 0 switches screen reflections off
const float SIZE = 2048.0;
varying vec3 world;

void vertex() {
	world = VERTEX;
	NORMAL = vec3(0.0, 1.0, 0.0);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

vec2 ripple(vec2 p) {
	return texture(bump_tex, p).xy * 2.0 - 1.0;
}

// The pattern is carried along by the current. Two copies fade into each other, so it never stretches.
vec2 carried(vec2 p, vec2 flow, float scale) {
	float a = fract(TIME * 0.16);
	float b = fract(a + 0.5);
	vec2 one = ripple((p - flow * a * 6.0) * scale);
	vec2 two = ripple((p - flow * b * 6.0) * scale + 0.37);
	return mix(one, two, abs(a * 2.0 - 1.0));
}

vec3 view_at(vec2 uv, float depth, mat4 to_view) {
	vec4 v = to_view * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return v.xyz / v.w;
}

void fragment() {
	vec2 p = world.xz;
	vec2 uv = (p + SIZE * 0.5) / SIZE;
	bool inside = all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)));
	vec3 f = inside ? texture(flow_map, uv).rgb : vec3(0.5, 0.5, 0.0);
	vec2 flow = (f.xy * 2.0 - 1.0) * f.b * 1.3;
	float river = f.b;
	float bed_y = inside ? texture(height_map, ((p + SIZE * 0.5) / 2.0 + 0.5) / 1025.0).r : -20.0;
	float open_sea = smoothstep(-5.0, -8.0, bed_y) * (1.0 - river);

	float far = length(world - CAMERA_POSITION_WORLD);
	float calm = 1.0 / (1.0 + far * 0.012);
	vec2 slope = carried(p, flow, 0.16) * 0.55 + carried(p + 13.0, flow * 1.4, 0.47) * 0.35;
	slope += ripple(p * 0.035 + wind * TIME * 0.010) * mix(0.25, 0.9, open_sea);
	slope += ripple(p * 0.011 - wind * TIME * 0.004) * open_sea * 0.8;
	slope += ripple(p * 1.7 + TIME * 0.35) * wetness * 0.8;
	slope *= mix(0.10, 0.24, max(open_sea, river * 0.4)) * mix(0.45, 1.0, calm);
	vec3 n = normalize(vec3(slope.x, 1.0, -slope.y));
	vec3 n_view = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	bool below = CAMERA_POSITION_WORLD.y < 0.0;

	// what lies under the surface, bent by the waves
	float here = view_at(SCREEN_UV, texture(depth_tex, SCREEN_UV).r, INV_PROJECTION_MATRIX).z;
	float thick = VERTEX.z - here;
	vec2 bent = SCREEN_UV + n.xz * 0.09 * clamp(thick, 0.0, 1.5) / max(1.0, -VERTEX.z * 0.25);
	float behind = view_at(bent, texture(depth_tex, bent).r, INV_PROJECTION_MATRIX).z;
	if (behind > VERTEX.z) {
		bent = SCREEN_UV;
		behind = here;
	}
	thick = max(VERTEX.z - behind, 0.0);
	float drop = max(thick * abs(dot(normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz), vec3(0.0, 1.0, 0.0))), 0.0);
	vec3 clear = exp(-absorb * (thick * 0.55 + drop * 0.6));
	vec3 under = texture(screen_tex, bent).rgb;

	// foam where the water gets shallow, and streaks in the fast river
	float lace = texture(noise_tex, p * 0.17 - flow * TIME * 0.03).g * 0.5 + texture(noise_tex, p * 0.71 + TIME * 0.02).b * 0.5;
	float swell = sin(drop * 5.0 - TIME * 1.1 + lace * 5.0) * 0.5 + 0.5;
	float foam = (1.0 - smoothstep(0.03, 0.22 + open_sea * 0.3, drop)) * smoothstep(0.35, 0.62, lace + 0.15);
	foam += (1.0 - river) * smoothstep(0.75, 1.0, swell) * (1.0 - smoothstep(0.2, 1.1, drop)) * smoothstep(0.45, 0.65, lace);
	foam = clamp(foam, 0.0, 1.0) * float(!below);

	vec3 tint = mix(river_tint, sea_tint, clamp(1.0 - river + open_sea, 0.0, 1.0));
	float facing = clamp(dot(below ? -n_view : n_view, VIEW), 0.0, 1.0);
	float fresnel = mix(0.02, 1.0, pow(1.0 - facing, 5.0));

	vec4 mirrored = vec4(0.0);
	if (mirror_steps > 0 && !below) {
		vec3 dir = reflect(-VIEW, normalize(mix(vec3((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), n_view, 0.7)));
		float reach = min(140.0, 12.0 + far * 1.5);
		float jitter = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))));
		float before = 0.0;
		for (int i = 0; i < mirror_steps; i++) {
			float t = (float(i) + jitter) / float(mirror_steps);
			t = t * t * reach + 0.15;
			vec3 at = VERTEX + dir * t;
			vec4 clip = PROJECTION_MATRIX * vec4(at, 1.0);
			vec2 s = clip.xy / clip.w * 0.5 + 0.5;
			if (clip.w <= 0.0 || any(lessThan(s, vec2(0.0))) || any(greaterThan(s, vec2(1.0)))) break;
			float scene = view_at(s, textureLod(depth_tex, s, 0.0).r, INV_PROJECTION_MATRIX).z;
			float step_length = t - before;
			if (at.z < scene && at.z > scene - max(1.2, step_length * 1.6) && scene < VERTEX.z + 1.0) {
				float low = before;    // narrow the hit down
				float high = t;
				for (int k = 0; k < 4; k++) {
					float m = (low + high) * 0.5;
					vec4 c = PROJECTION_MATRIX * vec4(VERTEX + dir * m, 1.0);
					s = c.xy / c.w * 0.5 + 0.5;
					if ((VERTEX + dir * m).z < view_at(s, textureLod(depth_tex, s, 0.0).r, INV_PROJECTION_MATRIX).z) high = m; else low = m;
				}
				vec2 rim = smoothstep(vec2(0.0), vec2(0.10), s) * (1.0 - smoothstep(vec2(0.90), vec2(1.0), s));
				mirrored = vec4(textureLod(screen_tex, s, 0.0).rgb, rim.x * rim.y * (1.0 - smoothstep(0.75, 1.0, t / reach)));
				break;
			}
			before = t;
		}
	}

	float edge = smoothstep(0.0, 0.06, drop);
	float shown = fresnel * mirrored.a * (1.0 - foam);
	ALBEDO = mix(tint * (1.0 - clear) * 0.75, vec3(0.86, 0.89, 0.90), foam);
	EMISSION = (below ? under : under * clear) * (1.0 - foam) * (1.0 - fresnel) + mirrored.rgb * shown;
	NORMAL = below ? -n_view : n_view;
	ROUGHNESS = mix(0.05, 0.7, foam);
	SPECULAR = mix(0.5, 0.2, foam) * (1.0 - mirrored.a * (1.0 - foam));
	ALPHA = edge;
}
