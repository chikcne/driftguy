shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, blend_mix, shadows_disabled;

// The bank of dust that stands over a running herd, so that it shows from
// further off than the animals do. A unit sphere, stretched over the herd.
// INSTANCE_CUSTOM.r is how thick it is (0 to 1) and .g a seed for its shape.

global uniform vec3 look_unlit_tint;
global uniform vec3 look_dust_tint;

varying vec2 v_data;
varying vec3 v_local;

void vertex() {
	v_data = INSTANCE_CUSTOM.rg;
	v_local = VERTEX;
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float lumps = 0.75 + 0.25 * sin(v_local.x * 19.0 + v_data.y + TIME * 0.7) * sin(v_local.z * 23.0 - v_data.y * 1.7 + TIME * 0.5);
	float low = smoothstep(-0.05, 0.1, v_local.y);
	ALBEDO = vec3(0.86, 0.8, 0.66) * look_dust_tint * look_unlit_tint;
	ALPHA = v_data.x * 0.42 * facing * facing * lumps * low;
}
