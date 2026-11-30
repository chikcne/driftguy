shader_type spatial;
render_mode unshaded, depth_test_default, depth_draw_never, cull_back, blend_mix;

// Visible-body overlay for neutralised enemy wrecks so unoccluded or partially
// occluded wrecks triple-flash in lockstep with their through-smoke silhouette.
// Expects INSTANCE_CUSTOM: r = flash, g = hot core, b = dark gap, a = charred.

uniform vec3 flash_color : source_color = vec3(0.96, 0.10, 0.08);
uniform vec3 flash_core_color : source_color = vec3(1.0, 0.18, 0.10);
uniform vec3 trough_color : source_color = vec3(0.09, 0.06, 0.07);
uniform vec3 charred_color : source_color = vec3(0.16, 0.07, 0.07);

varying vec4 v_state;

void vertex() {
	v_state = INSTANCE_CUSTOM;
	// Nudge 3 cm camera-ward in view space to prevent Metal/MSAA z-fighting
	// against the base opaque pass while still failing depth behind smoke clouds.
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view_pos.z += 0.03;
	POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
	float flash = v_state.r;
	float core = v_state.g;
	float trough = v_state.b;
	float charred = v_state.a;

	if (flash > 0.01) {
		ALBEDO = mix(flash_color * 1.35, flash_core_color * 1.45, core);
		ALPHA = 0.98 * flash;
	} else if (trough > 0.01) {
		ALBEDO = trough_color;
		ALPHA = 0.82 * trough;
	} else if (charred > 0.01) {
		ALBEDO = charred_color;
		ALPHA = 0.50 * charred;
	} else {
		discard;
	}
}
