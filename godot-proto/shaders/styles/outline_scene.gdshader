shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/styles/scene_common.gdshaderinc"

uniform vec3 line_color : source_color = vec3(0.05, 0.05, 0.08);
uniform float outline_width_at_1080 = 1.4;
uniform float outline_opacity = 1.0;
uniform float crease_opacity = 0.5;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	Surface s = read_surface(SCREEN_UV, VIEWPORT_SIZE, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, outline_width_at_1080);
	float line = max(s.outline_outside_nearer_object * outline_opacity, s.crease_or_inner_silhouette * crease_opacity);
	ALBEDO = mix(s.lit_color, line_color, line);
}
