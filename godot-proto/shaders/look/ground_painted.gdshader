shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;

#define WORLD_PAINT_LUTS
#include "res://shaders/look/paint_common.gdshaderinc"

const float NO_CROSS_STREET_METRES = 100000.0;
const float DASH_CYCLE_METRES = 9.0;
const float ZEBRA_STRIPE_METRES = 1.1;
const float LOT_SLAB_METRES = 6.0;
const float PALEST_FULLY_PIGMENTED_LUMA = 0.3;
const float HUE_KEEPING_SHADOW_DEPTH = 0.34;
const float MOLTEN_CRACK_WIDENING = 2.5;
const float ZEBRA_LENGTH_METRES = 2.6;
const float PATH_PAINT_REACH_METRES = 24.0;
const float PATH_FADE_IN_METRES = 14.0;

uniform vec3 low_ground : source_color = vec3(0.89, 0.55, 0.50);
uniform vec3 mid_ground : source_color = vec3(0.97, 0.74, 0.44);
uniform vec3 high_ground : source_color = vec3(1.0, 0.90, 0.66);
uniform vec3 shadow_pigment : source_color = vec3(0.33, 0.27, 0.62);
uniform float shadow_pigment_strength = 0.8;
uniform float shadow_keeps_hue = 0.0;
uniform vec3 daylight = vec3(1.0);
uniform float lamp_light_catch = 0.3;
uniform float height_range_metres = 6.5;
uniform float broad_stroke_contrast = 0.055;
uniform float fine_stroke_contrast = 0.03;
uniform float bristle_contrast = 0.02;
uniform float hue_wander = 0.025;
uniform float ragged_shadow_edge = 0.08;
uniform float ground_saturation = 0.84;
uniform float ground_lift = 0.02;
uniform vec3 ground_ink_color : source_color = vec3(0.32, 0.21, 0.15);
uniform float slab_ink_strength = 0.36;
uniform float contour_ink_strength = 0.16;
uniform float pencil_mark_strength = 0.20;
uniform float path_meander = 0.0;

group_uniforms growth;
uniform float grass_cover = 0.0;
uniform vec3 grass_light : source_color = vec3(0.93, 0.8, 0.42);
uniform vec3 grass_dark : source_color = vec3(0.66, 0.6, 0.3);
uniform float grass_patch_metres = 14.0;
uniform float grass_blade_contrast = 1.3;
uniform float canopy_dapple = 0.0;
uniform float canopy_shadow_strength = 1.0;

group_uniforms city;
// For city_paved_over(), set by the biome that wants it (BiomeUrban.enter).
uniform float city_on = 0.0;
uniform vec4 city_roads = vec4(10.0, 5.0, 7.5, 3.0); // avenue: half road, pavement; cross street: the same
uniform vec4 city_wide = vec4(17.0, 5.0, 5.0, 0.0); // the Tramway: half road, pavement, half the track's reserve
uniform vec2 city_approach = vec2(9999.0, 0.0); // another wide avenue: which row (counted south), and from what x
uniform vec2 city_span = vec2(0.0, 100000.0); // the grid runs between these, east of its origin
uniform vec4 city_yards = vec4(0.0); // paved ground past the grid's east end: south from, to, twice

group_uniforms paving;
uniform float paving = 0.0;
uniform vec2 block_metres = vec2(100000.0, 100000.0);
// A point two streets cross at. World sets it each round (Biome.street_origin).
uniform vec2 grid_origin_metres = vec2(0.0, 0.0);
uniform float cross_streets = 0.0;
uniform float road_half_width_metres = 8.4;
uniform float road_wander_metres = 0.0;
uniform float road_edge_wear = 0.6;
uniform float lane_metres = 3.6;
uniform vec3 asphalt : source_color = vec3(0.2, 0.2, 0.23);
uniform vec3 lane_paint : source_color = vec3(0.92, 0.9, 0.82);
uniform vec3 centre_paint : source_color = vec3(0.95, 0.74, 0.2);
uniform float verge_metres = 2.0;
uniform vec3 verge_color : source_color = vec3(0.55, 0.5, 0.42);
uniform float verge_slab_metres = 0.0;
uniform float crosswalks = 0.0;
uniform float lots_paved = 0.0;
uniform vec3 lot_color : source_color = vec3(0.48, 0.48, 0.5);

group_uniforms path;
uniform vec3 path_dirt : source_color = vec3(0.72, 0.47, 0.36);
uniform float path_dirt_cover = 0.6;
uniform float path_seals_cracks : hint_range(0.0, 1.0) = 1.0;

group_uniforms fissures;
uniform float cracks = 0.0;
uniform float crack_cell_metres = 8.0;
uniform float crack_width = 0.05;
uniform vec3 crack_color : source_color = vec3(0.07, 0.06, 0.08);
uniform vec3 crack_glow = vec3(0.0);
uniform float crack_heat_spread = 0.0;
uniform float crack_lit_reach = 1.0;
uniform float molten_level = 0.0;
uniform float fleck_density = 0.0;
uniform vec3 fleck_glow = vec3(0.0);

// A swell of light running west through the cracks: where its front is (x),
// how many metres of ground behind it still glow, and how much brighter it is
// at the front. And a line west of which the cracks go dark and the ground
// dims: its x, what is left of the glow, what is left of the ground's light.
// Both do nothing as they stand. Hell's Beat (scripts/biomes/hell/beat.gd).
uniform vec3 crack_wave = vec3(1000000.0, 1.0, 0.0);
uniform vec3 dark_from_west = vec3(-1000000.0, 1.0, 1.0);

// A round floor of riveted iron plate laid over everything: its middle (x, z),
// its radius (0: none) and the radius of the turntable in it. The seams glow
// with the cracks, by plate_seam_glow.
uniform vec4 iron_plate = vec4(0.0);
uniform vec3 iron_plate_color : source_color = vec3(0.2, 0.17, 0.18);
uniform float iron_plate_seam_glow = 0.5;

