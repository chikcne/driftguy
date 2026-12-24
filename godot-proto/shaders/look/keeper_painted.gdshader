shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;

// The cel look for a keeper's bust (scripts/busts/keeper_bust.gd): two flat
// tones with one clean edge between them, and a trace of the garage's brush
// strokes, laid in the model's own space so they stay on the head as it turns.
// The shadow tone is the colour lit by `shadow_light`. A second light, with no
// shadows of its own, lays a flat band of `second_color` on whatever faces
// `second_from`: a rim down one side, a lamp from below. A corner whose alpha
// is below 1 glows by that much: the glint of an eye, a flame.

#include "res://shaders/look/paint_common.gdshaderinc"

uniform vec3 shadow_light : source_color = vec3(0.6, 0.5, 0.6);
uniform vec3 second_from = vec3(0.0, 0.0, -1.0); // toward the second light, in the world
uniform vec3 second_color : source_color = vec3(0.0);
uniform float second_reach = 0.3; // 0 lights the half of every form that faces it, toward 1 only its edge
uniform float terminator_softness = 0.012;
uniform float stroke_length_metres = 0.1;
uniform float stroke_width_metres = 0.03;
uniform float stroke_contrast = 0.06;
uniform float hue_wander = 0.04;

varying vec3 model_position;
varying vec3 model_normal;

void vertex() {
	model_position = VERTEX;
	model_normal = NORMAL;
	COLOR.rgb = srgb_to_linear(COLOR.rgb);
}

void fragment() {
	vec3 facing = abs(normalize(model_normal));
	vec3 weight = facing * facing;
	// Strokes on the three planes, weighed by how the surface faces, so they
	// do not tear where a rounded surface turns from one plane to the next.
	Stroke front = brush_stroke_at(model_position.xy, vec2(0.82, 0.57), stroke_length_metres, stroke_width_metres, 13.0);
	Stroke side = brush_stroke_at(model_position.zy, vec2(0.82, 0.57), stroke_length_metres, stroke_width_metres, 29.0);
	Stroke top = brush_stroke_at(model_position.xz, vec2(0.82, 0.57), stroke_length_metres, stroke_width_metres, 47.0);
	float value_shift = front.value_shift * weight.z + side.value_shift * weight.x + top.value_shift * weight.y;
	float hue_shift = front.hue_shift * weight.z + side.hue_shift * weight.x + top.hue_shift * weight.y;
	vec3 painted = max(warmer_or_cooler(COLOR.rgb, hue_shift * hue_wander) * (1.0 + value_shift * stroke_contrast), vec3(0.0));
	ALBEDO = painted;
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float second = smoothstep(second_reach - terminator_softness, second_reach + terminator_softness, dot(world_normal, normalize(second_from)));
	EMISSION = painted * ((1.0 - COLOR.a) * 2.0 + second_color * second);
}

void light() {
	float lit = smoothstep(-terminator_softness, terminator_softness, dot(NORMAL, LIGHT)) * ATTENUATION;
	vec3 in_light = LIGHT_COLOR / PI_FOR_LAMBERT;
	DIFFUSE_LIGHT += LIGHT_IS_DIRECTIONAL ? mix(shadow_light, in_light, lit) : in_light * lit;
}
