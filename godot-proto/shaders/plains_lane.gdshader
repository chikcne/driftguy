shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, blend_mix, shadows_disabled;

// The lane a herd is about to run down: chevrons on the ground sliding the
// way it will go, between two rails as wide as its front.
// COLOR is the lane's colour. INSTANCE_CUSTOM is (metres from the herd's front
// to this segment's near end, the segment's length, the lane's width, alpha).
// The strip is a unit PlaneMesh; its far end is UV.y = 0.

global uniform vec3 look_unlit_tint;

varying vec4 v_lane;
varying vec3 v_tint;

void vertex() {
	v_lane = INSTANCE_CUSTOM;
	v_tint = COLOR.rgb;
}

void fragment() {
	float across = (UV.x - 0.5) * v_lane.z;
	float along = v_lane.x + (1.0 - UV.y) * v_lane.y;
	float edge = abs(across) / (v_lane.z * 0.5);
	float v = fract((along + abs(across) * 0.7 - TIME * 16.0) / 10.0);
	float chevron = smoothstep(0.0, 0.06, v) * smoothstep(0.3, 0.22, v);
	float rail = smoothstep(1.0 - 1.4 / v_lane.z, 1.0 - 0.7 / v_lane.z, edge);
	float inside = smoothstep(1.0, 0.97, edge);
	ALBEDO = v_tint * mix(vec3(1.0), look_unlit_tint, 0.5);
	ALPHA = v_lane.w * inside * clamp(chevron * 0.3 + rail * 0.5 + 0.03, 0.0, 1.0);
}
