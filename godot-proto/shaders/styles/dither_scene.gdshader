shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/styles/scene_common.gdshaderinc"

uniform vec3 soot : source_color = vec3(0.05, 0.03, 0.03);
uniform float dune_height_range_metres = 6.5;
uniform float dune_bands = 4.0;
uniform float lowest_dune_brightness = 0.585;
uniform float highest_dune_brightness = 0.835;
uniform float shadowed_sand_brightness = 0.36;
uniform float outline_width_at_1080 = 2.4;

const float DISPLAY_GAMMA = 2.2;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	Surface s = read_surface(SCREEN_UV, VIEWPORT_SIZE, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, outline_width_at_1080);
	vec3 color = s.lit_color;
	if (is_bare_sand(s)) {
		float height = clamp(smooth_terrain_height(s.world_position.xz) / dune_height_range_metres + 0.5, 0.0, 0.999);
		float band = floor(height * dune_bands) / (dune_bands - 1.0);
		float brightness = mix(lowest_dune_brightness, highest_dune_brightness, band);
		brightness = mix(brightness, shadowed_sand_brightness, step(0.5, cast_shadow_on_sand(s)));
		color = vec3(pow(brightness, DISPLAY_GAMMA));
	}
	ALBEDO = mix(color, soot, s.outline_outside_nearer_object);
}
