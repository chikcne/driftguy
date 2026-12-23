shader_type canvas_item;

// Cross-dissolves the tail of a recording directly into its head so the loop
// wraps seamlessly with zero blank white flash frames.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D other : filter_linear, repeat_disable;
uniform float gone = 0.0;

void fragment() {
	vec3 cur = texture(screen, SCREEN_UV).rgb;
	vec3 nxt = texture(other, SCREEN_UV).rgb;
	COLOR = vec4(mix(cur, nxt, gone), 1.0);
}
