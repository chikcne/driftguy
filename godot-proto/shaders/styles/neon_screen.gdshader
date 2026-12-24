shader_type canvas_item;

#include "res://shaders/styles/screen_common.gdshaderinc"

uniform float scanline_strength = 0.14;
uniform float fringe_at_1080 = 1.6;
uniform float vignette_strength = 0.55;

void fragment() {
	vec2 from_centre = SCREEN_UV - 0.5;
	vec2 fringe = from_centre * fringe_at_1080 * 2.0 / REFERENCE_SCREEN_LINES;
	vec3 color = vec3(
		texture(screen_tex, SCREEN_UV + fringe).r,
		texture(screen_tex, SCREEN_UV).g,
		texture(screen_tex, SCREEN_UV - fringe).b);
	float line = 0.5 + 0.5 * sin(pixels_at_1080(SCREEN_UV, SCREEN_PIXEL_SIZE).y * 3.14159 / 1.5);
	color *= 1.0 - scanline_strength * line;
	color *= 1.0 - vignette_strength * dot(from_centre, from_centre) * 2.0;
	COLOR = vec4(color, 1.0);
}
