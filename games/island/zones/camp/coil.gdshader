shader_type spatial;
render_mode cull_disabled;
// A roll of barbed wire drawn on a tube: UV.x runs along it in metres, UV.y once round it.

void fragment() {
	float turn = UV.x * 4.2;
	float one = abs(fract(turn - UV.y) - 0.5);
	float two = abs(fract(turn * 0.93 + UV.y + 0.3) - 0.5);
	float barb = step(abs(fract(UV.y * 9.0) - 0.5), 0.1);
	float width = 0.033 + barb * 0.05 + min(fwidth(turn) * 0.35, 0.05);
	ALPHA = step(min(one, two), width);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = vec3(0.3, 0.3, 0.28);
	METALLIC = 0.6;
	ROUGHNESS = 0.45;
}
