// Holographic dot: it sits at infinity along the sight's axis, seen only through the glass.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;

uniform float view_fov = 60.0;  // 0 draws with the camera's own view angle
uniform float clip_scale = 0.3;
uniform vec3 dot_color : source_color = vec3(1.0, 0.06, 0.03);
uniform float dot_radius = 0.0034;  // as an angle, radians
uniform float ring_radius = 0.0;

varying vec3 axis;

void vertex() {
	axis = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
	if (view_fov > 0.0) {
		float aspect = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
		float focal = 1.0 / tan(radians(view_fov) * 0.5);
		PROJECTION_MATRIX[1][1] = focal * sign(PROJECTION_MATRIX[1][1]);
		PROJECTION_MATRIX[0][0] = focal / aspect * sign(PROJECTION_MATRIX[0][0]);
		Z_CLIP_SCALE = clip_scale;
	}
}

void fragment() {
	float off = length(normalize(VERTEX) - normalize(axis));
	float dot_light = smoothstep(dot_radius, dot_radius * 0.55, off);
	float halo = exp(-off * off / (dot_radius * dot_radius * 7.0)) * 0.35;
	float ring = ring_radius > 0.0 ? smoothstep(0.0006, 0.0, abs(off - ring_radius)) * 0.6 : 0.0;
	vec2 edge = abs(UV - 0.5) * 2.0;
	float tint = 0.035 + 0.1 * pow(max(edge.x, edge.y), 6.0);
	ALBEDO = dot_color * (dot_light * 2.5 + halo + ring) + vec3(0.04, 0.09, 0.12) * tint;
	ALPHA = clamp(tint + dot_light, 0.0, 1.0);
}