// Lava (scripts/biomes/magma/lava.gd, class Lava, which sets every one of
// these). The mesh carries Lava's field in CUSTOM0: metres outside what is
// kept dry, metres off a line of crust, and cold. Lava is wherever the ground
// plus the dry lift is lower than the level: the same sum, on the same
// numbers, as Lava.depth(). Noise may shape the inside of a band and never
// its edge.
group_uniforms lava;
uniform float lava_on = 0.0;
uniform float lava_level = -100.0;
uniform vec4 lava_west = vec4(0.0, 2.0, 1500.0, 5.0); // west border x, drop, reach, border drop
uniform vec4 lava_ends = vec4(-150.0, 250.0, -300.0, 100.0); // border drop from, to; east drop from, to
uniform vec2 lava_east = vec2(0.0, 7.0); // east border x, drop
uniform vec4 lava_pool = vec4(0.0, 0.0, -100.0, 1.0); // another biome's: from x, to x, level, fade
uniform vec3 lava_bands = vec3(0.35, 0.95, 8.0); // skin depth, hot depth, a pool's drop
uniform vec4 lava_crust = vec4(1.17, 1.0, 5.4, 9.0); // rise, sink, full within, fading over
uniform vec3 lava_lift = vec3(6.5, 1.2, 6.0); // metres, full within, falling over
uniform float lava_lit_reach = 0.0; // how much of the cool ground's veins are lit
uniform vec3 lava_glow = vec3(0.86, 0.115, 0.008);
uniform vec3 lava_rim = vec3(1.7, 0.72, 0.12);
uniform vec3 lava_raft : source_color = vec3(0.16, 0.05, 0.03);
uniform vec3 cold_ground : source_color = vec3(0.5, 0.56, 0.6);
uniform float lava_surge = 0.0;

varying vec3 world_position;
varying vec2 path_at;
varying vec2 path_style;
varying vec3 painted;
varying float shadow_edge_offset;
varying float canopy_shade;
varying vec3 lava_field;

struct Fissures {
	float gap;
	float plate_seed;
};

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	path_at = UV;
	path_style = UV2;
	lava_field = CUSTOM0.xyz;
}

float lava_level_at(float x) {
	float here = -100.0;
	if (lava_level > -99.0) {
		float into = x - lava_west.x;
		here = lava_level - lava_west.y * (1.0 - smoothstep(0.0, lava_west.z, into))
			- lava_west.w * (1.0 - smoothstep(lava_ends.x, lava_ends.y, into))
			- lava_east.y * smoothstep(lava_ends.z, lava_ends.w, x - lava_east.x);
	}
	if (lava_pool.z > -99.0) {
		float theirs = lava_pool.z - lava_bands.z * (1.0 - smoothstep(lava_pool.x, lava_pool.x + lava_pool.w, x))
			- lava_bands.z * smoothstep(lava_pool.y - lava_pool.w, lava_pool.y, x);
		here = max(here, theirs);
	}
	return here;
}

float painted_line(float distance_from_line, float half_width) {
	return 1.0 - smoothstep(half_width, half_width + 0.07, abs(distance_from_line));
}

// Sparse localized pencil-sketch / micro-hatch clusters to break up solid matte ground
// while keeping ~85% of the floor completely clean and calm.
float pencil_marks_at(vec2 surface) {
	float island = smoothstep(0.58, 0.73, paint_noise(surface * 0.13 + vec2(17.3, 9.1)));
	if (island <= 0.001) {
		return 0.0;
	}
	float wobble = (paint_noise(surface * 0.32 + vec2(3.7, 21.4)) - 0.5) * 1.25;
	vec2 rot = vec2(surface.x * 0.88 + surface.y * 0.47, -surface.x * 0.47 + surface.y * 0.88);
	float across = rot.y * 1.25 + wobble;
	float row_id = floor(across);
	float along = rot.x * 0.36 + row_id * 1.73;
	float stroke_dist = abs(fract(across) - 0.5);
	float px_blur = max(fwidth(across) * 0.9, 0.032);
	float line = 1.0 - smoothstep(0.028, 0.028 + px_blur, stroke_dist);
	float jitter = (paint_noise(vec2(row_id * 0.41, floor(along) * 0.37) + 11.0) - 0.5) * 0.35;
	float seg = abs(fract(along + jitter) - 0.5);
	float flick = 1.0 - smoothstep(0.16, 0.34, seg);
	float tooth = smoothstep(0.24, 0.56, paint_noise(surface * 0.8 + vec2(5.0, 31.0)));
	return line * flick * island * (0.55 + 0.45 * tooth);
}

float grass_grown_at(vec2 surface, Stroke blades) {
	float patch = paint_noise(surface / grass_patch_metres + 17.0) * 0.65
		+ paint_noise(surface / (grass_patch_metres * 0.27) + 5.0) * 0.35;
	float bare_below = 1.0 - grass_cover;
	return smoothstep(bare_below - 0.1, bare_below + 0.1, patch + blades.value_shift * 0.08);
}

vec3 grass_tone(Stroke blades) {
	float calm_contrast = grass_blade_contrast * 0.36;
	return mix(grass_dark, grass_light, clamp(0.5 + blades.value_shift * calm_contrast + blades.bristles * calm_contrast * 0.25, 0.0, 1.0));
}

float canopy_shade_at(vec2 surface) {
	float leaves = paint_noise(surface / 5.5 + 31.0) * 0.6
		+ paint_noise(surface / 1.6 + vec2(9.0 + TIME * 0.12, 4.0)) * 0.4;
	return smoothstep(0.5, 0.66, leaves) * canopy_dapple;
}

