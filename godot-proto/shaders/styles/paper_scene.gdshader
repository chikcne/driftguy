shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/styles/scene_common.gdshaderinc"

uniform vec3 sheet_deep : source_color = vec3(0.70, 0.33, 0.24);
uniform vec3 sheet_mid : source_color = vec3(0.92, 0.62, 0.36);
uniform vec3 sheet_top : source_color = vec3(0.99, 0.91, 0.74);
uniform vec3 cut_edge : source_color = vec3(1.0, 0.98, 0.93);
uniform vec3 shadow_tint : source_color = vec3(0.36, 0.22, 0.30);
uniform float layer_height_metres = 0.75;
uniform float dune_height_range_metres = 6.0;
uniform float near_shadow_metres = 0.35;
uniform float far_shadow_metres = 1.1;
uniform float lit_rim_metres = 0.14;
uniform float outline_width_at_1080 = 2.4;
uniform float fold_darkening = 0.25;
uniform float fibre_strength = 0.08;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float layer_at(vec2 world_xz) {
	return floor(smooth_terrain_height(world_xz) / layer_height_metres);
}

vec3 sheet_color(float layer) {
	float t = clamp(layer * layer_height_metres / dune_height_range_metres + 0.5, 0.0, 1.0);
	vec3 base = t < 0.5 ? mix(sheet_deep, sheet_mid, t * 2.0) : mix(sheet_mid, sheet_top, t * 2.0 - 1.0);
	return base * (0.93 + 0.14 * hash21(vec2(layer, 3.0)));
}

float fibres(vec2 world_xz, float layer) {
	float turn = hash21(vec2(layer, 9.0)) * 3.14159;
	vec2 along = vec2(cos(turn), sin(turn));
	vec2 across = vec2(-along.y, along.x);
	vec2 p = vec2(dot(world_xz, along) * 1.2, dot(world_xz, across) * 7.0);
	return value_noise(p) * 0.6 + value_noise(world_xz * 11.0) * 0.4 - 0.5;
}

void fragment() {
	Surface s = read_surface(SCREEN_UV, VIEWPORT_SIZE, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, outline_width_at_1080);
	vec3 color;
	if (is_bare_sand(s)) {
		vec2 xz = s.world_position.xz;
		vec2 toward_sun = normalize(direction_to_sun.xz);
		float layer = layer_at(xz);
		color = sheet_color(layer) * (1.0 + fibres(xz, layer) * fibre_strength * 2.0);
		float under_upper_sheet = 0.42 * step(layer + 0.5, layer_at(xz + toward_sun * near_shadow_metres))
			+ 0.2 * step(layer + 0.5, layer_at(xz + toward_sun * far_shadow_metres));
		float under_object = cast_shadow_on_sand(s) * 0.45;
		color = mix(color, shadow_tint, max(under_upper_sheet, under_object));
		float sunlit_rim = step(layer_at(xz + toward_sun * lit_rim_metres), layer - 0.5);
		color = mix(color, cut_edge, sunlit_rim * 0.8);
		color = mix(color, cut_edge, s.outline_outside_nearer_object);
	} else {
		color = posterized(s.lit_color, 5.0);
		color *= 1.0 - s.crease_or_inner_silhouette * fold_darkening;
		color = mix(color, cut_edge, s.outline_outside_nearer_object);
	}
	ALBEDO = color;
}
