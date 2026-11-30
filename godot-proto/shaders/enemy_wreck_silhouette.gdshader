shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_back, blend_mix, fog_disabled;
stencil_mode read, write, compare_not_equal, 1;

// Renders the occluded through-smoke silhouette for neutralised enemy wrecks,
// driven by per-instance INSTANCE_CUSTOM:
//   r = bright flash pulse [0..1]
//   g = hot leading-edge core [0..1]
//   b = dark contrast gap between flashes [0..1]
//   a = post-flash neutralised charred state [0..1]

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 flash_color : source_color = vec3(0.96, 0.10, 0.08);
uniform vec3 flash_core_color : source_color = vec3(1.0, 0.18, 0.10);
uniform vec3 trough_color : source_color = vec3(0.09, 0.06, 0.07);
uniform vec4 neutralised_color : source_color = vec4(0.20, 0.09, 0.09, 0.78);
uniform float depth_slack = 0.5;

varying vec4 v_state;

void vertex() {
	v_state = INSTANCE_CUSTOM;
}

void fragment() {
	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	vec4 scene_view = INV_PROJECTION_MATRIX * ndc;
	float scene_z = -scene_view.z / scene_view.w;
	float frag_z = -VERTEX.z;
	if (frag_z <= scene_z + depth_slack) {
		discard;
	}

	float flash = v_state.r;
	float core = v_state.g;
	float trough = v_state.b;

	if (flash > 0.01) {
		ALBEDO = mix(flash_color * 1.35, flash_core_color * 1.45, core);
		ALPHA = mix(neutralised_color.a, 0.98, flash);
	} else if (trough > 0.01) {
		ALBEDO = trough_color;
		ALPHA = mix(neutralised_color.a, 0.92, trough);
	} else {
		ALBEDO = neutralised_color.rgb;
		ALPHA = neutralised_color.a;
	}
}
