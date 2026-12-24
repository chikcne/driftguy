shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float brightness = 0.0;

void vertex() {
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size.x, INV_VIEW_MATRIX[1] * size.y, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float from_centre = length(UV - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.0, 0.3, from_centre);
	float halo = (1.0 - smoothstep(0.0, 1.0, from_centre));
	ALBEDO = COLOR.rgb * (core * 1.6 + halo * halo * 0.6) * brightness;
}