Fissures fissures_at(vec2 surface) {
	Fissures fissures;
	if (use_paint_luts) {
		vec2 uv = surface / (crack_cell_metres * 8.0);
		fissures.gap = texture(paint_fissure_tex, uv).r;
		// Each plate pulses as one. Only the distance may blend across an edge.
		vec2 size = vec2(textureSize(paint_fissure_tex, 0));
		ivec2 texel = ivec2(mod(floor(uv * size), size));
		fissures.plate_seed = texelFetch(paint_fissure_tex, texel, 0).g;
		return fissures;
	}
	vec2 p = surface / crack_cell_metres;
	p += (vec2(value_noise(p * 1.7 + 3.0), value_noise(p * 1.7 + 11.0)) - 0.5) * 0.55;
	vec2 cell = floor(p);
	vec2 within = fract(p);
	float nearest = 8.0;
	float second = 8.0;
	vec2 nearest_cell = cell;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 neighbour = vec2(float(x), float(y));
			vec2 site_cell = cell + neighbour;
			vec2 to_site = neighbour + hash22(site_cell) - within;
			float distance_squared = dot(to_site, to_site);
			if (distance_squared < nearest) {
				second = nearest;
				nearest = distance_squared;
				nearest_cell = site_cell;
			} else if (distance_squared < second) {
				second = distance_squared;
			}
		}
	}
	fissures.gap = sqrt(second) - sqrt(nearest);
	fissures.plate_seed = hash21(nearest_cell + 113.0);
	return fissures;
}

float fleck_at(vec2 surface) {
	vec2 grid = surface / 0.9;
	vec2 cell = floor(grid);
	vec2 centre = vec2(hash21(cell + 5.0), hash21(cell + 23.0)) * 0.7 + 0.15;
	float present = step(1.0 - fleck_density, hash21(cell + 91.0));
	float twinkle = 0.6 + 0.4 * sin(TIME * 2.3 + hash21(cell) * 40.0);
	return present * twinkle * (1.0 - smoothstep(0.05, 0.16, length(fract(grid) - centre)));
}

vec2 lane_lines(float across, float along, float half_width) {
	float off_centre = abs(across);
	float edge = painted_line(off_centre - (half_width - 0.55), 0.1);
	float lane = round(off_centre / lane_metres);
	float dashes = step(0.5, fract(along / DASH_CYCLE_METRES));
	bool divides_lanes = lane >= 1.0 && lane * lane_metres < half_width - 1.6;
	float divider = divides_lanes ? painted_line(off_centre - lane * lane_metres, 0.09) * dashes : 0.0;
	float is_wide_road = step(lane_metres * 1.5, half_width);
	float centre = mix(painted_line(across, 0.1) * dashes, painted_line(off_centre - 0.24, 0.09), is_wide_road);
	return vec2(max(edge, divider), centre);
}

// The iron floor's colour at a point, with how much its seams glow in a.
vec4 plate_at(vec2 surface, Stroke broad, Stroke fine) {
	vec2 from_middle = surface - iron_plate.xy;
	float out_by = length(from_middle);
	float bearing = atan(from_middle.x, from_middle.y);
	float blur = max(fwidth(out_by), 0.02);
	bool turntable = out_by < iron_plate.w;
	// Rings of plates 9 m deep, each ring's joints offset from the last.
	float ring = floor(out_by / 9.0);
	float to_ring_seam = abs(fract(out_by / 9.0 + 0.5) - 0.5) * 9.0;
	float plates = max(6.0, floor(TAU * (ring + 0.5)));
	float round_by = bearing / TAU * plates + ring * 0.37;
	float to_joint = abs(fract(round_by + 0.5) - 0.5) / plates * TAU * out_by;
	if (turntable) {
		// Planks across the turntable, and the rails it carries.
		to_ring_seam = abs(fract(from_middle.x / 2.0 + 0.5) - 0.5) * 2.0;
		to_joint = 10.0;
	}
	float seam = 1.0 - smoothstep(0.07, 0.07 + blur * 1.5, min(to_ring_seam, to_joint));
	float tint = 0.86 + 0.28 * hash21(vec2(floor(round_by), ring + 3.0));
	vec3 iron = iron_plate_color * tint * (1.0 + broad.value_shift * 0.3 + fine.value_shift * 0.16 + fine.bristles * 0.16);
	iron = mix(iron, iron * 0.45, seam);
	// Rails like spokes, twelve of them, and the through-track east to west.
	float spoke = abs(fract(bearing / TAU * 12.0) - 0.5) / 12.0 * TAU * out_by;
	float rail = 1.0 - smoothstep(0.1, 0.1 + blur, abs(spoke - 0.85));
	rail *= step(iron_plate.w + 1.0, out_by) * 0.5;
	float through = 1.0 - smoothstep(0.16, 0.16 + blur, abs(abs(from_middle.y) - 1.4));
	through *= step(abs(from_middle.x), 85.0);
	float sleeper = step(abs(from_middle.y), 2.4) * step(fract(from_middle.x / 1.6), 0.3) * step(abs(from_middle.x), 85.0);
	iron = mix(iron, iron * 0.6, sleeper * 0.8);
	iron = mix(iron, vec3(0.5, 0.46, 0.45), max(rail, through) * 0.75);
	float rim = 1.0 - smoothstep(0.35, 0.35 + blur, abs(out_by - iron_plate.w));
	iron = mix(iron, vec3(0.42, 0.36, 0.34), rim);
	return vec4(iron, seam * (turntable ? 0.0 : 1.0));
}

