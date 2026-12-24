shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;

// The painted scenery look (scenery_painted.gdshader) for the inside of an
// outpost garage. Two things differ: the ambient light is the room's own, so a
// garage can be dim while the land outside its door is in full sun, and
// `cutaway` dissolves a wall that stands between the orbiting camera and the
// car.

#include "res://shaders/look/paint_common.gdshaderinc"

uniform vec3 shadow_fill = vec3(0.07, 0.05, 0.2);
uniform vec3 room_ambient = vec3(0.3);
uniform float stroke_contrast = 0.22;
uniform float bristle_contrast = 0.1;
uniform float hue_wander = 0.12;
uniform float saturation = 1.2;
uniform float terminator_softness = 0.3;
uniform float self_lit_strength = 2.6;
instance uniform float cutaway = 0.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	COLOR.rgb = srgb_to_linear(COLOR.rgb);
}

float screen_door(vec2 pixel) {
	return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	if (cutaway > 0.0 && screen_door(FRAGCOORD.xy) < cutaway) {
		discard;
	}
	vec2 surface = world_position.xz + world_position.y * vec2(0.6, 0.35);
	Stroke stroke = brush_stroke_at(surface, vec2(0.82, 0.57), 1.6, 0.45, 13.0);
	vec3 base = mix(vec3(luma(COLOR.rgb)), COLOR.rgb, saturation);
	vec3 painted = max(warmer_or_cooler(base, stroke.hue_shift * hue_wander) * (1.0 + stroke.value_shift * stroke_contrast + stroke.bristles * bristle_contrast), vec3(0.0));
	ALBEDO = painted;
	EMISSION = base * (1.0 - COLOR.a) * self_lit_strength + painted * room_ambient;
}

void light() {
	float facing = smoothstep(-terminator_softness, terminator_softness, dot(NORMAL, LIGHT));
	float lit = facing * ATTENUATION;
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI_FOR_LAMBERT;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += (1.0 - lit) * shadow_fill;
	}
}
