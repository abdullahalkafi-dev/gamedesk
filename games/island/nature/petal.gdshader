shader_type spatial;
render_mode cull_disabled;
// One falling petal: tumbles on its own while the particle system carries it.

uniform sampler2DArray atlas : source_color, filter_linear_mipmap, repeat_disable;

const float LAYER = 20.0;

mat3 turn(vec3 axis, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec3 t = axis * (1.0 - c);
	return mat3(t.x * axis + vec3(c, s * axis.z, -s * axis.y), t.y * axis + vec3(-s * axis.z, c, s * axis.x),
		t.z * axis + vec3(s * axis.y, -s * axis.x, c));
}

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 axis = normalize(vec3(sin(id * 1.7), 0.4, cos(id * 2.3)));
	mat3 spin = turn(axis, TIME * (1.4 + fract(id * 0.37) * 2.2) + id);
	VERTEX = spin * VERTEX;
	NORMAL = spin * NORMAL;
}

void fragment() {
	vec4 tex = texture(atlas, vec3(UV, LAYER));
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = tex.rgb * 0.92;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = tex.rgb * 0.6;
}