vec3 paved_over(vec3 natural, vec2 surface, Stroke broad, Stroke fine) {
	vec2 plan = surface - vec2(grid_origin_metres.x, -grid_origin_metres.y);
	plan.x += sin(surface.y * 0.011) * road_wander_metres;
	vec2 from_road = (fract(plan / block_metres + 0.5) - 0.5) * block_metres;
	float to_avenue = abs(from_road.x);
	float to_street = mix(NO_CROSS_STREET_METRES, abs(from_road.y), cross_streets);
	bool on_avenue = to_avenue < to_street;
	float to_road = on_avenue ? to_avenue : to_street;
	float to_crossing = on_avenue ? to_street : to_avenue;
	float across = on_avenue ? from_road.x : from_road.y;
	float along = on_avenue ? plan.y : plan.x;

	float worn_edge = to_road + (paint_noise(surface * 0.45 + 70.0) - 0.5) * 2.0 * road_edge_wear;
	float on_road = 1.0 - smoothstep(-0.12, 0.12, worn_edge - road_half_width_metres);
	float on_verge = 1.0 - smoothstep(-0.15, 0.15, worn_edge - road_half_width_metres - verge_metres);

	vec3 road = asphalt * (1.0 + broad.value_shift * 0.06 + fine.value_shift * 0.03 + fine.bristles * 0.025);
	float junction_reach = road_half_width_metres + verge_metres;
	float clear_of_junction = step(junction_reach + 1.6 + ZEBRA_LENGTH_METRES, to_crossing);
	float paint_kept = smoothstep(0.22, 0.42, paint_noise(surface * 0.8 + 21.0) + fine.bristles * 0.3);
	vec2 lines = lane_lines(across, along, road_half_width_metres) * clear_of_junction * paint_kept;
	float in_zebra = crosswalks * step(junction_reach + 0.8, to_crossing) * step(to_crossing, junction_reach + 0.8 + ZEBRA_LENGTH_METRES)
		* step(abs(across), road_half_width_metres - 0.7);
	float zebra = in_zebra * step(0.5, fract(across / ZEBRA_STRIPE_METRES)) * paint_kept;
	road = mix(road, lane_paint, max(lines.x, zebra) * 0.9);
	road = mix(road, centre_paint, lines.y * 0.9);

	vec3 verge = verge_color * (1.0 + fine.value_shift * 0.04 + broad.value_shift * 0.025 + fine.bristles * 0.02);
	if (verge_slab_metres > 0.0) {
		float to_seam = abs(fract(along / verge_slab_metres + 0.5) - 0.5) * verge_slab_metres;
		float slab_line = 1.0 - smoothstep(0.025, 0.085, to_seam);
		verge = mix(verge, ground_ink_color, slab_line * slab_ink_strength * 0.65);
	}
	float kerb = painted_line(worn_edge - road_half_width_metres - 0.12, 0.1);
	verge *= 1.0 - 0.22 * kerb;

	float block_seed = hash21(floor(plan / block_metres + 0.5));
	vec3 lot = lot_color * (0.93 + block_seed * 0.14)
		* (1.0 + broad.value_shift * 0.05 + fine.value_shift * 0.03 + fine.bristles * 0.02);
	vec2 to_slab_seam = abs(fract(plan / LOT_SLAB_METRES + 0.5) - 0.5) * LOT_SLAB_METRES;
	float lot_line = 1.0 - smoothstep(0.03, 0.10, min(to_slab_seam.x, to_slab_seam.y));
	lot = mix(lot, ground_ink_color, lot_line * slab_ink_strength * 0.58);

	vec3 paved = mix(natural, lot, lots_paved);
	paved = mix(paved, verge, on_verge);
	paved = mix(paved, road, on_road);
	return mix(natural, paved, paving);
}

