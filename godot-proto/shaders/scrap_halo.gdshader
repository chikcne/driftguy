shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix;

// Pulsing ground halo ring and soft contrast shadow underneath scrap pickups.
// Expects per-instance COLOR.r = animation phase [0, 1], COLOR.g = intensity [0, 1].

uniform vec3 ring_color : source_color = vec3(0.02, 0.68, 1.0);
uniform vec3 core_color : source_color = vec3(0.32, 0.92, 1.0);
uniform vec3 shadow_color : source_color = vec3(0.16, 0.11, 0.10);

varying float v_phase;
varying float v_intensity;

void vertex() {
	v_phase = COLOR.r;
	v_intensity = COLOR.g;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}

	// Soft dark grounding disc underneath the hovering scrap for high contrast on bright sand
	float dark_disc = smoothstep(0.70, 0.20, r) * 0.34;

	// Crisp pulsing inner beacon ring
	float pulse = 0.5 + 0.5 * sin(TIME * 4.4 + v_phase * 6.2831853);
	float inner_r = 0.45 + 0.04 * pulse;
	float inner_ring = smoothstep(0.13, 0.02, abs(r - inner_r));
	float inner_dark = smoothstep(0.21, 0.09, abs(r - inner_r)) * (1.0 - inner_ring);

	// Expanding sonar ripple wave
	float wave_t = fract(TIME * 0.72 + v_phase);
	float wave_r = mix(0.34, 0.96, wave_t);
	float wave_fade = (1.0 - wave_t) * (1.0 - wave_t) * smoothstep(0.0, 0.12, wave_t);
	float wave_ring = smoothstep(0.11, 0.015, abs(r - wave_r)) * wave_fade;

	float glow = clamp(inner_ring * (0.90 + 0.10 * pulse) + wave_ring * 0.88, 0.0, 1.0);
	float dark = clamp(dark_disc + inner_dark * 0.48, 0.0, 0.68);

	vec3 cyan = mix(ring_color, core_color, smoothstep(0.60, 1.0, inner_ring)) * 1.05;
	float alpha = clamp(dark + glow * 0.94, 0.0, 0.96) * v_intensity;
	vec3 col = mix(shadow_color, cyan, clamp(glow / max(dark + glow, 0.001), 0.0, 1.0));

	ALBEDO = col;
	ALPHA = alpha;
}
