shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front, fog_disabled, shadows_disabled;

// Light thrown down on a street: a street lamp's pool, a searchlight's. Each
// instance is a unit cylinder (radius 1, one metre tall) scaled to the pool,
// and lights whatever solid surface it covers, on any slope. The instance's
// colour is the light's; its alpha is how sharp the edge is.

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float tallest_lit_metres = 6.0;

varying flat vec3 centre;
varying flat float radius;

void vertex() {
	centre = MODEL_MATRIX[3].xyz;
	radius = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 lit = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz - centre;
	float off = length(lit.xz) / radius;
	float soft = 1.0 - smoothstep(0.0, 1.0, off);
	float hard = (1.0 - smoothstep(0.86, 1.0, off)) * (0.72 + 0.28 * soft);
	float low = 1.0 - smoothstep(tallest_lit_metres * 0.5, tallest_lit_metres, lit.y);
	ALBEDO = COLOR.rgb * mix(soft * soft, hard, COLOR.a) * low;
}
