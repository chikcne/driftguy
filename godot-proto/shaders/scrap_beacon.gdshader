shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix;

// Tapered vertical energy light pillar rising from scrap pickups.
// Expects per-instance COLOR.r = animation phase [0, 1], COLOR.g = intensity [0, 1].

uniform vec3 beam_color : source_color = vec3(1.0, 0.74, 0.14);
uniform vec3 core_color : source_color = vec3(1.0, 0.90, 0.50);

varying float v_phase;
varying float v_intensity;

void vertex() {
	v_phase = COLOR.r;
	v_intensity = COLOR.g;
}

void fragment() {
	// UV.y = 0 at base, 1 at top of shaft
	float h = UV.y;
	float base_in = smoothstep(0.0, 0.12, h);
	float top_out = pow(max(0.0, 1.0 - h), 1.45);
	float vertical = base_in * top_out;

	// Soft cylindrical edge falloff so the beam has no sharp polygon edges
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(facing, 1.2);

	// Gentle rising shimmer along the shaft
	float shimmer = 0.84 + 0.16 * sin(h * 11.0 - TIME * 5.2 + v_phase * 6.2831853);

	float strength = vertical * edge * shimmer;
	float alpha = clamp(strength * 0.78, 0.0, 0.82) * v_intensity;
	if (alpha < 0.005) {
		discard;
	}

	vec3 col = mix(beam_color, core_color, pow(facing, 2.0) * (1.0 - h * 0.45)) * 1.05;
	ALBEDO = col;
	ALPHA = alpha;
}
