shader_type canvas_item;

#include "res://shaders/styles/screen_common.gdshaderinc"

void fragment() {
	vec3 color = texture(screen_tex, SCREEN_UV).rgb;
	float grain = paper_grain(pixels_at_1080(SCREEN_UV, SCREEN_PIXEL_SIZE));
	COLOR = vec4(color * mix(0.94, 1.0, grain), 1.0);
}
