shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

// The ink line round each part of a keeper's bust: the part drawn again
// inside out, in ink, and swollen by the width of the line on the screen. It
// shows wherever the part's outline stands in front of something else: the
// nose against the cheek, the jaw against the neck. `weight` thins or
// thickens it for one part.

uniform vec3 ink : source_color = vec3(0.23, 0.12, 0.08);
uniform float width = 0.0042; // as a share of the picture's height
instance uniform float weight = 1.0;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	// The rounded normal (BustKit puts it in CUSTOM0): a part with hard edges in
	// its shading still has one unbroken line round it.
	vec3 view_normal = normalize(MODELVIEW_NORMAL_MATRIX * CUSTOM0.xyz);
	vec2 across = (PROJECTION_MATRIX * vec4(view_normal, 0.0)).xy * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	across = length(across) > 1e-6 ? normalize(across) : vec2(0.0);
	clip.xy += across * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * width * weight * 2.0 * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = ink;
}
