shader_type canvas_item;

#include "res://shaders/styles/screen_common.gdshaderinc"

uniform float sharp_band_half_height = 0.2;
uniform float blur_at_1080 = 7.0;
uniform float grain_strength = 0.06;
uniform float vignette_strength = 0.35;

const int BLUR_TAPS = 8;
const float GOLDEN_ANGLE = 2.39996;

void fragment() {
	float off_focus = smoothstep(sharp_band_half_height, 0.5, abs(SCREEN_UV.y - 0.5));
	vec2 radius = SCREEN_PIXEL_SIZE * blur_at_1080 * off_focus / (REFERENCE_SCREEN_LINES * SCREEN_PIXEL_SIZE.y);
	vec3 color = texture(screen_tex, SCREEN_UV).rgb;
	for (int i = 0; i < BLUR_TAPS; i++) {
		float turn = float(i) * GOLDEN_ANGLE;
		float reach = sqrt((float(i) + 0.5) / float(BLUR_TAPS));
		color += texture(screen_tex, SCREEN_UV + vec2(cos(turn), sin(turn)) * reach * radius).rgb;
	}
	color /= float(BLUR_TAPS + 1);
	color *= 1.0 + (paper_grain(pixels_at_1080(SCREEN_UV, SCREEN_PIXEL_SIZE)) - 0.5) * grain_strength * 2.0;
	vec2 from_centre = SCREEN_UV - 0.5;
	color *= 1.0 - vignette_strength * dot(from_centre, from_centre);
	COLOR = vec4(color, 1.0);
}
