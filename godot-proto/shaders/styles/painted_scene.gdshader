shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/styles/scene_common.gdshaderinc"

uniform vec3 sand_cool : source_color = vec3(0.89, 0.55, 0.50);
uniform vec3 sand_warm : source_color = vec3(0.97, 0.74, 0.44);
uniform vec3 sand_sunlit : source_color = vec3(1.0, 0.90, 0.66);
uniform vec3 shadow_pigment : source_color = vec3(0.33, 0.27, 0.62);
uniform float dune_height_range_metres = 6.5;
uniform float daub_metres = 1.7;
uniform float daub_stretch = 3.4;
uniform float daub_contrast = 0.2;
uniform float object_saturation = 1.3;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 daub_variation(vec2 world_xz, vec2 flow) {
	vec2 across = vec2(-flow.y, flow.x);
	vec2 p = vec2(dot(world_xz, flow) / (daub_metres * daub_stretch), dot(world_xz, across) / daub_metres);
	p.x += floor(p.y) * 0.37;
	p.y += value_noise(p * 0.7) * 1.5;
	vec2 cell = floor(p);
	float value_shift = hash21(cell) - 0.5;
	float hue_shift = hash21(cell + 71.0) - 0.5;
	return vec3(1.0 + value_shift * daub_contrast + hue_shift * 0.1, 1.0 + value_shift * daub_contrast, 1.0 + value_shift * daub_contrast - hue_shift * 0.2);
}

void fragment() {
	Surface s = read_surface(SCREEN_UV, VIEWPORT_SIZE, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, 1.0);
	vec3 color;
	if (is_bare_sand(s)) {
		vec2 xz = s.world_position.xz;
		float height = clamp(smooth_terrain_height(xz) / dune_height_range_metres + 0.5 + (value_noise(xz * 0.12) - 0.5) * 0.3, 0.0, 1.0);
		color = height < 0.5 ? mix(sand_cool, sand_warm, height * 2.0) : mix(sand_warm, sand_sunlit, height * 2.0 - 1.0);
		color *= daub_variation(xz, vec2(0.82, 0.57)) * daub_variation(xz * 2.3 + 40.0, vec2(0.57, -0.82));
		color = mix(color, shadow_pigment * daub_variation(xz * 1.7 + 30.0, vec2(0.82, 0.57)), cast_shadow_on_sand(s) * 0.8);
	} else {
		color = with_saturation(s.lit_color, object_saturation);
	}
	ALBEDO = color;
}
