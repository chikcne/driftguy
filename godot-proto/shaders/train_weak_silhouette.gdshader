shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix, fog_disabled;
stencil_mode read, write, compare_not_equal, 1;

// Through-smoke silhouette for War Train weak points so actively damaged weak
// points stay unmistakably blinking even inside thick tyre smoke clouds.
// Driven per instance via INSTANCE_CUSTOM:
//   r = bright blink peak [0..1]
//   g = palette mode (0.0 = fire orange, 0.5 = white-gold crit, 1.0 = electric cyan)
//   b = dark blink trough [0..1]
//   a = idle pulse heat [0..1]

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 idle_low_color : source_color = vec3(0.95, 0.36, 0.06);
uniform vec3 idle_high_color : source_color = vec3(1.0, 0.78, 0.24);
uniform vec3 crit_flash_color : source_color = vec3(1.0, 0.98, 0.86);
uniform vec3 shock_flash_color : source_color = vec3(0.45, 0.92, 1.0);
uniform vec3 trough_color : source_color = vec3(0.28, 0.04, 0.02);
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
	float mode = v_state.g;
	float trough = v_state.b;
	float idle_heat = v_state.a;

	if (flash > 0.01) {
		vec3 col = mode > 0.75 ? shock_flash_color : crit_flash_color;
		ALBEDO = col * (1.25 + 0.45 * flash);
		ALPHA = mix(0.86, 0.98, flash);
	} else if (trough > 0.01) {
		ALBEDO = trough_color;
		ALPHA = 0.90;
	} else {
		ALBEDO = mix(idle_low_color, idle_high_color, idle_heat);
		ALPHA = 0.76;
	}
}
