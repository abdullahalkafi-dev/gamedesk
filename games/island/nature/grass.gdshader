shader_type spatial;
render_mode cull_disabled;
// Grass, rice and reeds: modelled blades that wave, bend away from the player and take the ground's colour at the root.
// Vertex colour: R shade, G sway, B flutter, A random. UV2: atlas layer, tint.
// Instance custom data: ground colour in rgb, how strongly it shows in a.
#include "res://nature/common.gdshaderinc"

global uniform vec3 player_pos;
global uniform vec4 wash;             // rotor wash: the ground under it and its strength

uniform sampler2DArray atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float backlight = 0.5;

varying flat float away;
varying flat vec4 ground;

void vertex() {
	away = distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	ground = INSTANCE_CUSTOM;
	VERTEX = sway(VERTEX, COLOR, MODEL_MATRIX, TIME);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 from_player = world.xz - player_pos.xz;
	float reach = length(from_player);
	float near = (1.0 - smoothstep(0.25, 1.2, reach)) * step(abs(world.y - player_pos.y), 2.0) * COLOR.g;
	vec3 push = vec3(from_player.x, 0.0, from_player.y) / max(reach, 0.05) * near * 0.55;
	push.y = -near * 0.25;
	vec2 from_rotor = world.xz - wash.xz;
	float out_ = length(from_rotor);
	float blown = wash.w * (1.0 - smoothstep(4.0, 11.0, out_)) * step(abs(world.y - wash.y), 3.0) * COLOR.g;
	float shiver = 0.75 + 0.25 * sin(TIME * 17.0 - out_ * 4.0);
	push.xz += from_rotor / max(out_, 0.05) * blown * shiver * 0.6;
	push.y -= blown * 0.3;
	mat3 basis = mat3(MODEL_MATRIX);
	VERTEX += transpose(basis) * push / dot(basis[0], basis[0]);
	// Copies outside their distance band cost no pixels at all.
	if (away < fade_in.x || away > fade_out.y) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (faded(away, FRAGCOORD.xy)) {
		discard;
	}
	vec3 color = texture(atlas, vec3(UV, round(UV2.x))).rgb * TINTS[int(round(UV2.y))];
	color *= mix(vec3(0.85, 0.9, 0.85), vec3(1.12, 1.1, 1.0), COLOR.a);
	color = mix(color, ground.rgb, ground.a * (1.0 - smoothstep(0.0, 0.75, COLOR.g)));
	ALBEDO = color * mix(0.55, 1.0, COLOR.r) * (1.0 - 0.22 * wetness);
	ROUGHNESS = mix(0.85, 0.5, wetness);
	SPECULAR = 0.15;
	BACKLIGHT = color * backlight * COLOR.g;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
