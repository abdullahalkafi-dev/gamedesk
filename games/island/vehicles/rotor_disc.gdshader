shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, unshaded;
// A turning rotor as the eye sees it: a faint disc, four soft streaks and a yellow ring at the tips.

global uniform float night;

uniform float strength = 0.0;
uniform float turn = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x) + turn + r * 0.5;
	float streak = pow(abs(cos(angle * 2.0)), 18.0);
	float ring = step(0.9, r) * step(r, 0.97);
	float disc = smoothstep(0.1, 0.18, r) * (1.0 - smoothstep(0.98, 1.0, r));
	ALBEDO = mix(vec3(0.05), vec3(0.7, 0.5, 0.1), ring) * mix(1.0, 0.25, night);
	ALPHA = disc * strength * (0.08 + 0.2 * streak + 0.14 * ring) * mix(1.0, 0.35, night);
}