// A city whose avenues (east-west) and cross streets (north-south) differ in
// width, for a biome that sets city_on. Nothing here changes any other.
vec3 city_paved_over(vec3 natural, vec2 surface, Stroke broad, Stroke fine) {
	vec2 plan = surface - vec2(grid_origin_metres.x, -grid_origin_metres.y);
	vec2 cell = floor(plan / block_metres + 0.5);
	vec2 off = plan - cell * block_metres;
	bool tramway = abs(cell.y) < 0.5;
	bool approach = abs(cell.y - city_approach.x) < 0.5 && plan.x > city_approach.y;
	float avenue_road = tramway || approach ? city_wide.x : city_roads.x;
	float avenue_wall = avenue_road + city_roads.y;
	float cross_road = city_roads.z;
	float cross_wall = cross_road + city_roads.w;
	float worn = (paint_noise(surface * 0.45 + 70.0) - 0.5) * 2.0 * road_edge_wear;
	float to_avenue = abs(off.y) - avenue_road + worn;
	float to_cross = abs(off.x) - cross_road + worn;
	float inside = step(city_span.x, plan.x) * step(plan.x, city_span.y);
	float past_ring = step(plan.x, city_span.x);
	// West of Cross Street 0: a 4-lane North-South Ring Road boulevard directly
	// fronting the Urban outposts (east wall at bx = -6 m, 5 m sidewalk to bx = -1 m,
	// asphalt from bx = -1..+22 m centered at bx = 10.5 m / plan.x = -89.5 m), linked
	// to the city grid by continuing avenues & the Tramway across a paved esplanade.
	float ring_off = plan.x + 89.5;
	float ring_road_half = 11.5;
	float ring_verge_half = 16.5;
	float to_ring = abs(ring_off) - ring_road_half + worn;
	float on_ring_road = 1.0 - smoothstep(-0.12, 0.12, to_ring);
	// Avenues connect cleanly into the east side of the Ring Road (no orphaned stubs west of it),
	// while the Tramway continues west all the way past the rail outpost.
	float ave_west_limit = tramway ? -170.0 : -89.5;
	float on_ring_ave = (1.0 - smoothstep(-0.12, 0.12, to_avenue)) * step(ave_west_limit, plan.x);
	float on_ring_drive = max(on_ring_road, on_ring_ave);
	float on_road = max((1.0 - smoothstep(-0.12, 0.12, min(to_avenue, to_cross))) * inside, on_ring_drive * past_ring);

	vec3 road = asphalt * (1.0 + broad.value_shift * 0.05 + fine.value_shift * 0.025 + fine.bristles * 0.02);
	// Tyre-polished lanes and old patches.
	road *= 0.96 + 0.08 * paint_noise(surface * vec2(0.05, 0.05) + 9.0);
	float paint_kept = smoothstep(0.24, 0.46, paint_noise(surface * 0.8 + 21.0) + fine.bristles * 0.3);
	bool in_avenue = to_avenue < 0.0 && abs(off.x) > cross_wall + 1.4 + ZEBRA_LENGTH_METRES;
	bool in_cross = to_cross < 0.0 && abs(off.y) > avenue_wall + 1.4 + ZEBRA_LENGTH_METRES;
	vec2 lines = vec2(0.0);
	if (inside > 0.5) {
		if (in_avenue) {
			if (tramway) {
				float lane = abs(off.y) - (city_wide.z + avenue_road) * 0.5;
				lines.x = max(painted_line(lane, 0.09) * step(0.5, fract(plan.x / DASH_CYCLE_METRES)), painted_line(abs(off.y) - avenue_road + 0.5, 0.1));
			} else {
				lines = lane_lines(off.y, plan.x, avenue_road);
			}
		} else if (in_cross) {
			lines = lane_lines(off.x, plan.y, cross_road);
		}
	} else if (past_ring > 0.5) {
		bool in_ring_ns = to_ring < 0.0 && abs(off.y) > avenue_wall + 1.4 + ZEBRA_LENGTH_METRES;
		bool in_ring_ew = to_avenue < 0.0 && plan.x > ave_west_limit && abs(ring_off) > ring_verge_half + 1.4 + ZEBRA_LENGTH_METRES && plan.x < city_span.x - 1.4 - ZEBRA_LENGTH_METRES;
		if (in_ring_ns) {
			lines = lane_lines(ring_off, plan.y, ring_road_half);
		} else if (in_ring_ew) {
			if (tramway) {
				float lane = abs(off.y) - (city_wide.z + avenue_road) * 0.5;
				lines.x = max(painted_line(lane, 0.09) * step(0.5, fract(plan.x / DASH_CYCLE_METRES)), painted_line(abs(off.y) - avenue_road + 0.5, 0.1));
			} else {
				lines = lane_lines(off.y, plan.x, avenue_road);
			}
		}
	}
	float zebra_avenue = step(cross_wall + 0.8, abs(off.x)) * step(abs(off.x), cross_wall + 0.8 + ZEBRA_LENGTH_METRES)
		* step(abs(off.y), avenue_road - 0.7) * step(0.5, fract(off.y / ZEBRA_STRIPE_METRES)) * step(tramway ? city_wide.z + 0.6 : 0.0, abs(off.y));
	float zebra_cross = step(avenue_wall + 0.8, abs(off.y)) * step(abs(off.y), avenue_wall + 0.8 + ZEBRA_LENGTH_METRES)
		* step(abs(off.x), cross_road - 0.7) * step(0.5, fract(off.x / ZEBRA_STRIPE_METRES));
	float zebra_ring_ns = step(avenue_wall + 0.8, abs(off.y)) * step(abs(off.y), avenue_wall + 0.8 + ZEBRA_LENGTH_METRES)
		* step(abs(ring_off), ring_road_half - 0.7) * step(0.5, fract(ring_off / ZEBRA_STRIPE_METRES));
	float zebra_ring_ew = step(ring_verge_half + 0.8, abs(ring_off)) * step(abs(ring_off), ring_verge_half + 0.8 + ZEBRA_LENGTH_METRES)
		* step(ave_west_limit, plan.x) * step(abs(off.y), avenue_road - 0.7) * step(0.5, fract(off.y / ZEBRA_STRIPE_METRES)) * step(tramway ? city_wide.z + 0.6 : 0.0, abs(off.y));
	float zebra_any = inside > 0.5 ? max(zebra_avenue, zebra_cross) : max(zebra_ring_ns, zebra_ring_ew);
	float road_paint_zone = max(inside, past_ring);
	road = mix(road, lane_paint, max(lines.x, zebra_any * crosswalks) * paint_kept * 0.85 * road_paint_zone);
	road = mix(road, centre_paint, lines.y * paint_kept * 0.85 * road_paint_zone);

	// Pavement from the kerb to the walls, and slabs over every open block and ring esplanade.
	float on_city_verge = (1.0 - smoothstep(-0.15, 0.15, min(abs(off.y) - avenue_wall, abs(off.x) - cross_wall))) * inside;
	float on_ring_ns_verge = (1.0 - smoothstep(-0.15, 0.15, abs(ring_off) - ring_verge_half)) * past_ring;
	float on_ring_ew_verge = (1.0 - smoothstep(-0.15, 0.15, abs(off.y) - avenue_wall)) * past_ring * step(ave_west_limit, plan.x);
	float on_verge = max(on_city_verge, max(on_ring_ns_verge, on_ring_ew_verge));
	vec3 verge = verge_color * (1.0 + fine.value_shift * 0.04 + broad.value_shift * 0.025 + fine.bristles * 0.02);
	vec2 to_seam = abs(fract(plan / verge_slab_metres + 0.5) - 0.5) * verge_slab_metres;
	float verge_line = 1.0 - smoothstep(0.025, 0.085, min(to_seam.x, to_seam.y));
	verge = mix(verge, ground_ink_color, verge_line * slab_ink_strength * 0.58);
	verge *= 1.0 - 0.25 * max(painted_line(to_avenue - 0.14, 0.12) * step(0.0, to_cross), painted_line(to_cross - 0.14, 0.12) * step(0.0, to_avenue));
	float block_seed = hash21(floor(plan / block_metres) + 3.0);
	vec3 lot = lot_color * (0.95 + block_seed * 0.10) * (1.0 + broad.value_shift * 0.04 + fine.value_shift * 0.025 + fine.bristles * 0.015);
	vec2 to_slab_seam = abs(fract(plan / LOT_SLAB_METRES + 0.5) - 0.5) * LOT_SLAB_METRES;
	float lot_line = 1.0 - smoothstep(0.03, 0.10, min(to_slab_seam.x, to_slab_seam.y));
	lot = mix(lot, ground_ink_color, lot_line * slab_ink_strength * 0.55);

	vec3 paved = mix(lot, verge, on_verge);
	paved = mix(paved, road, on_road);
	if (tramway) {
		// The reserve the track runs in: setts, crossed by every street and the ring road.
		float across_street = inside > 0.5 ? smoothstep(-0.1, 0.1, abs(off.x) - cross_road) : smoothstep(-0.1, 0.1, abs(ring_off) - ring_road_half);
		float reserve = (1.0 - smoothstep(-0.1, 0.1, abs(off.y) - city_wide.z)) * across_street;
		vec3 setts = verge_color * vec3(0.62, 0.6, 0.56) * (0.86 + 0.28 * hash21(floor(surface / vec2(0.62, 0.42))));
		paved = mix(paved, setts, reserve * road_paint_zone);
	}
	if (plan.x > city_span.y) {
		// Behind the blast wall: swept yards, and past them only the pit.
		float z = plan.y;
		float in_yard = max(step(city_yards.x, z) * step(z, city_yards.y), step(city_yards.z, z) * step(z, city_yards.w));
		paved = mix(asphalt * 0.16, lot * 1.1, in_yard);
	}
	return paved;
}

