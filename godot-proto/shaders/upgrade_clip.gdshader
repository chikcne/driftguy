shader_type canvas_item;

// A recording filling its frame: cropped to fit rather than squashed, with the
// corners rounded off and the ink line of the game's look drawn round it.

uniform vec2 size = vec2(226.0, 151.0);
uniform float aspect = 1.5;
uniform float corner = 6.0;
uniform vec4 ink : source_color = vec4(0.169, 0.114, 0.102, 1.0);
uniform float ink_line_px = 2.0;

void fragment() {
	float frame = size.x / size.y;
	vec2 shown = frame > aspect ? vec2(1.0, aspect / frame) : vec2(frame / aspect, 1.0);
	vec4 picture = texture(TEXTURE, (UV - 0.5) * shown + 0.5);
	vec2 off = abs(UV - 0.5) * size - size * 0.5 + corner;
	float edge = length(max(off, 0.0)) + min(max(off.x, off.y), 0.0) - corner;
	float on_ink_line = clamp(edge + ink_line_px + 0.5, 0.0, 1.0) * ink.a;
	COLOR = vec4(mix(picture.rgb, ink.rgb, on_ink_line), clamp(0.5 - edge, 0.0, 1.0));
}
