// Soft smoke card that always faces the camera. It darkens at night and fades into the ground.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D puff : source_color, filter_linear_mipmap;
uniform float fade = 1.0;
uniform float ground = 0.0;
uniform vec3 smoke_color : source_color = vec3(0.66, 0.66, 0.68);
global uniform float night;

varying float height;
varying float rise;

void vertex() {
	float turn = INSTANCE_CUSTOM.x * 6.283 + TIME * (INSTANCE_CUSTOM.y - 0.5) * 0.35;
	vec2 p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 corner = centre + vec3(p * size, 0.0);
	height = (INV_VIEW_MATRIX * vec4(corner, 1.0)).y;
	rise = VERTEX.y / 1.2;
	POSITION = PROJECTION_MATRIX * vec4(corner, 1.0);
	VERTEX = corner;
}

void fragment() {
	vec4 t = texture(puff, UV);
	float near = smoothstep(0.2, 1.4, -VERTEX.z);
	ALBEDO = smoke_color * (0.55 + 0.45 * t.r + 0.3 * rise) * mix(1.0, 0.18, night);
	ALPHA = clamp(t.a * 1.5, 0.0, 0.96) * fade * near * smoothstep(0.0, 0.55, height - ground);
}
