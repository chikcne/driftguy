shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_back;

uniform vec3 sun_dir = vec3(0.55, 0.58, 0.46);
uniform vec3 drift = vec3(0.0, 0.0, 0.0);
uniform vec3 shade_tint = vec3(0.74, 0.69, 0.75);
uniform vec3 rim_color = vec3(1.0, 0.93, 0.84);
uniform vec3 fog_color : source_color = vec3(0.953, 0.788, 0.627);
uniform vec2 fog_range = vec2(120.0, 320.0);
global uniform vec3 look_unlit_tint;

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying vec3 v_tint;
varying float v_glow;
varying float v_slick;

// Puff tints are authored as sRGB; the lighting below runs in linear space.
vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float seed = INSTANCE_CUSTOM.b * 6.2831853;
	float slick = clamp(1.0 - INSTANCE_CUSTOM.a, 0.0, 1.0);
	vec3 eff_drift = drift * (1.0 - slick);
	vec3 q = (wpos - eff_drift) * 0.34 + vec3(seed, seed * 0.37, -seed * 0.61);

	// Exact algebraic evaluation of lump_field(q) and its central finite-difference
	// gradient at eps = 0.28 using a single 4-angle sin/cos evaluation (7x fewer trig ops).
	float u = q.x * 1.7 + q.y * 1.3;
	float v = q.z * 1.6 - q.y * 1.1;
	float w = q.z * 3.1 - q.x * 2.4 + q.y * 2.7;
	float r = q.y * 4.2 + q.x * 3.5 + q.z * 2.9;

	float su = sin(u);
	float cu = cos(u);
	float sv = sin(v);
	float cv = cos(v);
	float sw = sin(w);
	float cw = cos(w);
	float sr = sin(r);
	float cr = cos(r);

	float disp = (su * cv + sw * 0.5 + cr * 0.25) * 0.1254;
	vec3 disp_n = vec3(NORMAL.x, NORMAL.y * (1.0 - slick * 0.82), NORMAL.z);
	VERTEX += disp_n * disp;

	// Exact (lump_field(q + eps*axis) - lump_field(q - eps*axis)) / (2 * eps) for eps = 0.28,
	// premultiplied by 0.57 / 0.28 (verified to 5.8e-14 max error across 1000 random points).
	float cucv = cu * cv;
	float susv = su * sv;
	vec3 grad = vec3(
		cucv * 0.93282029 - cw * 0.63366939 - sr * 0.42266384,
		cucv * 0.69063961 + susv * 0.57669918 + cw * 0.69826689 - sr * 0.46977920,
		-susv * 0.88179768 + cw * 0.77666343 - sr * 0.36931151
	);

	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world_norm = normalize(wn - grad * (0.45 * (1.0 - slick * 0.65)));
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_tint = srgb_to_linear(COLOR.rgb);
	v_glow = INSTANCE_CUSTOM.r;
	v_slick = slick;
}

void fragment() {
	vec3 n = normalize(v_world_norm);
	// Secondary fine cel-shaded lobe normal perturbation in fragment space
	vec3 eff_drift = drift * (1.0 - v_slick);
	vec3 fq = (v_world_pos - eff_drift) * 0.65;
	float f1 = sin(fq.x * 2.1 + fq.z * 1.7) * cos(fq.y * 2.3 - fq.x * 1.5);
	float f2 = cos(fq.z * 2.7 - fq.y * 1.9);
	n = normalize(n + vec3(f1, f2 * 0.6, -f1) * (0.16 * (1.0 - v_slick * 0.65)));

	vec3 sdir = sun_dir;
	float facing = dot(n, sdir);
	float lit = smoothstep(0.18, 0.28, facing);

	// Soft crease darkening at lower/inner lobes
	float crease = smoothstep(-0.35, -0.75, n.y) * 0.12;

	// Rim light in view space (VIEW_MATRIX rotation is orthonormal, n is unit length)
	vec3 view_n = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	float grazing = 1.0 - max(dot(view_n, VIEW), 0.0);
	float rim = smoothstep(0.55, 1.0, grazing) * 0.4;

	vec3 smoke_col = mix(v_tint * shade_tint, mix(v_tint, vec3(1.0), 0.09) * 0.94, lit);
	smoke_col *= (1.0 - crease);
	smoke_col = mix(smoke_col, rim_color, rim * (1.0 - 0.5 * lit)) * look_unlit_tint;

	// Emissive heat glow for fire, ember, and toxic smoke
	float heat = smoothstep(0.05, 0.11, v_glow) + smoothstep(0.47, 0.53, v_glow);
	smoke_col += v_tint * heat * 0.32;

	vec3 col = smoke_col;
	if (v_slick > 0.01) {
		if (v_glow > 0.25) {
			// Burning oil slick: dark charred oil rim with roaring animated molten flame core
			float wave_a = sin(v_world_pos.x * 1.85 + TIME * 7.5) * cos(v_world_pos.z * 1.75 - TIME * 6.2);
			float wave_b = sin((v_world_pos.x - v_world_pos.z) * 2.9 + TIME * 11.0) * 0.5;
			float flame = clamp(0.55 + (wave_a + wave_b) * 0.42 + max(n.y, 0.0) * 0.32, 0.0, 1.0);
			vec3 char_oil = vec3(0.015, 0.008, 0.008);
			vec3 flame_red = vec3(0.95, 0.14, 0.01);
			vec3 flame_gold = vec3(1.35, 0.72, 0.10);
			vec3 flame_hot = vec3(1.65, 1.35, 0.48);
			vec3 burn_col = mix(char_oil, flame_red, smoothstep(0.18, 0.42, flame));
			burn_col = mix(burn_col, flame_gold, smoothstep(0.42, 0.72, flame));
			burn_col = mix(burn_col, flame_hot, smoothstep(0.75, 0.96, flame));
			col = mix(smoke_col, burn_col, v_slick);
		} else {
			// Deep jet-black glossy oil slick with subtle wet specular / petrol sheen
			vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
			vec3 half_v = normalize(sdir + view_dir);
			float spec = pow(max(dot(n, half_v), 0.0), 22.0);
			float oil_sheen = sin(v_world_pos.x * 1.4 + v_world_pos.z * 1.2) * 0.5 + 0.5;
			vec3 sheen_tint = mix(vec3(0.06, 0.14, 0.19), vec3(0.14, 0.07, 0.18), oil_sheen);
			vec3 oil_col = vec3(0.005, 0.005, 0.008) + sheen_tint * (0.14 * lit + 0.32 * grazing * v_slick) + vec3(0.48, 0.44, 0.42) * spec * v_slick;
			col = mix(smoke_col, oil_col, v_slick);
		}
	}

	// Linear distance fog matching desert haze
	float dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float fog = clamp((dist - fog_range.x) / (fog_range.y - fog_range.x), 0.0, 1.0);
	col = mix(col, fog_color * look_unlit_tint, fog);

	ALBEDO = col;
}
