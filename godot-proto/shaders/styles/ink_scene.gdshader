shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/styles/scene_common.gdshaderinc"

uniform vec3 ink : source_color = vec3(0.13, 0.11, 0.22);
uniform vec3 dune_low : source_color = vec3(0.95, 0.66, 0.58);
uniform vec3 dune_mid : source_color = vec3(0.98, 0.84, 0.66);
uniform vec3 dune_high : source_color = vec3(1.0, 0.96, 0.84);
uniform vec3 shadow_wash : source_color = vec3(0.50, 0.55, 0.86);
uniform float contour_interval_metres = 0.9;
uniform float dune_height_range_metres = 6.5;
uniform float outline_width_at_1080 = 1.4;
uniform float crease_opacity = 0.6;
uniform float stipple_cell_metres = 0.55;
uniform float stipple_radius = 0.2;
uniform float stipple_max_density = 0.6;
uniform float contour_line_pixels = 0.9;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 dune_tone(float contour_band) {
	float height = contour_band * contour_interval_metres;
	float t = clamp(height / dune_height_range_metres + 0.5, 0.0, 1.0);
	return t < 0.5 ? mix(dune_low, dune_mid, t * 2.0) : mix(dune_mid, dune_high, t * 2.0 - 1.0);
}

float stipple(vec2 world_xz, float density) {
	vec2 grid = world_xz / stipple_cell_metres;
	vec2 cell = floor(grid);
	vec2 jitter = vec2(hash21(cell + 17.0), hash21(cell + 41.0)) - 0.5;
	float dot_shape = 1.0 - smoothstep(stipple_radius * 0.7, stipple_radius, length(fract(grid) - 0.5 - jitter * 0.5));
	return dot_shape * step(hash21(cell), density);
}

void fragment() {
	Surface s = read_surface(SCREEN_UV, VIEWPORT_SIZE, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, outline_width_at_1080);
	vec3 color;
	if (is_bare_sand(s)) {
		float contours = smooth_terrain_height(s.world_position.xz) / contour_interval_metres;
		float band = floor(contours);
		float into_band = contours - band;
		float distance_to_contour = min(into_band, 1.0 - into_band) / max(fwidth(contours), 0.00001);
		float contour_line = 1.0 - smoothstep(contour_line_pixels * 0.5, contour_line_pixels, distance_to_contour);
		float dots = stipple(s.world_position.xz, stipple_max_density * (1.0 - into_band) * (1.0 - into_band));
		color = mix(dune_tone(band), shadow_wash, step(0.5, cast_shadow_on_sand(s)));
		color = mix(color, ink, max(contour_line * 0.8, dots * 0.75));
	} else {
		color = with_saturation(posterized(s.lit_color, 4.0), 1.15);
	}
	float line = max(s.outline_outside_nearer_object, s.crease_or_inner_silhouette * crease_opacity);
	ALBEDO = mix(color, ink, line);
}
