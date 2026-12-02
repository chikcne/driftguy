shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix, shadows_disabled;

// Glowing blue line laid across a drift gate's gap, plus a faint light curtain
// rising off it so it still reads from the steep gameplay camera.
// Vertex COLOR.r: 0 = ground ribbon, 1 = vertical curtain.
// Vertex COLOR.g: glow scale (dimmer for wide, low-reward gaps).
// UV.x runs along the gap (0..1); UV.y runs across the ribbon / up the curtain.

uniform vec3 glow_color : source_color = vec3(0.05, 0.45, 1.0);
uniform vec3 core_color : source_color = vec3(0.62, 0.9, 1.0);

// 1 while the gate is live, fades to 0 once it has been drifted through.
instance uniform float live = 1.0;
// Short white-blue burst when the gate is cleared.
instance uniform float flash = 0.0;

varying float v_kind;
varying float v_glow;

void vertex() {
	v_kind = COLOR.r;
	v_glow = COLOR.g;
}

void fragment() {
	float along = UV.x;
	float ends = smoothstep(0.0, 0.07, along) * smoothstep(1.0, 0.93, along);
	// Energy pulses travelling across the gap from both sides toward the middle.
	float centre_dist = abs(along - 0.5);
	float pulse = 0.78 + 0.22 * sin(centre_dist * 26.0 + TIME * 6.0);

	vec3 col;
	float alpha;
	if (v_kind < 0.5) {
		float d = abs(UV.y - 0.5) * 2.0;
		float core = 1.0 - smoothstep(0.06, 0.2, d);
		float halo = pow(max(0.0, 1.0 - d), 1.5);
		col = mix(glow_color, core_color, core);
		alpha = clamp(core + halo * 0.85, 0.0, 1.0) * ends;
	} else {
		float h = UV.y;
		float rise = smoothstep(0.0, 0.06, h) * pow(max(0.0, 1.0 - h), 2.2);
		float streak = 0.72 + 0.28 * sin(along * 54.0 - TIME * 2.2);
		col = mix(glow_color, core_color, 0.25 * (1.0 - h));
		alpha = rise * streak * 0.6 * ends;
	}

	float strength = live * pulse * v_glow + flash * 1.4;
	col = mix(col, core_color, clamp(flash, 0.0, 1.0) * 0.7);
	ALPHA = clamp(alpha * strength, 0.0, 1.0);
	if (ALPHA < 0.004) {
		discard;
	}
	ALBEDO = col;
}
