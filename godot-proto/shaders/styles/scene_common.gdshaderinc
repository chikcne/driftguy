uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 direction_to_sun = vec3(0.5, 0.7, 0.42);
uniform float sand_brightness_in_shadow = 0.45;
uniform float sand_brightness_in_sun = 1.15;

const float TERRAIN_CELL_METRES = 4.0;
const float REFERENCE_SCREEN_LINES = 1080.0;
const float MIN_LINE_SCALE = 0.6;
const float SAND_TOLERANCE_METRES = 0.1;
const float SAND_MIN_UPWARD_FACING = 0.9;
const vec3 SAND_LIGHT_SRGB = vec3(0.949, 0.784, 0.576);
const vec3 SAND_DARK_SRGB = vec3(0.890, 0.659, 0.451);
const vec3 SAND_SHADOW_SRGB = vec3(0.812, 0.549, 0.373);

struct Surface {
	vec3 lit_color;
	vec3 world_position;
	vec3 world_normal;
	float camera_distance;
	float height_above_sand;
	float outline_outside_nearer_object;
	float crease_or_inner_silhouette;
};

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y);
}

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

float terrain_vertex_height(vec2 sim_cell) {
	float x = sim_cell.x * TERRAIN_CELL_METRES;
	float z = sim_cell.y * TERRAIN_CELL_METRES;
	return 2.2 * sin(x * 0.021 + 1.3) * cos(z * 0.017 - 0.4)
		+ 1.5 * sin((x + z) * 0.011 + 2.1)
		+ 0.6 * sin(x * 0.063 - z * 0.047)
		+ 0.22 * sin(x * 0.21 + z * 0.17);
}

vec2 sim_grid_from_world(vec2 world_xz) {
	return vec2(world_xz.x, -world_xz.y) / TERRAIN_CELL_METRES;
}

float faceted_terrain_height(vec2 world_xz) {
	vec2 grid = sim_grid_from_world(world_xz);
	vec2 cell = floor(grid);
	vec2 t = grid - cell;
	float h00 = terrain_vertex_height(cell);
	float h11 = terrain_vertex_height(cell + vec2(1.0, 1.0));
	if (t.x >= t.y) {
		float h10 = terrain_vertex_height(cell + vec2(1.0, 0.0));
		return h00 + (h10 - h00) * t.x + (h11 - h10) * t.y;
	}
	float h01 = terrain_vertex_height(cell + vec2(0.0, 1.0));
	return h00 + (h11 - h01) * t.x + (h01 - h00) * t.y;
}

float smooth_terrain_height(vec2 world_xz) {
	return terrain_vertex_height(sim_grid_from_world(world_xz));
}

vec3 view_position(vec2 uv, float reversed_depth, mat4 inv_projection) {
	vec4 v = inv_projection * vec4(uv * 2.0 - 1.0, reversed_depth, 1.0);
	return v.xyz / v.w;
}

