shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 beam_color : source_color = vec3(1.0, 0.9, 0.68);
uniform float brightness = 0.0;
uniform float width_at_lamp = 0.3;
uniform float tallest_lit_metres = 2.5;

varying flat vec3 lamp_origin;
varying flat vec3 lamp_forward;
varying flat vec3 lamp_side;
varying flat float reach;
varying flat float half_width;

void vertex() {
	lamp_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.5, 1.0)).xyz;
	reach = length(MODEL_MATRIX[2].xyz);
	half_width = length(MODEL_MATRIX[0].xyz) * 0.5;
	lamp_forward = -MODEL_MATRIX[2].xyz / reach;
	lamp_side = normalize(MODEL_MATRIX[0].xyz);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 lit_point = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz - lamp_origin;
	float along = dot(lit_point, lamp_forward) / reach;
	float across = dot(lit_point, lamp_side) / (half_width * mix(width_at_lamp, 1.0, along));
	float cone = (1.0 - smoothstep(0.35, 1.0, abs(across))) * smoothstep(0.0, 0.07, along) * (1.0 - smoothstep(0.35, 1.0, along));
	float near_the_ground = 1.0 - smoothstep(tallest_lit_metres * 0.6, tallest_lit_metres, abs(lit_point.y));
	ALBEDO = beam_color * cone * near_the_ground * brightness;
}
