shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, fog_disabled, cull_disabled;

// A warm zen paper floor with no edge and no horizon. The off-white tone lets
// white tyre smoke, pale frost, and bright arcs stand out cleanly while keeping
// the quiet gallery look; raked lines let the eye read speed and drift motion.
uniform vec3 paper : source_color = vec3(0.925, 0.908, 0.878);
uniform vec3 shade : source_color = vec3(0.73, 0.72, 0.75);

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = at.z + sin(at.x * 0.09) * 1.6;
	float furrow = abs(fract(across / 1.7) - 0.5);
	float soft = fwidth(across / 1.7);
	float line = 1.0 - smoothstep(0.035, 0.035 + soft, furrow);
	ALBEDO = paper * (1.0 - 0.068 * line);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void light() {
	DIFFUSE_LIGHT = mix(shade, vec3(1.0), ATTENUATION);
}
