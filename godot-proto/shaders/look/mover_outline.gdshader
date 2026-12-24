shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, blend_mix;
stencil_mode read, compare_equal, 1;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 ink : source_color = vec4(0.17, 0.11, 0.1, 0.85);
uniform float line_width_at_1080 = 1.4;

const float REFERENCE_SCREEN_LINES = 1080.0;
const float MIN_LINE_SCALE = 0.6;
const float FAINTEST_EDGE = 0.0009;
const float FULL_EDGE = 0.0026;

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
	float flat_face_is_zero_x = (left + right - 2.0 * here) / here;
	float flat_face_is_zero_y = (up + down - 2.0 * here) / here;
	float neighbours_farther = max(-flat_face_is_zero_x, 0.0) + max(-flat_face_is_zero_y, 0.0);
	ALBEDO = ink.rgb;
	ALPHA = ink.a * smoothstep(FAINTEST_EDGE, FULL_EDGE, neighbours_farther);
}
