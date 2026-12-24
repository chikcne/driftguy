shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// A shaft of light standing in the air of a garage (GarageAir.shaft). It adds
// its colour to what is behind it and writes no depth. UV.x runs across a face
// of the shaft and UV.y down it, from the opening to the floor; the vertex
// colour's alpha is how bright it is at that end.

uniform float strength = 0.2;
uniform float edge_softness = 0.18;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	float soft = smoothstep(0.0, edge_softness, UV.x) * smoothstep(1.0, 1.0 - edge_softness, UV.x);
	float streaks = 0.8 + 0.2 * sin(UV.x * 23.0 + sin(UV.x * 7.0) * 2.0);
	// Fades out close to the camera, so orbiting through one does not flash.
	float near = smoothstep(0.5, 2.5, -VERTEX.z);
	ALBEDO = to_linear(COLOR.rgb) * COLOR.a * strength * soft * streaks * near;
}
