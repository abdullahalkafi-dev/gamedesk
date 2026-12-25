shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Leaves, blossom, needles and grass. UV2.x is light inside the crown, UV2.y how firmly it is held.
global uniform vec3 car_pos;
uniform sampler2D leaf : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float cut = 0.42;
uniform float fill = 0.25;            // keeps thin leaves visible from far away
uniform float snow = 0.0;
uniform float sway = 0.10;
uniform float bend_away = 0.0;       // grass bends away from the car
uniform float hide_edges = 0.0;       // leaf cards seen from the side would look like paper
uniform float glow_through = 0.55;
varying float pick;
varying vec3 world_n;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	pick = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float loose = 1.0 - UV2.y;
	if (bend_away == 0.0) loose = 1.0;
	float t = TIME * 1.5 + root.x * 0.11 + root.z * 0.08;
	vec3 push = vec3(sin(t) + 0.45 * sin(t * 2.7 + w.y), 0.25 * sin(t * 3.1 + w.x * 2.0), cos(t * 0.8) * 0.6) * sway * loose * clamp((w.y - root.y) * 0.22 + bend_away, 0.0, 1.4);
	if (bend_away > 0.0) {
		vec2 away = root.xz - car_pos.xz;
		float d = length(away);
		push.xz += away / max(d, 0.1) * loose * bend_away * (1.0 - smoothstep(0.7, 2.6, d));
		push.y -= loose * 0.6 * bend_away * (1.0 - smoothstep(0.7, 2.6, d));
	}
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 t = texture(leaf, UV);
	float lod = textureQueryLod(leaf, UV).y;
	ALPHA = clamp(t.a * (1.0 + max(lod, 0.0) * fill), 0.0, 1.0);
	float facing = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
	ALPHA *= mix(1.0, smoothstep(0.10, 0.42, facing), hide_edges);
	ALPHA_SCISSOR_THRESHOLD = cut;
	vec3 col = t.rgb * mix(tint_a, tint_b, pick) * mix(0.42, 1.0, UV2.x);
	float white = snow * 0.9 * smoothstep(0.50, 0.95, world_n.y * 0.75 + (t.r - 0.5) * 0.9) * smoothstep(0.35, 0.8, UV2.x);
	col = mix(col, vec3(0.88, 0.92, 0.97), white);
	ALBEDO = col;
	// the crown is lit as one round shape
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = col * glow_through;
}