vec3 path_over(vec3 natural, vec2 surface, Stroke broad, Stroke fine) {
	float half_width = path_style.x;
	float paved = path_style.y;
	float off_centre = abs(path_at.x);
	float ragged = (paint_noise(surface * 0.45 + 70.0) - 0.5) * 2.0;

	// The path fades in where it starts.
	float begun = smoothstep(0.0, PATH_FADE_IN_METRES, path_at.y);
	// Organic visual meander + asymmetric worn-bank swell for natural dirt tracks
	// (fades in smoothly past the outpost gate so the track leaves the bay straight).
	float meander = path_meander * smoothstep(0.0, 28.0, path_at.y);
	float bend = sin(path_at.y * 0.055) * 1.15
		+ (paint_noise(vec2(path_at.y * 0.032, 7.0)) - 0.5) * 3.4
		+ (paint_noise(vec2(path_at.y * 0.085, 23.0)) - 0.5) * 1.5;
	float shifted_x = path_at.x + bend * meander;
	float dirt_off_centre = abs(shifted_x);
	float side = shifted_x >= 0.0 ? 1.0 : -1.0;
	float bank_swell = ((paint_noise(vec2(path_at.y * 0.065, side * 4.3 + 19.0)) - 0.5) * 2.4
		+ (paint_noise(vec2(path_at.y * 0.16, side * 7.1 + 51.0)) - 0.5) * 1.15) * meander;
	float worn_dirt = dirt_off_centre + bank_swell + ragged * mix(0.68, 0.92, clamp(meander, 0.0, 1.0));
	float on_track = (1.0 - smoothstep(-0.75, 0.85, worn_dirt - half_width)) * begun;
	vec3 calm_path_dirt = mix(vec3(luma(path_dirt)), path_dirt, ground_saturation) + vec3(ground_lift);
	vec3 dirt = mix(natural * 0.85, calm_path_dirt, path_dirt_cover)
		* (1.0 + broad.value_shift * 0.045 + fine.value_shift * 0.03 + fine.bristles * 0.03);
	float rut_wear = 0.45 + 0.55 * paint_noise(vec2(path_at.y * 0.11, shifted_x * 0.6 + 3.0));
	float ruts = (1.0 - smoothstep(0.25, 0.7, abs(dirt_off_centre - half_width * 0.44))) * rut_wear;
	dirt *= 1.0 - 0.14 * ruts;
	vec3 tracked = mix(natural, dirt, on_track * 0.9);
	if (paved <= 0.0) {
		return tracked;
	}

	float worn_edge = off_centre + ragged * road_edge_wear;
	float on_road = 1.0 - smoothstep(-0.12, 0.12, worn_edge - half_width);
	float on_verge = 1.0 - smoothstep(-0.15, 0.15, worn_edge - half_width - verge_metres);
	vec3 road = asphalt * (1.0 + broad.value_shift * 0.06 + fine.value_shift * 0.03 + fine.bristles * 0.025);
	float paint_kept = smoothstep(0.22, 0.42, paint_noise(surface * 0.8 + 21.0) + fine.bristles * 0.3);
	vec2 lines = lane_lines(path_at.x, path_at.y, half_width) * paint_kept;
	road = mix(road, lane_paint, lines.x * 0.9);
	road = mix(road, centre_paint, lines.y * 0.9);
	vec3 verge = verge_color * (1.0 + fine.value_shift * 0.04 + broad.value_shift * 0.025 + fine.bristles * 0.02);
	verge *= 1.0 - 0.22 * painted_line(worn_edge - half_width - 0.12, 0.1);
	vec3 surfaced = mix(mix(natural, verge, on_verge), road, on_road);
	return mix(tracked, surfaced, paved * begun);
}

// Urban route indicator: dark rubber tyre burnout tracks underneath weathered
// hazard-ochre stenciled forward chevrons (>>>) on city asphalt.
vec3 city_path_over(vec3 natural, vec2 surface, Stroke broad, Stroke fine, out vec3 out_glow) {
	out_glow = vec3(0.0);
	float begun = smoothstep(0.0, PATH_FADE_IN_METRES, path_at.y);
	if (begun <= 0.001) {
		return natural;
	}
	float ax = abs(path_at.x);
	float along = path_at.y;
	float wear = smoothstep(0.16, 0.42, paint_noise(surface * 0.72 + 17.0) + fine.bristles * 0.25);
	float dusk = 1.0 - smoothstep(0.32, 0.78, luma(daylight));

	// 1) Dark rubber drift / tyre tracks carved by prior runners along the clear line.
	float weave = sin(along * 0.11) * 0.22 + (paint_noise(vec2(along * 0.05, 5.0)) - 0.5) * 0.42;
	float tx = path_at.x + weave;
	float track_l = 1.0 - smoothstep(0.18, 0.46, abs(tx - 0.88));
	float track_r = 1.0 - smoothstep(0.18, 0.46, abs(tx + 0.88));
	float streak = 0.56 + 0.44 * paint_noise(vec2(along * 0.18, tx * 2.6 + 11.0));
	float smudge = (1.0 - smoothstep(0.55, 1.50, abs(tx))) * 0.30 * (0.5 + 0.5 * paint_noise(vec2(along * 0.09, tx * 1.4 + 31.0)));
	float rubber = clamp((max(track_l, track_r) * streak * 0.70 + smudge) * begun, 0.0, 0.78);
	vec3 col = mix(natural, vec3(0.08, 0.08, 0.10), rubber);

	// 2) Weathered hazard-ochre stenciled forward chevrons (>>>) over the tracks.
	float period = 7.5;
	float cy = fract(along / period) * period - period * 0.5;
	float chev_line = abs(cy + ax * 0.86);
	float chev_mask = (1.0 - smoothstep(1.44, 1.58, ax)) * smoothstep(0.06, 0.13, ax);
	float chev = (1.0 - smoothstep(0.26, 0.34, chev_line)) * chev_mask;
	float chev_ink = (1.0 - smoothstep(0.34, 0.41, chev_line)) * chev_mask * (1.0 - chev);

	vec3 ochre = vec3(0.88, 0.68, 0.16) * (0.94 + broad.value_shift * 0.04 + fine.value_shift * 0.025);
	float tyre_scuff = 1.0 - rubber * 0.24;
	float paint = chev * (0.76 + 0.24 * wear) * tyre_scuff * begun;
	col = mix(col, ground_ink_color, chev_ink * 0.42 * begun);
	col = mix(col, ochre, paint * 0.92);
	out_glow = ochre * paint * (0.04 + 0.30 * dusk);
	return col;
}

