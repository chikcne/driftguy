shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;

#include "res://shaders/look/paint_common.gdshaderinc"

uniform vec3 low_ground : source_color = vec3(0.89, 0.55, 0.50);
uniform vec3 mid_ground : source_color = vec3(0.97, 0.74, 0.44);
uniform vec3 high_ground : source_color = vec3(1.0, 0.90, 0.66);
uniform vec3 shadow_pigment : source_color = vec3(0.33, 0.27, 0.62);
uniform float shadow_pigment_strength = 0.8;
uniform vec3 daylight = vec3(1.0);
uniform float lamp_light_catch = 0.3;
uniform float height_range_metres = 6.5;
uniform float broad_stroke_contrast = 0.2;
uniform float fine_stroke_contrast = 0.12;
uniform float bristle_contrast = 0.07;
uniform float hue_wander = 0.1;
uniform float ragged_shadow_edge = 0.35;

varying vec3 world_position;
varying vec3 painted;
varying float shadow_edge_offset;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 surface = world_position.xz;
	float height = clamp(world_position.y / height_range_metres + 0.5 + (value_noise(surface * 0.12) - 0.5) * 0.3, 0.0, 1.0);
	vec3 tone = height < 0.5 ? mix(low_ground, mid_ground, height * 2.0) : mix(mid_ground, high_ground, height * 2.0 - 1.0);

	Stroke broad = brush_stroke_at(surface, vec2(0.82, 0.57), 6.0, 1.7, 0.0);
	Stroke fine = brush_stroke_at(surface, vec2(0.57, -0.82), 2.6, 0.75, 40.0);
	float value = 1.0 + broad.value_shift * broad_stroke_contrast + fine.value_shift * fine_stroke_contrast
		+ (broad.bristles + fine.bristles) * bristle_contrast;
	painted = warmer_or_cooler(tone, (broad.hue_shift + fine.hue_shift * 0.6) * hue_wander) * value;
	shadow_edge_offset = (broad.value_shift + fine.value_shift) * ragged_shadow_edge;
	ALBEDO = vec3(1.0);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float on_shadow_edge = 1.0 - abs(ATTENUATION * 2.0 - 1.0);
		float sunlit = smoothstep(0.1, 0.9, ATTENUATION + shadow_edge_offset * on_shadow_edge);
		vec3 in_daylight = painted * daylight;
		vec3 shaded = mix(in_daylight, shadow_pigment * (0.9 + luma(painted) * 0.2), shadow_pigment_strength);
		DIFFUSE_LIGHT += mix(shaded, in_daylight, sunlit);
	} else {
		DIFFUSE_LIGHT += painted * lamp_light_catch * ATTENUATION * LIGHT_COLOR / PI_FOR_LAMBERT;
	}
}
