shader_type spatial;
render_mode unshaded, depth_test_default, depth_draw_never, cull_back, blend_mix;

// Visible-body damage overlay for War Train car hulls, driven per instance via
// INSTANCE_CUSTOM:
//   r = bright impact flash [0..1]
//   g = flash palette blend (0.0 = fire orange, 0.5 = hot white-gold, 1.0 = electric cyan)
//   b = dark contrast blink trough [0..1]
//   a = progressive hull scorch / heat wear [0..1]

uniform vec3 fire_flash_color : source_color = vec3(1.0, 0.42, 0.08);
uniform vec3 hit_flash_color : source_color = vec3(1.0, 0.94, 0.72);
uniform vec3 shock_flash_color : source_color = vec3(0.42, 0.88, 1.0);
uniform vec3 trough_color : source_color = vec3(0.11, 0.04, 0.04);
uniform vec3 scorch_color : source_color = vec3(0.14, 0.08, 0.06);

varying vec4 v_state;

void vertex() {
	v_state = INSTANCE_CUSTOM;
	// Nudge 3 cm camera-ward in view space to prevent Metal/MSAA z-fighting
	// against the base opaque hull pass while still failing depth behind smoke.
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view_pos.z += 0.03;
	POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
	float flash = v_state.r;
	float mode = v_state.g;
	float trough = v_state.b;
	float scorch = v_state.a;

	if (flash > 0.01) {
		vec3 col = mode < 0.5
			? mix(fire_flash_color, hit_flash_color, mode * 2.0)
			: mix(hit_flash_color, shock_flash_color, (mode - 0.5) * 2.0);
		ALBEDO = col * (1.2 + 0.45 * flash);
		ALPHA = clamp(flash * 0.92, 0.0, 0.95);
	} else if (trough > 0.01) {
		ALBEDO = trough_color;
		ALPHA = clamp(trough * 0.62, 0.0, 0.65);
	} else if (scorch > 0.01) {
		ALBEDO = scorch_color;
		ALPHA = clamp(scorch * 0.42, 0.0, 0.45);
	} else {
		discard;
	}
}
