shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, fog_disabled, cull_disabled;

// A white floor with no edge and no horizon. All that shows of it is shadow and
// the faint lines of a raked garden, which let the eye see how fast things go.
uniform vec3 paper : source_color = vec3(1.0);
uniform vec3 shade : source_color = vec3(0.80, 0.81, 0.85);

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = at.z + sin(at.x * 0.09) * 1.6;
	float furrow = abs(fract(across / 1.7) - 0.5);
	float soft = fwidth(across / 1.7);
	float line = 1.0 - smoothstep(0.035, 0.035 + soft, furrow);
	ALBEDO = paper * (1.0 - 0.055 * line);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void light() {
	DIFFUSE_LIGHT = mix(shade, vec3(1.0), ATTENUATION);
}
