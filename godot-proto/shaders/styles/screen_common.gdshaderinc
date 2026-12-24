uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

const float REFERENCE_SCREEN_LINES = 1080.0;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y);
}

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

float saturation_of(vec3 c) {
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	return hi > 0.0 ? (hi - lo) / hi : 0.0;
}

vec2 pixels_at_1080(vec2 uv, vec2 screen_pixel_size) {
	return uv / screen_pixel_size * (REFERENCE_SCREEN_LINES * screen_pixel_size.y);
}

float paper_grain(vec2 reference_pixels) {
	float fibres = value_noise(reference_pixels * vec2(0.9, 0.22)) * 0.5 + value_noise(reference_pixels * 0.45) * 0.5;
	float tooth = hash21(floor(reference_pixels * 1.0));
	return fibres * 0.7 + tooth * 0.3;
}

float bayer2(vec2 cell) {
	cell = floor(cell);
	return fract(dot(cell, vec2(0.5, cell.y * 0.75)));
}

float bayer4(vec2 cell) {
	return bayer2(0.5 * cell) * 0.25 + bayer2(cell);
}

float hue_degrees(vec3 c) {
	return degrees(atan(1.7320508 * (c.g - c.b), 2.0 * c.r - c.g - c.b));
}
