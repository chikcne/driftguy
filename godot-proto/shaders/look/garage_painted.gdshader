shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
stencil_mode write, compare_always, 2;

// Drawn-on architectural drafting look for the inside of an outpost garage,
// matching scenery_painted.gdshader (D3 seams on D1's calmer matte palette).
// Writes stencil=2 for fine drafting outlines; `room_ambient` lights the room
// independently and `cutaway` dissolves walls between camera and car.

#include "res://shaders/look/paint_common.gdshaderinc"

uniform vec3 shadow_fill = vec3(0.07, 0.05, 0.2);
uniform vec3 room_ambient = vec3(0.3);
uniform float stroke_contrast = 0.045;
uniform float bristle_contrast = 0.025;
uniform float hue_wander = 0.025;
uniform float saturation = 0.86;
uniform float matte_lift = 0.015;
uniform float terminator_softness = 0.10;
uniform float self_lit_strength = 2.6;
uniform vec3 ink_color : source_color = vec3(0.24, 0.16, 0.12);
uniform float seam_strength = 0.38;
uniform float crease_strength = 0.34;
instance uniform float cutaway = 0.0;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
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
	vec3 calm = mix(vec3(luma(COLOR.rgb)), COLOR.rgb, saturation) + vec3(matte_lift);
	vec3 painted = max(
		warmer_or_cooler(calm, stroke.hue_shift * hue_wander)
			* (1.0 + stroke.value_shift * stroke_contrast + stroke.bristles * bristle_contrast),
		vec3(0.0)
	);

	float unlit_mask = smoothstep(0.5, 0.98, COLOR.a);
	if (seam_strength > 0.001 && unlit_mask > 0.001) {
		vec3 wn = normalize(world_normal);
		float wall_face = 1.0 - smoothstep(0.55, 0.85, abs(wn.y));
		float horiz_coord = abs(wn.x) > abs(wn.z) ? world_position.z : world_position.x;
		float warp = (value_noise(vec2(horiz_coord * 0.7, world_position.y * 0.5) + 5.0) - 0.5) * 0.16;
		float band = abs(fract((world_position.y + warp) * 0.95) - 0.5);
		float line_w = max(fwidth(world_position.y * 0.95) * 0.9, 0.025);
		float strata = (1.0 - smoothstep(line_w * 0.45, line_w * 1.45, band)) * wall_face * 0.45;
		float crease = smoothstep(0.62, 1.12, length(fwidth(wn))) * crease_strength;
		float ink_amount = clamp(max(strata, crease) * seam_strength, 0.0, 0.75) * unlit_mask;
		painted = mix(painted, ink_color, ink_amount);
	}

	ALBEDO = painted;
	EMISSION = COLOR.rgb * (1.0 - COLOR.a) * self_lit_strength + painted * room_ambient;
}

void light() {
	float facing = smoothstep(-terminator_softness, terminator_softness, dot(NORMAL, LIGHT));
	float lit = facing * ATTENUATION;
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI_FOR_LAMBERT;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += (1.0 - lit) * shadow_fill;
	}
}
