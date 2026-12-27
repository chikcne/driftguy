const float PI_FOR_LAMBERT = 3.14159265;

struct Stroke {
	float value_shift;
	float hue_shift;
	float bristles;
};

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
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

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

Stroke brush_stroke_at(vec2 surface, vec2 direction, float length_metres, float width_metres, float seed) {
	vec2 across = vec2(-direction.y, direction.x);
	vec2 p = vec2(dot(surface, direction) / length_metres, dot(surface, across) / width_metres);
	p.y += (value_noise(p * vec2(0.9, 0.35) + seed) - 0.5) * 1.6;
	float row = floor(p.y);
	p.x += hash21(vec2(row, seed)) * 7.0 + (value_noise(vec2(p.y * 5.0, row + seed)) - 0.5) * 0.45;
	vec2 stroke_id = vec2(floor(p.x), row) + seed;
	Stroke stroke;
	stroke.value_shift = hash21(stroke_id) - 0.5;
	stroke.hue_shift = hash21(stroke_id + 71.0) - 0.5;
	stroke.bristles = value_noise(vec2(p.x * 1.5, p.y * 9.0) + seed) - 0.5;
	return stroke;
}

vec3 warmer_or_cooler(vec3 color, float hue_shift) {
	return color * vec3(1.0 + hue_shift, 1.0, 1.0 - hue_shift * 1.6);
}

// Only world materials bind these. Other users of this include keep their
// original sampler layout, and standalone ground materials stay procedural.
#ifdef WORLD_PAINT_LUTS
uniform bool use_paint_luts = false;
uniform sampler2D paint_noise_tex : repeat_enable, filter_linear;
uniform sampler2D paint_brush_tex : repeat_enable, filter_linear;
uniform sampler2D paint_fissure_tex : repeat_enable, filter_linear;

float paint_noise(vec2 p) {
	if (use_paint_luts) {
		return texture(paint_noise_tex, p / 32.0).r;
	}
	return value_noise(p);
}

Stroke paint_stroke(vec2 surface, vec2 direction, float length_metres, float width_metres, float seed, vec2 offset) {
	if (!use_paint_luts) {
		return brush_stroke_at(surface, direction, length_metres, width_metres, seed);
	}
	vec2 across = vec2(-direction.y, direction.x);
	vec2 uv = vec2(dot(surface, direction), dot(surface, across))
		/ vec2(length_metres * 16.0, width_metres * 32.0) + offset;
	vec3 shifts = texture(paint_brush_tex, uv).rgb - 0.5;
	Stroke stroke;
	stroke.value_shift = shifts.r;
	stroke.hue_shift = shifts.g;
	stroke.bristles = shifts.b;
	return stroke;
}
#endif
