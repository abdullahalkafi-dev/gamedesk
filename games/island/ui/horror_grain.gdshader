// Cold colour, film grain and dark corners over the picture, and the slats one peers through while hidden.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float hidden = 0.0;

void fragment() {
	vec3 colour = texture(screen, SCREEN_UV).rgb;
	float grey = dot(colour, vec3(0.299, 0.587, 0.114));
	colour = mix(colour, vec3(grey), 0.28) * vec3(0.90, 0.98, 1.10);
	float grain = fract(sin(dot(FRAGCOORD.xy + fract(TIME * 7.0) * 311.0, vec2(12.9898, 78.233))) * 43758.5453);
	colour += (grain - 0.5) * 0.045;
	vec2 from_middle = SCREEN_UV - 0.5;
	colour *= 1.0 - smoothstep(0.28, 0.85, length(from_middle * vec2(1.0, 1.15))) * 0.7;
	if (hidden > 0.0) {
		// Two boards with a gap between them.
		float gap = 1.0 - smoothstep(0.09, 0.14, abs(from_middle.x + sin(SCREEN_UV.y * 9.0) * 0.004));
		float board = 0.012 + 0.012 * fract(sin(floor(SCREEN_UV.x * 90.0)) * 91.7);
		colour = mix(colour, mix(vec3(board, board * 0.75, board * 0.5), colour, gap), hidden);
	}
	COLOR = vec4(colour, 1.0);
}
