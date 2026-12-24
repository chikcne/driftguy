shader_type canvas_item;

#include "res://shaders/styles/screen_common.gdshaderinc"

uniform vec3 paper : source_color = vec3(0.96, 0.93, 0.85);
uniform vec3 ink_sun : source_color = vec3(1.0, 0.80, 0.12);
uniform vec3 ink_warm : source_color = vec3(1.0, 0.28, 0.40);
uniform vec3 ink_key : source_color = vec3(0.10, 0.20, 0.52);
uniform float dot_period_at_1080 = 8.0;
uniform float misregistration_at_1080 = 2.0;
uniform float key_solid_above = 0.62;
uniform float mottle = 0.2;

const float SUN_SCREEN_ANGLE = 0.0;
const float WARM_SCREEN_ANGLE = 1.309;
const float KEY_SCREEN_ANGLE = 0.2618;
const float FULL_CELL_RADIUS = 0.62;
const vec3 LEAVES_BARE_SAND_AS_PAPER = vec3(0.2, 0.2, 0.08);
const vec3 FULL_INK_AT = vec3(0.85, 0.8, 0.8);

float halftone(vec2 reference_pixels, float angle, float coverage) {
	mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec2 in_cell = fract(turn * reference_pixels / dot_period_at_1080) - 0.5;
	float radius = sqrt(clamp(coverage, 0.0, 1.0)) * FULL_CELL_RADIUS;
	float soft = 1.0 / dot_period_at_1080;
	return 1.0 - smoothstep(radius - soft, radius + soft, length(in_cell));
}

vec3 ink_coverage(vec3 c) {
	vec3 cmy = 1.0 - c;
	float grey = min(cmy.r, min(cmy.g, cmy.b));
	float key = cmy.r;
	float warm = cmy.g - grey * 0.8;
	float sun = cmy.b - grey * 0.8;
	return smoothstep(LEAVES_BARE_SAND_AS_PAPER, FULL_INK_AT, vec3(sun, warm, key));
}

float uneven_ink(vec2 reference_pixels, float plate) {
	float blotch = value_noise(reference_pixels * 0.045 + plate * 19.0);
	float speckle = hash21(floor(reference_pixels * 0.8) + plate * 7.0);
	return 1.0 - mottle * (blotch * 0.7 + step(0.93, speckle) * 0.9);
}

void fragment() {
	vec2 reference_pixels = pixels_at_1080(SCREEN_UV, SCREEN_PIXEL_SIZE);
	vec2 slip = SCREEN_PIXEL_SIZE * misregistration_at_1080 / (REFERENCE_SCREEN_LINES * SCREEN_PIXEL_SIZE.y);
	float sun = ink_coverage(texture(screen_tex, SCREEN_UV + slip * vec2(1.0, 0.4)).rgb).x;
	float warm = ink_coverage(texture(screen_tex, SCREEN_UV + slip * vec2(-0.7, 0.8)).rgb).y;
	float key = ink_coverage(texture(screen_tex, SCREEN_UV).rgb).z;

	float sun_dots = halftone(reference_pixels, SUN_SCREEN_ANGLE, sun) * uneven_ink(reference_pixels, 1.0);
	float warm_dots = halftone(reference_pixels, WARM_SCREEN_ANGLE, warm) * uneven_ink(reference_pixels, 2.0);
	float key_dots = max(halftone(reference_pixels, KEY_SCREEN_ANGLE, key), smoothstep(key_solid_above, key_solid_above + 0.08, key)) * uneven_ink(reference_pixels, 3.0);

	vec3 color = paper * mix(0.95, 1.0, paper_grain(reference_pixels));
	color *= mix(vec3(1.0), ink_sun, sun_dots);
	color *= mix(vec3(1.0), ink_warm, warm_dots);
	color *= mix(vec3(1.0), ink_key, key_dots);
	COLOR = vec4(color, 1.0);
}
