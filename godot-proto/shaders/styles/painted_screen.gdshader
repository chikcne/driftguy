shader_type canvas_item;

#include "res://shaders/styles/screen_common.gdshaderinc"

uniform float brush_at_1080 = 2.2;
uniform float canvas_strength = 0.07;
uniform float saturation = 1.12;

const int BRUSH_SAMPLES_PER_SIDE = 3;

void fragment() {
	vec2 stride = SCREEN_PIXEL_SIZE * brush_at_1080 / (REFERENCE_SCREEN_LINES * SCREEN_PIXEL_SIZE.y);
	vec3 calmest_mean = vec3(0.0);
	float calmest_variance = 1000.0;
	for (int quadrant = 0; quadrant < 4; quadrant++) {
		vec2 direction = vec2(quadrant % 2 == 0 ? 1.0 : -1.0, quadrant < 2 ? 1.0 : -1.0);
		vec3 sum = vec3(0.0);
		vec3 sum_of_squares = vec3(0.0);
		for (int i = 0; i < BRUSH_SAMPLES_PER_SIDE; i++) {
			for (int j = 0; j < BRUSH_SAMPLES_PER_SIDE; j++) {
				vec3 c = texture(screen_tex, SCREEN_UV + direction * vec2(float(i), float(j)) * stride).rgb;
				sum += c;
				sum_of_squares += c * c;
			}
		}
		float count = float(BRUSH_SAMPLES_PER_SIDE * BRUSH_SAMPLES_PER_SIDE);
		vec3 mean = sum / count;
		vec3 spread = sum_of_squares / count - mean * mean;
		float variance = spread.r + spread.g + spread.b;
		if (variance < calmest_variance) {
			calmest_variance = variance;
			calmest_mean = mean;
		}
	}
	vec2 reference_pixels = pixels_at_1080(SCREEN_UV, SCREEN_PIXEL_SIZE);
	float weave = sin(reference_pixels.x * 1.9) * sin(reference_pixels.y * 1.9) * 0.5 + value_noise(reference_pixels * 0.5) - 0.5;
	vec3 color = mix(vec3(luma(calmest_mean)), calmest_mean, saturation);
	COLOR = vec4(color * (1.0 + weave * canvas_strength), 1.0);
}
