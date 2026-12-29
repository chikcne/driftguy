shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, blend_mix;
stencil_mode read, compare_equal, 2;

// Fine architectural drafting ink around background scenery (stencil=2).
// Deliberately finer and softer than mover_outline.gdshader (stencil=1) so
// cel-shaded moving objects always read first.

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 ink : source_color = vec4(0.24, 0.16, 0.12, 0.72);
uniform float line_width_at_1080 = 1.05;

const float REFERENCE_SCREEN_LINES = 1080.0;
const float MIN_LINE_SCALE = 0.55;
const float FAINTEST_EDGE = 0.00075;
const float FULL_EDGE = 0.0024;
const float CONCAVE_WEIGHT = 0.5;
const float FAR_FADE_START = 0.006;
const float FAR_FADE_END = 0.0025;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 px = vec2(line_width_at_1080 * max(VIEWPORT_SIZE.y / REFERENCE_SCREEN_LINES, MIN_LINE_SCALE)) / VIEWPORT_SIZE;
	float here = texture(depth_tex, SCREEN_UV).r;
	float left = texture(depth_tex, SCREEN_UV - vec2(px.x, 0.0)).r;
	float right = texture(depth_tex, SCREEN_UV + vec2(px.x, 0.0)).r;
	float up = texture(depth_tex, SCREEN_UV - vec2(0.0, px.y)).r;
	float down = texture(depth_tex, SCREEN_UV + vec2(0.0, px.y)).r;
	float lap_x = (left + right - 2.0 * here) / max(here, 0.00001);
	float lap_y = (up + down - 2.0 * here) / max(here, 0.00001);
	// Reverse-Z: negative Laplacian marks outer silhouettes & convex ridges;
	// positive Laplacian marks concave architectural corners & joints.
	float convex = max(-lap_x, 0.0) + max(-lap_y, 0.0);
	float concave = max(lap_x, 0.0) + max(lap_y, 0.0);
	float edge = max(convex, concave * CONCAVE_WEIGHT);
	float distance_fade = smoothstep(FAR_FADE_END, FAR_FADE_START, here);
	ALBEDO = ink.rgb;
	ALPHA = ink.a * smoothstep(FAINTEST_EDGE, FULL_EDGE, edge) * distance_fade;
}
