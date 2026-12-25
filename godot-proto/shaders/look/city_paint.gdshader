shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_front, fog_disabled, shadows_disabled;

// A warning laid on the street, over whatever stands in it: a strip, a dashed
// lane, a ring. Each instance is a unit box centred on the ground, scaled to
// (width, height, length). Its colour is the paint's, alpha and all; its
// custom data is (shape, metres per dash, how far along the row this piece
// starts, ring's width), with shape 0 a strip and 1 a ring; 2 and 3 are the
// same drawn over everything, smoke and roofs too, on the ground's own level.

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float tallest_metres = 2.6;

varying flat mat4 to_box;
varying flat vec4 shape;
varying flat vec2 size;
varying flat float ground;

void vertex() {
	to_box = inverse(MODEL_MATRIX);
	shape = INSTANCE_CUSTOM;
	size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	ground = MODEL_MATRIX[3].y;
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	bool over = shape.x > 1.5;
	if (over) {
		vec3 eye = CAMERA_POSITION_WORLD;
		vec3 ray = world - eye;
		world = eye + ray * ((ground - eye.y) / min(ray.y, -0.001));
	}
	vec2 at = (to_box * vec4(world, 1.0)).xz;
	float ink = 0.0;
	if (mod(shape.x, 2.0) < 0.5) {
		float across = abs(at.x) * 2.0;
		ink = step(abs(at.y), 0.5) * (1.0 - smoothstep(1.0 - 0.3 / size.x, 1.0, across));
		if (shape.y > 0.0) {
			ink *= step(fract(((0.5 - at.y) * size.y + shape.z) / shape.y), 0.6);
		}
	} else {
		float off = length(at) * size.x;
		float edge = size.x * 0.5;
		ink = smoothstep(edge - shape.w - 0.12, edge - shape.w, off) * (1.0 - smoothstep(edge - 0.12, edge, off));
		if (shape.y > 0.0) {
			float turn = (atan(at.y, at.x) + PI) * edge;
			ink *= step(fract((turn + shape.z) / shape.y), 0.6);
		}
	}
	if (abs(world.y - ground) > tallest_metres) {
		ink = 0.0;
	}
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * ink;
}