Surface read_surface(vec2 uv, vec2 viewport_size, mat4 inv_projection, mat4 inv_view, float line_width_at_1080) {
	vec2 px = vec2(line_width_at_1080 * max(viewport_size.y / REFERENCE_SCREEN_LINES, MIN_LINE_SCALE)) / viewport_size;
	vec2 step_x = vec2(px.x, 0.0);
	vec2 step_y = vec2(0.0, px.y);
	float depth_here = texture(depth_tex, uv).r;
	float depth_left = texture(depth_tex, uv - step_x).r;
	float depth_right = texture(depth_tex, uv + step_x).r;
	float depth_up = texture(depth_tex, uv - step_y).r;
	float depth_down = texture(depth_tex, uv + step_y).r;

	vec3 here = view_position(uv, depth_here, inv_projection);
	vec3 left = view_position(uv - step_x, depth_left, inv_projection);
	vec3 right = view_position(uv + step_x, depth_right, inv_projection);
	vec3 up = view_position(uv - step_y, depth_up, inv_projection);
	vec3 down = view_position(uv + step_y, depth_down, inv_projection);

	vec3 slope_x_on_same_face = abs(depth_left - depth_here) < abs(depth_right - depth_here) ? here - left : right - here;
	vec3 slope_y_on_same_face = abs(depth_down - depth_here) < abs(depth_up - depth_here) ? here - down : up - here;
	vec3 view_normal = normalize(cross(slope_x_on_same_face, slope_y_on_same_face));

	Surface s;
	s.lit_color = texture(screen_tex, uv).rgb;
	s.world_position = (inv_view * vec4(here, 1.0)).xyz;
	s.world_normal = normalize(mat3(inv_view) * view_normal);
	s.camera_distance = -here.z;
	s.height_above_sand = s.world_position.y - faceted_terrain_height(s.world_position.xz);

	float flat_face_is_zero_x = (depth_left + depth_right - 2.0 * depth_here) / depth_here;
	float flat_face_is_zero_y = (depth_up + depth_down - 2.0 * depth_here) / depth_here;
	float neighbours_nearer = max(flat_face_is_zero_x, 0.0) + max(flat_face_is_zero_y, 0.0);
	float neighbours_farther = max(-flat_face_is_zero_x, 0.0) + max(-flat_face_is_zero_y, 0.0);
	s.outline_outside_nearer_object = smoothstep(0.0022, 0.0050, neighbours_nearer);
	s.crease_or_inner_silhouette = smoothstep(0.0009, 0.0026, neighbours_farther);
	return s;
}

bool is_bare_sand(Surface s) {
	return abs(s.height_above_sand) < SAND_TOLERANCE_METRES && s.world_normal.y > SAND_MIN_UPWARD_FACING;
}

vec3 with_saturation(vec3 c, float amount) {
	return max(mix(vec3(luma(c)), c, amount), vec3(0.0));
}

vec3 posterized(vec3 c, float steps) {
	float brightness = luma(c);
	float perceptual = sqrt(max(brightness, 0.0));
	float stepped = (floor(perceptual * steps) + 0.6) / steps;
	return c * (stepped * stepped / max(brightness, 0.0001));
}

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

float sim_hash2(int a, int b) {
	uint h = uint(a) * 374761393u + uint(b) * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h) / 4294967296.0;
}

vec3 sand_albedo_as_meshed(vec2 world_xz) {
	vec2 grid = sim_grid_from_world(world_xz);
	vec2 cell = floor(grid);
	vec2 t = grid - cell;
	bool in_first_triangle = t.x >= t.y;
	float corner_heights = terrain_vertex_height(cell)
		+ terrain_vertex_height(cell + vec2(1.0, 1.0))
		+ terrain_vertex_height(cell + (in_first_triangle ? vec2(1.0, 0.0) : vec2(0.0, 1.0)));
	float patch_term = 0.5 + 0.5 * sin(cell.x * 0.19 + 1.7) * cos(cell.y * 0.23 - 0.6);
	float grain = sim_hash2(int(cell.x) * 2 + (in_first_triangle ? 0 : 1), int(cell.y));
	float darkness = clamp(0.55 - corner_heights / 3.0 * 0.09 + (grain - 0.5) * 0.3 + (patch_term - 0.5) * 0.35, 0.0, 1.0);
	vec3 srgb = mix(SAND_LIGHT_SRGB, SAND_DARK_SRGB, darkness);
	if (patch_term > 0.9 && grain > 0.5) {
		srgb = mix(srgb, SAND_SHADOW_SRGB, 0.5);
	}
	return srgb_to_linear(srgb);
}

float cast_shadow_on_sand(Surface s) {
	float brightness = luma(s.lit_color) / luma(sand_albedo_as_meshed(s.world_position.xz));
	float mostly_shadow = mix(sand_brightness_in_shadow, sand_brightness_in_sun, 0.3);
	float mostly_sun = mix(sand_brightness_in_shadow, sand_brightness_in_sun, 0.7);
	return 1.0 - smoothstep(mostly_shadow, mostly_sun, brightness);
}
