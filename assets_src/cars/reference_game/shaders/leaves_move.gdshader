shader_type particles;
render_mode keep_data, disable_velocity, disable_force;
// Loose leaves, petals or snow in a square around the car. They lie on the ground,
// are blown away by the passing car, tumble, and settle again.
// CUSTOM: x spin angle, y seconds on the ground, z how far tipped over, w spin speed
global uniform vec3 car_pos;
global uniform vec3 car_vel;
uniform sampler2D ground : repeat_disable, filter_linear;
uniform vec2 map_origin;
uniform vec2 map_size;
uniform float map_cell = 2.0;
uniform vec3 center;
uniform float window = 30.0;
uniform float size = 0.12;
uniform float road_cover = 0.6;      // how many lie on the road itself
uniform float fall = 0.1;            // share that keeps falling from the trees
uniform float fall_speed = 1.2;
uniform float rest = 6.0;            // seconds on the ground before falling again
uniform vec3 wind = vec3(0.5, 0.0, 0.25);
uniform vec4 color_a : source_color;
uniform vec4 color_b : source_color;

float hash(float a, float b) {
	uint v = floatBitsToUint(a + 1.5) * 1664525u + floatBitsToUint(b + 3.25) * 22695477u + 1013904223u;
	v = (v ^ (v >> 16u)) * 2246822519u;
	v = (v ^ (v >> 13u)) * 3266489917u;
	return float((v ^ (v >> 16u)) & 0xFFFFFFu) / 16777216.0;
}

vec2 land(vec2 p) {
	return textureLod(ground, ((p - map_origin) / map_cell + 0.5) / map_size, 0.0).rg;
}

float cover(vec2 p, float d, float r) {
	// thin on the driving line, thick along the edges, in drifts
	float want = mix(road_cover * 0.55, road_cover, smoothstep(1.2, 4.5, d));
	want = mix(want, 1.0, smoothstep(4.8, 6.2, d)) * mix(1.0, 0.55, smoothstep(9.0, 20.0, d));
	want *= 0.70 + 0.30 * sin(p.x * 0.31 + sin(p.y * 0.23) * 2.0) * sin(p.y * 0.27 + 1.3);
	return step(r, want);
}

void start() {
	float id = float(INDEX);
	vec2 p = center.xz + (vec2(hash(id, 1.0), hash(id, 2.0)) * 2.0 - 1.0) * window;
	vec2 g = land(p);
	bool falling = hash(id, 3.0) < fall;
	float high = falling ? hash(id, 4.0) * 10.0 : 0.012;
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = vec3(p.x, g.x + high, p.y);
	VELOCITY = vec3(0.0);
	CUSTOM = vec4(hash(id, 5.0) * TAU, 0.0, falling ? 1.0 : 0.0, 2.0 + hash(id, 6.0) * 7.0);
	COLOR = mix(color_a, color_b, hash(id, 7.0));
	COLOR.rgb *= 0.75 + 0.35 * hash(id, 8.0);
	COLOR.a = falling ? 1.0 : cover(p, g.y, hash(id, 9.0));
}

void process() {
	float id = float(INDEX);
	float dt = min(DELTA, 0.05);
	vec3 pos = TRANSFORM[3].xyz;
	vec3 vel = VELOCITY;
	bool falling = hash(id, 3.0) < fall;
	// keep the square around the car filled
	vec2 rel = pos.xz - center.xz;
	vec2 inside = mod(rel + window, 2.0 * window) - window;
	if (distance(rel, inside) > 0.01) {
		pos.xz = center.xz + inside;
		vec2 g0 = land(pos.xz);
		pos.y = g0.x + (falling ? hash(id, TIME) * 10.0 : 0.012);
		vel = vec3(0.0);
		CUSTOM.y = 0.0;
		CUSTOM.z = falling ? 1.0 : 0.0;
		COLOR.a = falling ? 1.0 : cover(pos.xz, g0.y, hash(id, floor(pos.x * 3.0) + pos.z));
	}
	vec2 g = land(pos.xz);
	// the air pushed aside and dragged along by the car
	float speed = length(car_vel);
	vec3 d = pos - car_pos;
	if (speed > 1.5 && dot(d, d) < 150.0) {
		vec3 dir = car_vel / speed;
		float along = dot(d, dir);
		vec3 out_ = d - dir * along;
		out_.y = 0.0;
		float lat = length(out_);
		out_ /= max(lat, 0.05);
		float near = (1.0 - smoothstep(0.7, 2.7 + max(-along, 0.0) * 0.12, lat)) * (1.0 - smoothstep(0.6, 2.6, abs(d.y - 0.4)));
		near *= smoothstep(-9.5, -2.0, along) * (1.0 - smoothstep(2.0, 3.0, along));
		float r = hash(id, floor(TIME * 9.0));
		float swirl = sin(TIME * 9.0 + id);
		vec3 push = out_ * (0.75 + 0.7 * r) + dir * (along < 0.0 ? 0.65 : 0.25) + vec3(0.0, 0.40 + 0.75 * r, 0.0) + cross(dir, vec3(0.0, 1.0, 0.0)) * swirl * 0.35;
		vel += push * near * speed * dt * 5.5;
		float top = 1.5 + speed * 0.55;
		vel *= min(1.0, top / max(length(vel), 0.01));
	}
	float above = pos.y - g.x;
	if (above > 0.02 || length(vel) > 0.25) {
		vec3 air = wind + vec3(sin(TIME * 2.1 + id), 0.0, cos(TIME * 1.7 + id * 1.3)) * 0.45;
		air.y = -fall_speed * (0.75 + 0.5 * hash(id, 11.0));
		vel = mix(vel, air, 1.0 - exp(-1.9 * dt));
		CUSTOM.x += CUSTOM.w * dt;
		CUSTOM.z = mix(CUSTOM.z, 1.0, 1.0 - exp(-7.0 * dt));
	}
	pos += vel * dt;
	if (pos.y <= g.x + 0.012) {
		pos.y = g.x + 0.012;
		vel.y = 0.0;
		vel.xz *= exp(-6.0 * dt);
		CUSTOM.z = mix(CUSTOM.z, 0.0, 1.0 - exp(-10.0 * dt));
		CUSTOM.y += dt;
		if (falling && CUSTOM.y > rest * (0.5 + hash(id, 12.0))) {      // the next one falls from the tree
			pos.y = g.x + 6.0 + 4.0 * hash(id, TIME);
			CUSTOM.y = 0.0;
			CUSTOM.z = 1.0;
		}
	}
	float tip = CUSTOM.z * (CUSTOM.x * 1.3 + 1.0) + (1.0 - CUSTOM.z) * (hash(id, 13.0) - 0.5) * 0.5;
	float yaw = CUSTOM.x * 0.6 + id;
	float edge = 1.0 - smoothstep(window - 7.0, window - 1.0, max(abs(pos.x - center.x), abs(pos.z - center.z)));
	float s = size * (0.7 + 0.6 * hash(id, 14.0)) * step(0.5, COLOR.a) * edge;
	mat3 ry = mat3(vec3(cos(yaw), 0.0, -sin(yaw)), vec3(0.0, 1.0, 0.0), vec3(sin(yaw), 0.0, cos(yaw)));
	mat3 rx = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(tip), sin(tip)), vec3(0.0, -sin(tip), cos(tip)));
	mat3 m = ry * rx * max(s, 0.0001);
	TRANSFORM[0].xyz = m[0];
	TRANSFORM[1].xyz = m[1];
	TRANSFORM[2].xyz = m[2];
	TRANSFORM[3].xyz = pos;
	VELOCITY = vel;
}
