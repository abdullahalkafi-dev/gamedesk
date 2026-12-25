// Bounce light baked in Blender, stored on UV2. Replaces the sky's ambient light on static surfaces.
uniform sampler2D lightmap : filter_linear, repeat_disable;

// A lightmap has no direction, so bumps would look flat in shade.
// Brighten texels that tilt towards the sky and darken those that tilt away.
vec4 baked_light(vec2 uv2, vec3 bump, vec3 tangent, vec3 binormal, vec3 normal, mat4 view) {
	vec3 bumped = normalize(tangent * bump.x + binormal * bump.y + normal * bump.z);
	vec3 sky = normalize((view * vec4(0.35, 1.0, -0.2, 0.0)).xyz);
	float tilt = clamp(1.0 + 1.1 * dot(bumped - normal, sky), 0.35, 1.7);
	return vec4(texture(lightmap, uv2).rgb * tilt, 1.0);
}

vec3 unpack_bump(vec4 texel, float strength) {
	vec2 xy = (texel.xy * 2.0 - 1.0) * strength;
	return vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy))));
}
