shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://shaders/look/paint_common.gdshaderinc"

uniform vec3 shadow_fill = vec3(0.07, 0.05, 0.2);
uniform float stroke_contrast = 0.22;
uniform float bristle_contrast = 0.1;
uniform float hue_wander = 0.12;
uniform float saturation = 1.2;
uniform float terminator_softness = 0.3;
uniform float self_lit_strength = 2.6;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	COLOR.rgb = srgb_to_linear(COLOR.rgb);
}

void fragment() {
	vec2 surface = world_position.xz + world_position.y * vec2(0.6, 0.35);
	Stroke stroke = brush_stroke_at(surface, vec2(0.82, 0.57), 1.6, 0.45, 13.0);
	vec3 base = mix(vec3(luma(COLOR.rgb)), COLOR.rgb, saturation);
	ALBEDO = max(warmer_or_cooler(base, stroke.hue_shift * hue_wander) * (1.0 + stroke.value_shift * stroke_contrast + stroke.bristles * bristle_contrast), vec3(0.0));
	EMISSION = base * (1.0 - COLOR.a) * self_lit_strength;
}

void light() {
	float facing = smoothstep(-terminator_softness, terminator_softness, dot(NORMAL, LIGHT));
	float lit = facing * ATTENUATION;
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI_FOR_LAMBERT;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += (1.0 - lit) * shadow_fill;
	}
}
