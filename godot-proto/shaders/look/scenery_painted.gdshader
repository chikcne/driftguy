shader_type spatial;
render_mode cull_disabled, specular_disabled;
stencil_mode write, compare_always, 2;

// Drawn-on architectural drafting look (D3 seams on D1's calmer matte palette).
// Writes stencil=2 so scenery_outline.gdshader draws fine drafting outlines
// without touching movers (stencil=1) or the flat ground (stencil=0).

#define WORLD_PAINT_LUTS
#include "res://shaders/look/paint_common.gdshaderinc"

uniform vec3 shadow_fill = vec3(0.07, 0.05, 0.2);
uniform float stroke_contrast = 0.045;
uniform float bristle_contrast = 0.025;
uniform float hue_wander = 0.025;
uniform float saturation = 0.84;
uniform float matte_lift = 0.022;
uniform float terminator_softness = 0.09;
uniform float self_lit_strength = 2.6;

// Drawn-on architectural & geological ink details (biome-tuned by WorldLook).
uniform vec3 ink_color : source_color = vec3(0.24, 0.16, 0.12);
uniform float seam_strength = 0.42;
uniform float strata_density = 0.85;
uniform float crack_density = 0.42;
uniform float grain_density = 0.22;
uniform float crease_strength = 0.36;

// World.set_cutaway(): xyz is a point on the ground and w a radius around it
// (0: off). Scenery higher than cutaway_above over the point that the camera
// sees it through is thinned to cutaway_kept of its coverage.
uniform vec4 cutaway = vec4(0.0);
uniform float cutaway_above = 4.5;
uniform float cutaway_kept = 0.3;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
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

	// Calm D1 matte paper wash (minimal painterly blotch).
	vec2 surface = world_position.xz + world_position.y * vec2(0.6, 0.35);
	Stroke stroke = paint_stroke(surface, vec2(0.82, 0.57), 1.6, 0.45, 13.0, vec2(0.13, 0.47));
	vec3 calm = mix(vec3(luma(COLOR.rgb)), COLOR.rgb, saturation) + vec3(matte_lift);
	vec3 painted = max(
		warmer_or_cooler(calm, stroke.hue_shift * hue_wander)
			* (1.0 + stroke.value_shift * stroke_contrast + stroke.bristles * bristle_contrast),
		vec3(0.0)
	);

	// D3 drawn-on interior architectural seams, strata, hairline cracks & creases.
	// Self-lit elements (lamps, glowing ore, traffic lights) stay clean.
	float unlit_mask = smoothstep(0.5, 0.98, COLOR.a);
	if (seam_strength > 0.001 && unlit_mask > 0.001) {
		vec3 wn = normalize(world_normal);
		float wall_face = 1.0 - smoothstep(0.55, 0.85, abs(wn.y));
		float horiz_coord = abs(wn.x) > abs(wn.z) ? world_position.z : world_position.x;

		// 1) Horizontal strata / siding / masonry courses on upright faces.
		float strata = 0.0;
		if (strata_density > 0.001 && wall_face > 0.01) {
			float warp = (paint_noise(vec2(horiz_coord * 0.65, world_position.y * 0.45) + 5.0) - 0.5) * 0.22;
			float band = abs(fract((world_position.y + warp) * strata_density) - 0.5);
			float line_w = max(fwidth(world_position.y * strata_density) * 0.9, 0.025);
			float raw_strata = 1.0 - smoothstep(line_w * 0.45, line_w * 1.45, band);
			float broken = smoothstep(0.28, 0.52, paint_noise(vec2(horiz_coord * 0.42, world_position.y * 0.9) + 19.0));
			strata = raw_strata * broken * wall_face * 0.72;
		}

		// 2) Sparse hairline stone/concrete fracture cracks using prebaked fissure LUT.
		float cracks = 0.0;
		if (crack_density > 0.001) {
			vec2 crack_uv = (abs(wn.y) > 0.65 ? world_position.xz : vec2(horiz_coord, world_position.y)) / 9.5;
			float gap = use_paint_luts ? texture(paint_fissure_tex, crack_uv).r : 1.0;
			float raw_crack = 1.0 - smoothstep(0.008, 0.032, gap);
			float cluster = smoothstep(0.46, 0.66, paint_noise(crack_uv * 9.5 * 0.35 + 37.0));
			cracks = raw_crack * cluster * crack_density;
		}

		// 3) Subtle vertical bark / wood grain / fluted-rib drafting ticks.
		float grain = 0.0;
		if (grain_density > 0.001 && wall_face > 0.01) {
			float gwarp = (paint_noise(vec2(horiz_coord * 1.2, world_position.y * 0.28) + 61.0) - 0.5) * 0.35;
			float gband = abs(fract((horiz_coord + gwarp) * 2.1) - 0.5);
			float gline = 1.0 - smoothstep(0.02, 0.075, gband);
			float gbreak = smoothstep(0.52, 0.72, paint_noise(vec2(horiz_coord * 0.9, world_position.y * 0.45) + 73.0));
			grain = gline * gbreak * wall_face * grain_density;
		}

		// 4) Crisp architectural corner / facet crease pen lines.
		float crease = smoothstep(0.62, 1.12, length(fwidth(wn))) * crease_strength;

		float ink_amount = clamp(max(max(strata, cracks), max(grain, crease)) * seam_strength, 0.0, 0.82) * unlit_mask;
		painted = mix(painted, ink_color, ink_amount);
	}

	ALBEDO = painted;
	EMISSION = COLOR.rgb * (1.0 - COLOR.a) * self_lit_strength;
}

void light() {
	float facing = smoothstep(-terminator_softness, terminator_softness, dot(NORMAL, LIGHT));
	float lit = facing * ATTENUATION;
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI_FOR_LAMBERT;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += (1.0 - lit) * shadow_fill;
	}
}
