shader_type sky;

// The sky seen through a garage door: the biome's haze at the horizon, a
// deeper tone overhead.

uniform vec3 horizon : source_color = vec3(0.95, 0.79, 0.63);
uniform vec3 zenith : source_color = vec3(0.6, 0.72, 0.9);

void sky() {
	COLOR = mix(horizon, zenith, smoothstep(0.0, 0.55, max(EYEDIR.y, 0.0)));
}
