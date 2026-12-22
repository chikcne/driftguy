shader_type canvas_item;

// A recording filling its frame: cropped to fit rather than squashed, with the
// corners rounded off.

uniform vec2 size = vec2(226.0, 151.0);
uniform float aspect = 1.5;
uniform float corner = 6.0;

void fragment() {
	float frame = size.x / size.y;
	vec2 shown = frame > aspect ? vec2(1.0, aspect / frame) : vec2(frame / aspect, 1.0);
	vec4 picture = texture(TEXTURE, (UV - 0.5) * shown + 0.5);
	vec2 off = abs(UV - 0.5) * size - size * 0.5 + corner;
	float edge = length(max(off, 0.0)) - corner;
	COLOR = vec4(picture.rgb, clamp(0.5 - edge, 0.0, 1.0));
}
