shader_type spatial;
render_mode cull_disabled;
// Moves each instance round a circle: custom data is start angle, radius, height and pace.

uniform float speed = 1.0;
uniform float flap = 0.0;
uniform float wiggle = 0.0;
uniform float bob = 0.0;

void vertex() {
	float angle = INSTANCE_CUSTOM.x + TIME * speed * INSTANCE_CUSTOM.w / INSTANCE_CUSTOM.y;
	vec3 ahead = vec3(-sin(angle), 0.0, cos(angle));
	vec3 right = vec3(ahead.z, 0.0, -ahead.x);
	vec3 shape = VERTEX;
	shape.y += abs(shape.x) * sin(TIME * 7.0 + INSTANCE_CUSTOM.x * 9.0) * flap;
	shape.x += sin(shape.z * 18.0 + TIME * 6.0 + INSTANCE_CUSTOM.x * 5.0) * wiggle * step(shape.z, 0.05);
	vec3 centre = vec3(cos(angle), 0.0, sin(angle)) * INSTANCE_CUSTOM.y;
	centre.y = INSTANCE_CUSTOM.z + sin(angle * 3.0 + INSTANCE_CUSTOM.x) * bob;
	VERTEX = centre + right * shape.x + vec3(0.0, shape.y, 0.0) + ahead * shape.z;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.7;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
