shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
stencil_mode write, compare_always, 1;

// The painted look for a keeper's bust (scripts/busts/keeper_bust.gd): the
// garage's two-tone light and brush strokes at the size of a face. The strokes
// are laid in the model's own space, so they stay on the head as it turns.
// A plane is one of four tones by how it faces the light: in shadow, grazed,
// lit, or square on. The shadow is not a darker skin: it takes `shadow_light`,
// the keeper's shadow colour. It writes the stencil the movers' ink line is drawn by.

#include "res://shaders/look/paint_common.gdshaderinc"

uniform vec3 shadow_light : source_color = vec3(0.3, 0.36, 0.55);
uniform vec3 rim_light : source_color = vec3(1.0, 0.6, 0.3);
uniform vec3 rim_from = vec3(0.6, 0.2, -0.75);
uniform float rim_width = 0.42;
uniform float half_tone_until = 0.26;
uniform float half_tone = 0.6; // how far a plane the light only grazes is from the shadow (0) to the light (1)
uniform float highlight_from = 0.62;
uniform float highlight_gain = 1.16;
uniform float terminator_softness = 0.04;
uniform float stroke_length_metres = 0.09;
uniform float stroke_width_metres = 0.028;
uniform float stroke_contrast = 0.16;
uniform float bristle_contrast = 0.025;
uniform float hue_wander = 0.1;

varying vec3 model_position;
varying vec3 model_normal;

void vertex() {
	model_position = VERTEX;
	model_normal = NORMAL;
	COLOR.rgb = srgb_to_linear(COLOR.rgb);
}

void fragment() {
	vec3 facing = abs(model_normal);
	vec2 surface = facing.y > 0.75 ? model_position.xz : (facing.x > facing.z ? model_position.zy : model_position.xy);
	Stroke stroke = brush_stroke_at(surface, vec2(0.82, 0.57), stroke_length_metres, stroke_width_metres, 13.0);
	vec3 painted = max(warmer_or_cooler(COLOR.rgb, stroke.hue_shift * hue_wander) * (1.0 + stroke.value_shift * stroke_contrast + stroke.bristles * bristle_contrast), vec3(0.0));
	ALBEDO = painted;
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float rim = smoothstep(1.0 - rim_width - 0.03, 1.0 - rim_width + 0.03, dot(world_normal, normalize(rim_from)));
	EMISSION = painted * rim_light * rim + painted * (1.0 - COLOR.a) * 2.0;
}

void light() {
	float toward = dot(NORMAL, LIGHT);
	float lit = smoothstep(-terminator_softness, terminator_softness, toward) * ATTENUATION;
	float full = smoothstep(highlight_from - terminator_softness, highlight_from + terminator_softness, toward) * ATTENUATION;
	float square_on = smoothstep(half_tone_until - terminator_softness, half_tone_until + terminator_softness, toward);
	vec3 in_light = LIGHT_COLOR / PI_FOR_LAMBERT * mix(1.0, highlight_gain, full);
	DIFFUSE_LIGHT += LIGHT_IS_DIRECTIONAL ? mix(shadow_light, in_light, lit * mix(half_tone, 1.0, square_on)) : in_light * lit;
}