void fragment() {
	vec2 surface = world_position.xz;
	float height = clamp(world_position.y / height_range_metres + 0.5 + (paint_noise(surface * 0.12) - 0.5) * 0.3, 0.0, 1.0);
	vec3 tone = height < 0.5 ? mix(low_ground, mid_ground, height * 2.0) : mix(mid_ground, high_ground, height * 2.0 - 1.0);

	Stroke broad = paint_stroke(surface, vec2(0.82, 0.57), 6.0, 1.7, 0.0, vec2(0.0));
	Stroke fine = paint_stroke(surface, vec2(0.57, -0.82), 2.6, 0.75, 40.0, vec2(0.37, 0.61));

	float bare = 1.0;
	if (grass_cover > 0.0) {
		Stroke blades = paint_stroke(surface, vec2(0.26, 0.97), 1.5, 0.17, 90.0, vec2(0.73, 0.19));
		float grown = grass_grown_at(surface, blades);
		tone = mix(tone, grass_tone(blades), grown);
		bare = 1.0 - grown;
	}

	// Calm D1 matte wash on natural terrain (low painterly blotch, softer saturation).
	vec3 calm_tone = mix(vec3(luma(tone)), tone, ground_saturation) + vec3(ground_lift);
	float value = 1.0 + broad.value_shift * broad_stroke_contrast + fine.value_shift * fine_stroke_contrast
		+ (broad.bristles + fine.bristles) * bristle_contrast;
	vec3 ground = warmer_or_cooler(calm_tone, (broad.hue_shift + fine.hue_shift * 0.6) * hue_wander) * value;

	// Sparse delicate drawn-on ground contour ripples & minimal pencil-write clusters
	// on natural terrain to break up flat matte solidity without clutter.
	float floor_marks = 0.0;
	if (contour_ink_strength > 0.001) {
		float ripple_field = surface.y * 0.14 + (paint_noise(surface * 0.08 + 7.0) - 0.5) * 2.2;
		float iso = abs(fract(ripple_field) - 0.5);
		float line_w = max(fwidth(ripple_field) * 0.85, 0.014);
		float contour = 1.0 - smoothstep(line_w * 0.4, line_w * 1.4, iso);
		float sparse_cluster = smoothstep(0.56, 0.72, paint_noise(surface * 0.055 + 41.0));
		floor_marks = max(floor_marks, contour * sparse_cluster * contour_ink_strength);
	}
	if (pencil_mark_strength > 0.001) {
		floor_marks = max(floor_marks, pencil_marks_at(surface) * pencil_mark_strength);
	}
	if (floor_marks > 0.001) {
		ground = mix(ground, ground_ink_color, floor_marks);
	}

	if (paving > 0.0) {
		ground = city_on > 0.5 ? city_paved_over(ground, surface, broad, fine) : paved_over(ground, surface, broad, fine);
	}
	vec3 path_glow = vec3(0.0);
	if (abs(path_at.x) < PATH_PAINT_REACH_METRES) {
		if (city_on > 0.5) {
			ground = city_path_over(ground, surface, broad, fine, path_glow);
		} else {
			ground = path_over(ground, surface, broad, fine);
			// The path is laid over cracks and lava: neither shows through it.
			float sealed = (1.0 - smoothstep(-0.7, 0.7, abs(path_at.x) - path_style.x)) * smoothstep(0.0, PATH_FADE_IN_METRES, path_at.y);
			bare *= 1.0 - sealed * path_seals_cracks;
		}
	}

	float plate_seams = 0.0;
	if (iron_plate.z > 0.0) {
		float out_by = distance(surface, iron_plate.xy);
		if (out_by < iron_plate.z + 2.0) {
			float on_plate = 1.0 - smoothstep(iron_plate.z - 0.4, iron_plate.z + 0.4, out_by);
			vec4 plate = plate_at(surface, broad, fine);
			ground = mix(ground, plate.rgb, on_plate);
			plate_seams = plate.a * on_plate;
			bare *= 1.0 - on_plate;
		}
	}

	// Lava and the heat bands round it, from the exact height.
	float open_lava = 0.0;
	float lava_skin = 0.0;
	float ground_heat = 0.0;
	float lava_depth = 100.0;
	if (lava_on > 0.0) {
		float level = lava_level_at(world_position.x);
		if (level > -99.0) {
			float natural_depth = world_position.y - level;
			float lift = lava_lift.x * clamp(1.0 - (lava_field.x - lava_lift.y) / lava_lift.z, 0.0, 1.0);
			float crust = clamp(1.0 + (lava_crust.z - lava_field.y) / lava_crust.w, 0.0, 1.0);
			lava_depth = max(natural_depth + lift, crust * lava_crust.x - lava_crust.y);
			float edge = max(fwidth(lava_depth), 0.0005);
			open_lava = 1.0 - smoothstep(-edge, edge, lava_depth);
			lava_skin = (1.0 - smoothstep(lava_bands.x - edge, lava_bands.x + edge, lava_depth)) * (1.0 - open_lava);
			float kept_cold = clamp(lava_field.z, 0.0, 1.0);
			ground_heat = clamp((lava_bands.y - natural_depth) / (lava_bands.y - lava_bands.x), 0.0, 1.0) * (1.0 - kept_cold) * bare;
			// Cold ground: frost-grey fused slag, with no cracks in it.
			vec3 frosted = cold_ground * (0.86 + broad.value_shift * 0.2 + fine.bristles * 0.14 + 0.2 * paint_noise(surface * 0.9 + 3.0));
			ground = mix(ground, frosted, kept_cold * 0.85);
			bare *= 1.0 - kept_cold;
			// Hot ground darkens and reddens; skin is black plate.
			ground = mix(ground, ground * vec3(1.15, 0.62, 0.5), ground_heat * 0.55);
			ground *= 1.0 - 0.5 * lava_skin;
		}
	}

	vec3 glow = path_glow;
	if (cracks > 0.0) {
		Fissures fissures = fissures_at(surface);
		float molten = (1.0 - smoothstep(molten_level - 0.05, molten_level + 0.05, height)) * step(0.001, molten_level);
		molten = max(molten, lava_skin * 0.75);
		float width_here = crack_width * (1.0 + molten * MOLTEN_CRACK_WIDENING + ground_heat * 0.9);
		float crack = (1.0 - smoothstep(width_here, width_here * 2.2, fissures.gap)) * cracks * bare;
		float pulse = 0.82 + 0.18 * sin(TIME * 1.1 + fissures.plate_seed * 6.28);
		float warmth = exp(-fissures.gap / width_here * 0.9) * crack_heat_spread * cracks * bare;
		float lit = 1.0;
		if (crack_lit_reach < 1.0) {
			float veins = paint_noise(surface / 34.0 + 50.0) * 0.7 + paint_noise(surface / 11.0 + 8.0) * 0.3;
			float unlit_below = 1.0 - max(crack_lit_reach, lava_lit_reach);
			lit = max(smoothstep(unlit_below - 0.1, unlit_below + 0.1, veins), max(molten, ground_heat));
		}
		ground = mix(ground, mix(ground * 0.3, crack_color, lit), crack);
		float banked = lava_on > 0.0 && lava_level_at(world_position.x) > -99.0 ? mix(0.4, 0.8, ground_heat) : 1.0;
		glow += crack_glow * (crack + warmth * (0.3 + ground_heat * 0.35) + molten * 0.05 * bare) * pulse * lit * banked;
		glow += crack_glow * ground_heat * ground_heat * 0.04 * (1.0 + lava_surge);
	}
	if (plate_seams > 0.0) {
		glow += crack_glow * plate_seams * iron_plate_seam_glow;
	}
	if (crack_wave.z > 0.0) {
		float behind_front = world_position.x - crack_wave.x;
		glow *= 1.0 + (behind_front > 0.0 ? crack_wave.z * exp(-behind_front / crack_wave.y) : 0.0);
	}
	if (dark_from_west.x > -900000.0) {
		float in_the_dark = 1.0 - step(dark_from_west.x, world_position.x);
		glow *= mix(1.0, dark_from_west.y, in_the_dark);
		ground *= mix(1.0, dark_from_west.z, in_the_dark);
	}
	if (open_lava > 0.0) {
		// Open lava: solid, bright, slowly flowing, with dark rafts of crust
		// drifting on it and a white-hot line where it meets the shore.
		vec2 drift = vec2(TIME * 0.35, TIME * 0.22);
		float swell = paint_noise((surface + drift) * 0.06);
		float eddy = paint_noise((surface - drift * 1.7) * 0.21 + 9.0);
		// Bright threads where the crust has parted, winding as it flows.
		float parted = 1.0 - abs(2.0 * paint_noise((surface + drift + vec2(eddy, swell) * 5.0) * vec2(0.13, 0.19) + 21.0) - 1.0);
		parted = smoothstep(0.8, 0.99, parted);
		float rafts = smoothstep(0.5, 0.74, paint_noise((surface + drift * 0.6) * 0.11 + 40.0) * 0.72 + eddy * 0.2 + fine.bristles * 0.1 + broad.value_shift * 0.16);
		rafts *= smoothstep(0.12, 0.7, -lava_depth);
		float shore = 1.0 - smoothstep(0.0, 0.16, -lava_depth);
		vec3 molten_rock = lava_glow * (0.55 + 0.5 * swell + 0.35 * eddy + broad.value_shift * 0.35) * (1.0 + 0.6 * lava_surge);
		molten_rock = mix(molten_rock, lava_glow * 0.2, rafts * 0.85);
		molten_rock = mix(molten_rock, lava_rim * 0.8, parted * 0.75);
		molten_rock = mix(molten_rock, lava_rim, shore * 0.8);
		ground = mix(ground, lava_raft * rafts, open_lava);
		glow = mix(glow, molten_rock, open_lava);
	}
	if (fleck_density > 0.0) {
		glow += fleck_glow * fleck_at(surface);
	}

	painted = ground;
	shadow_edge_offset = (broad.value_shift + fine.value_shift) * ragged_shadow_edge;
	canopy_shade = canopy_dapple > 0.0 ? canopy_shade_at(surface) : 0.0;
	ALBEDO = vec3(1.0);
	EMISSION = glow;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float on_shadow_edge = 1.0 - abs(ATTENUATION * 2.0 - 1.0);
		float sunlit = smoothstep(0.1, 0.9, ATTENUATION + shadow_edge_offset * on_shadow_edge);
		sunlit *= 1.0 - canopy_shade * canopy_shadow_strength;
		vec3 in_daylight = painted * daylight;
		float pigment_depth = clamp(luma(painted) / PALEST_FULLY_PIGMENTED_LUMA, 0.0, 1.0) * (0.9 + luma(painted) * 0.2);
		vec3 pigmented = mix(in_daylight, shadow_pigment * pigment_depth, shadow_pigment_strength);
		vec3 pigment_hue = shadow_pigment / max(luma(shadow_pigment), 0.001);
		vec3 deepened = in_daylight * HUE_KEEPING_SHADOW_DEPTH * mix(vec3(1.0), pigment_hue, 0.5);
		vec3 shaded = mix(pigmented, deepened, shadow_keeps_hue);
		DIFFUSE_LIGHT += mix(shaded, in_daylight, sunlit);
	} else {
		DIFFUSE_LIGHT += painted * lamp_light_catch * ATTENUATION * LIGHT_COLOR / PI_FOR_LAMBERT;
	}
}
