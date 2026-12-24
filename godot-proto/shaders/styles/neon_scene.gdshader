shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/styles/scene_common.gdshaderinc"

uniform vec3 night : source_color = vec3(0.07, 0.03, 0.16);
uniform vec3 wire_low : source_color = vec3(1.0, 0.12, 0.62);
uniform vec3 wire_high : source_color = vec3(0.1, 0.85, 1.0);
uniform vec3 unlit_object_tint = vec3(0.8, 0.7, 1.25);
uniform vec3 default_edge : source_color = vec3(0.35, 0.9, 1.0);
uniform float minor_wire_glow = 0.32;
uniform float major_wire_glow = 1.25;
uniform float cells_per_major_wire = 4.0;
uniform float wire_halo = 0.12;
uniform float edge_glow = 3.8;
uniform float object_fill = 0.95;
uniform float dune_height_range_metres = 6.5;
uniform float outline_width_at_1080 = 1.4;
uniform float pulse_speed = 1.4;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float distance_to_grid_line_in_pixels(vec2 grid) {
	vec2 t = fract(grid);
	vec2 pixel = max(fwidth(grid), vec2(0.00001));
	return min(min(t.x, 1.0 - t.x) / pixel.x, min(t.y, 1.0 - t.y) / pixel.y);
}

float glow_of_line(float distance_in_pixels) {
	return 1.0 - smoothstep(0.3, 1.0, distance_in_pixels) + exp(-distance_in_pixels * 0.35) * wire_halo;
}

vec3 neon_of(vec3 c) {
	float brightest = max(c.r, max(c.g, c.b));
	float dimmest = min(c.r, min(c.g, c.b));
	float saturation = brightest > 0.0 ? (brightest - dimmest) / brightest : 0.0;
	vec3 pure = (c - dimmest * 0.85) / max(brightest - dimmest * 0.85, 0.0001);
	return mix(default_edge, pure, smoothstep(0.18, 0.45, saturation));
}

void fragment() {
	Surface s = read_surface(SCREEN_UV, VIEWPORT_SIZE, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, outline_width_at_1080);
	vec3 color;
	if (is_bare_sand(s)) {
		vec2 xz = s.world_position.xz;
		float height = smooth_terrain_height(xz) / dune_height_range_metres + 0.5;
		vec3 wire = mix(wire_low, wire_high, smoothstep(0.2, 0.8, height));
		vec2 grid = sim_grid_from_world(xz);
		float minor = glow_of_line(distance_to_grid_line_in_pixels(grid)) * minor_wire_glow;
		float major = glow_of_line(distance_to_grid_line_in_pixels(grid / cells_per_major_wire)) * major_wire_glow;
		float pulse = 0.75 + 0.25 * sin(xz.x * 0.06 - xz.y * 0.045 - TIME * pulse_speed);
		float in_shadow = cast_shadow_on_sand(s);
		color = night * (0.5 + 0.9 * height) * (1.0 - 0.6 * in_shadow) + wire * max(minor, major) * pulse * (1.0 - 0.75 * in_shadow);
	} else {
		vec3 neon = neon_of(s.lit_color);
		vec3 fill = s.lit_color * sqrt(max(luma(s.lit_color), 0.0)) * object_fill * unlit_object_tint + neon * 0.06;
		color = mix(fill, neon * edge_glow, s.crease_or_inner_silhouette);
	}
	ALBEDO = color;
}
