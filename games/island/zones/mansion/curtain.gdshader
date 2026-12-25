shader_type spatial;
// Old cloth that moves in a draught. UV.y runs down from the rail, so the rail stands still.
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(0.32, 0.29, 0.24);

void vertex() {
	float loose = UV.y * UV.y;
	float wave = sin(TIME * 0.9 + UV.x * 5.0) * 0.6 + sin(TIME * 2.3 + UV.x * 11.0 + UV.y * 3.0) * 0.25;
	VERTEX += NORMAL * wave * 0.11 * loose;
}

void fragment() {
	float folds = 0.75 + 0.25 * sin(UV.x * 40.0);
	float dirt = 1.0 - 0.45 * smoothstep(0.55, 1.0, UV.y);
	ALBEDO = tint * folds * dirt;
	ROUGHNESS = 1.0;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
