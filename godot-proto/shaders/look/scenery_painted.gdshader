shader_type spatial;
render_mode cull_disabled, specular_disabled;

#define WORLD_PAINT_LUTS
#include "res://shaders/look/paint_common.gdshaderinc"

uniform vec3 shadow_fill = vec3(0.07, 0.05, 0.2);
uniform float stroke_contrast = 0.22;
uniform float bristle_contrast = 0.1;
uniform float hue_wander = 0.12;
uniform float saturation = 1.2;
uniform float terminator_softness = 0.3;
uniform float self_lit_strength = 2.6;
// World.set_cutaway(): xyz is a point on the ground and w a radius around it
// (0: off). Scenery higher than cutaway_above over the point that the camera
// sees it through is thinned to cutaway_kept of its coverage.
uniform vec4 cutaway = vec4(0.0);
uniform float cutaway_above = 4.5;
uniform float cutaway_kept = 0.3;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	COLOR.rgb = srgb_to_linear(COLOR.rgb);
}

void fragment() {
	if (cutaway.w > 0.0 && !IN_SHADOW_PASS && world_position.y - cutaway.y > cutaway_above) {
		// Where the line of sight through this fragment meets the ground.
		vec3 ray = world_position - CAMERA_POSITION_WORLD;
		vec2 landing = world_position.xz + ray.xz * ((cutaway.y - world_position.y) / min(ray.y, -0.001));
		float near = 1.0 - smoothstep(cutaway.w * 0.7, cutaway.w, distance(landing, cutaway.xz));
		float threshold = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (threshold < near * (1.0 - cutaway_kept)) {
			discard;
		}
	}
	vec2 surface = world_position.xz + world_position.y * vec2(0.6, 0.35);
	Stroke stroke = paint_stroke(surface, vec2(0.82, 0.57), 1.6, 0.45, 13.0, vec2(0.13, 0.47));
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
