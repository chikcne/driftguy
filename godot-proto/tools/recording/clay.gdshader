shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;
stencil_mode write, compare_always, 1;

// Raiders and their wreckage as plain grey models, so that the only colour in
// the picture is what the upgrade does to them.
uniform float darkest = 0.20;
uniform float lightest = 0.62;

void fragment() {
	float tone = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	ALBEDO = pow(vec3(mix(darkest, lightest, tone)), vec3(2.2));
	ROUGHNESS = 1.0;
}
