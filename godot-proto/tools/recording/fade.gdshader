shader_type canvas_item;

// Dissolves the picture into the paper at both ends of the loop.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 paper : source_color = vec3(1.0);
uniform float gone = 0.0;

void fragment() {
	COLOR = vec4(mix(texture(screen, SCREEN_UV).rgb, paper, gone), 1.0);
}
