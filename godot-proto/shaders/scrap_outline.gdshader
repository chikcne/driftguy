shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;
stencil_mode write, compare_always, 1;

// Crisp comic-ink inverted-hull outline for scrap pickups.
// Scales uniformly from the local mesh origin so flat-shaded faces stay watertight.

uniform vec4 outline_color : source_color = vec4(0.169, 0.114, 0.102, 1.0);
uniform float outline_scale = 1.17;
uniform float outline_pad = 0.0;

void vertex() {
	VERTEX = VERTEX * outline_scale + sign(VERTEX) * outline_pad;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
