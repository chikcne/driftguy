shader_type canvas_item;

#include "res://shaders/styles/screen_common.gdshaderinc"

uniform float virtual_lines = 270.0;
uniform float coloured_above_saturation = 0.3;
uniform vec3 warm_soot : source_color = vec3(0.16, 0.09, 0.11);
uniform vec3 warm_rust : source_color = vec3(0.62, 0.24, 0.17);
uniform vec3 warm_amber : source_color = vec3(0.91, 0.60, 0.30);
uniform vec3 warm_bone : source_color = vec3(1.0, 0.91, 0.70);
uniform float fiery_above_saturation = 0.5;
uniform vec3 fire_deep : source_color = vec3(0.50, 0.10, 0.10);
uniform vec3 fire_mid : source_color = vec3(0.94, 0.36, 0.16);
uniform vec3 fire_bright : source_color = vec3(1.0, 0.82, 0.36);
uniform vec3 cool_deep : source_color = vec3(0.07, 0.17, 0.22);
uniform vec3 cool_mid : source_color = vec3(0.13, 0.50, 0.52);
uniform vec3 cool_bright : source_color = vec3(0.45, 0.88, 0.80);
uniform vec3 acid_deep : source_color = vec3(0.13, 0.22, 0.08);
uniform vec3 acid_mid : source_color = vec3(0.42, 0.62, 0.16);
uniform vec3 acid_bright : source_color = vec3(0.80, 0.95, 0.42);

const float LAST_RAMP_STEP = 3.0;

vec3 ramp_step(vec3 darkest, vec3 dark, vec3 light, vec3 lightest, float index) {
	if (index < 0.5) {
		return darkest;
	}
	if (index < 1.5) {
		return dark;
	}
	return index < 2.5 ? light : lightest;
}

void fragment() {
	float pixel = max(1.0, floor(1.0 / (SCREEN_PIXEL_SIZE.y * virtual_lines) + 0.5));
	vec2 cell = floor(FRAGCOORD.xy / pixel);
	vec3 source = texture(screen_tex, (cell + 0.5) * pixel * SCREEN_PIXEL_SIZE).rgb;

	float brightness = clamp(luma(source), 0.0, 1.0);
	float along_ramp = brightness * LAST_RAMP_STEP;
	float index = floor(along_ramp) + step(bayer4(cell), fract(along_ramp));

	float hue = hue_degrees(source);
	vec3 color = ramp_step(warm_soot, warm_rust, warm_amber, warm_bone, index);
	if (saturation_of(source) > coloured_above_saturation) {
		if (hue >= -30.0 && hue <= 70.0) {
			if (saturation_of(source) > fiery_above_saturation) {
				color = ramp_step(warm_soot, fire_deep, fire_mid, fire_bright, index);
			}
		} else if (hue > 70.0 && hue < 165.0) {
			color = ramp_step(warm_soot, acid_deep, acid_mid, acid_bright, index);
		} else if (hue >= 165.0 || hue < -30.0) {
			color = ramp_step(warm_soot, cool_deep, cool_mid, cool_bright, index);
		}
	}
	COLOR = vec4(color, 1.0);
}
