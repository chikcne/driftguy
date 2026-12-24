shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// The painted ground a keeper's bust is seen against: two colours, one behind
// each side of the head, under two crossing layers of brush strokes, darker
// toward the corners.

#include "res://shaders/look/paint_common.gdshaderinc"

uniform vec3 behind_lit_side : source_color = vec3(0.12, 0.2, 0.22);
uniform vec3 behind_shadow_side : source_color = vec3(0.22, 0.34, 0.35);
uniform vec2 size_metres = vec2(1.0, 1.0);
uniform float lit_side = -1.0; // -1 when the light falls on the viewer's left of the head
uniform float stroke_contrast = 0.34;
uniform float bristle_contrast = 0.1;
uniform float hue_wander = 0.16;
uniform float corner_darkening = 0.55;

void fragment() {
	vec2 at = (UV - 0.5) * size_metres * vec2(1.0, -1.0);
	Stroke broad = brush_stroke_at(at, vec2(0.8, 0.6), 0.12, 0.04, 3.0);
	Stroke crossing = brush_stroke_at(at, vec2(-0.5, 0.866), 0.09, 0.03, 17.0);
	float across = smoothstep(-0.1, 0.1, -lit_side * at.x + (value_noise(at * 14.0) - 0.5) * 0.12);
	vec3 base = mix(behind_lit_side, behind_shadow_side, across);
	base = warmer_or_cooler(base, (broad.hue_shift + crossing.hue_shift) * hue_wander);
	base *= 1.0 + (broad.value_shift * 0.6 + crossing.value_shift * 0.4) * stroke_contrast + broad.bristles * bristle_contrast;
	vec2 from_middle = at / (size_metres * 0.5);
	ALBEDO = max(base * (1.0 - corner_darkening * dot(from_middle, from_middle) * 0.5), vec3(0.0));
}
