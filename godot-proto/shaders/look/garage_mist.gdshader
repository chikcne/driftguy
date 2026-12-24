shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Mist lying over the floor of a garage (GarageAir.mist): a few level sheets,
// each a slow drift of soft patches that add their colour to what is behind
// them. The vertex colour's red is which sheet it is and its alpha how much of
// the mist it carries; UV runs across the sheet, which fades at its edges.

uniform vec3 mist_color : source_color = vec3(0.6, 0.85, 1.0);
uniform float strength = 0.12;
uniform float patch_metres = 1.7;
uniform float drift = 0.12;
uniform float edge_softness = 0.22;

varying vec3 world_position;

float speckle(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float smooth_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(speckle(cell), speckle(cell + vec2(1.0, 0.0)), f.x),
		mix(speckle(cell + vec2(0.0, 1.0)), speckle(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float sheet = COLOR.r * 10.0;
	vec2 at = world_position.xz / patch_metres + vec2(sheet * 3.7, sheet * 1.9);
	vec2 way = vec2(cos(sheet * 2.1), sin(sheet * 2.1)) * TIME * drift;
	float patches = smooth_noise(at + way) * 0.65 + smooth_noise(at * 2.3 - way * 1.4) * 0.35;
	patches = smoothstep(0.25, 0.85, patches);
	vec2 inset = min(UV, vec2(1.0) - UV);
	float edge = smoothstep(0.0, edge_softness, inset.x) * smoothstep(0.0, edge_softness, inset.y);
	// Fades out close to the camera, so orbiting low does not flash.
	float near = smoothstep(0.5, 2.5, -VERTEX.z);
	ALBEDO = mist_color * COLOR.a * strength * patches * edge * near;
}
