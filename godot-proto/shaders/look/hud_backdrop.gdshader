shader_type canvas_item;

#include "res://shaders/look/paint_common.gdshaderinc"

// The wash laid over the game behind a menu. The rect's own colour is brushed
// on in the ground's gouache strokes and leans towards the violet the world's
// shadows are painted in, so a menu reads as shade falling over the scene.

uniform vec3 shadow_pigment : source_color = vec3(0.11, 0.075, 0.25);
uniform float pigment_share = 0.34;
uniform float stroke_contrast = 0.16;
uniform float thin_paint = 0.04;

const vec2 BROAD_STROKE_SCREEN_HEIGHTS = vec2(0.62, 0.15);
const vec2 FINE_STROKE_SCREEN_HEIGHTS = vec2(0.27, 0.06);

void fragment() {
	vec2 in_screen_heights = SCREEN_UV * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	Stroke broad = brush_stroke_at(in_screen_heights, vec2(0.82, 0.57), BROAD_STROKE_SCREEN_HEIGHTS.x, BROAD_STROKE_SCREEN_HEIGHTS.y, 0.0);
	Stroke fine = brush_stroke_at(in_screen_heights, vec2(0.57, -0.82), FINE_STROKE_SCREEN_HEIGHTS.x, FINE_STROKE_SCREEN_HEIGHTS.y, 40.0);
	float laid_on = broad.value_shift + fine.value_shift * 0.5 + (broad.bristles + fine.bristles) * 0.25;
	vec3 wash = mix(COLOR.rgb, shadow_pigment, pigment_share);
	wash = warmer_or_cooler(wash, broad.hue_shift * 0.12) * (1.0 + laid_on * stroke_contrast);
	COLOR = vec4(wash, clamp(COLOR.a * (1.0 + laid_on * thin_paint), 0.0, 1.0));
}
