class_name WorldLook
extends Node

signal biome_dressed(biome_id: String)
signal sun_shadows_changed

const GROUND_SHADER := "res://shaders/look/ground_painted.gdshader"
const SCENERY_SHADER := "res://shaders/look/scenery_painted.gdshader"
const SCENERY_OUTLINE_SHADER := "res://shaders/look/scenery_outline.gdshader"
const MOVER_OUTLINE_SHADER := "res://shaders/look/mover_outline.gdshader"
const UNLIT_TINT_GLOBAL := &"look_unlit_tint"
const DUST_TINT_GLOBAL := &"look_dust_tint"
const NEVER_CULLED_MARGIN := 16384.0
const MOVER_TOON_EDGE_SOFTNESS := 0.3
const CRISP_SHADOW_BLUR := 0.35
# Match Light3D's single-precision storage at the 0.001 boundary.
const SHADOW_CUTOFF := Vector2(0.001, 0.0).x
const SUN_DISTANCE := 60.0
const MIDNIGHT_SECONDS := 1800.0
const BIOME_CROSS_FADE_SECONDS := 2.5
const STARTING_BIOME := "desert"
const NO_STREET_GRID := Vector2(100000.0, 100000.0)

const DESERT_GROUND := {
	"low_ground": Color(0.89, 0.55, 0.5),
	"mid_ground": Color(0.97, 0.74, 0.44),
	"high_ground": Color(1.0, 0.9, 0.66),
	"broad_stroke_contrast": 0.055,
	"fine_stroke_contrast": 0.03,
	"hue_wander": 0.025,
	"ground_saturation": 0.84,
	"ground_lift": 0.02,
	"ground_ink_color": Color(0.32, 0.21, 0.15),
	"slab_ink_strength": 0.36,
	"contour_ink_strength": 0.16,
	"pencil_mark_strength": 0.16,
	"path_meander": 1.0,
	"grass_cover": 0.0,
	"grass_light": Color(0.93, 0.8, 0.42),
	"grass_dark": Color(0.66, 0.6, 0.3),
	"grass_patch_metres": 14.0,
	"grass_blade_contrast": 0.85,
	"canopy_dapple": 0.0,
	"shadow_keeps_hue": 0.0,
	"paving": 0.0,
	"block_metres": NO_STREET_GRID,
	"cross_streets": 0.0,
	"road_half_width_metres": 8.4,
	"road_wander_metres": 0.0,
	"road_edge_wear": 0.6,
	"lane_metres": 3.6,
	"asphalt": Color(0.2, 0.2, 0.23),
	"lane_paint": Color(0.92, 0.9, 0.82),
	"centre_paint": Color(0.95, 0.74, 0.2),
	"verge_metres": 2.0,
	"verge_color": Color(0.55, 0.5, 0.42),
	"verge_slab_metres": 0.0,
	"crosswalks": 0.0,
	"lots_paved": 0.0,
	"lot_color": Color(0.48, 0.48, 0.5),
	"cracks": 0.0,
	"crack_cell_metres": 8.0,
	"crack_width": 0.05,
	"crack_color": Color(0.07, 0.06, 0.08),
	"crack_glow": Vector3.ZERO,
	"crack_heat_spread": 0.0,
	"crack_lit_reach": 1.0,
	"molten_level": 0.0,
	"fleck_density": 0.0,
	"fleck_glow": Vector3.ZERO,
	"path_dirt": Color(0.72, 0.47, 0.36),
	"path_dirt_cover": 0.6,
	"path_seals_cracks": 1.0,
}
const DESERT_SCENERY := {
	"ink_color": Color(0.24, 0.16, 0.12),
	"outline_ink": Color(0.24, 0.16, 0.12, 0.72),
	"seam_strength": 0.42,
	"strata_density": 0.85,
	"crack_density": 0.42,
	"grain_density": 0.22,
	"crease_strength": 0.36,
	"saturation": 0.84,
	"matte_lift": 0.022,
}
const GROUND_LAYERS_THAT_DISSOLVE: Array[String] = ["grass_cover", "paving", "cracks", "fleck_density", "canopy_dapple"]
const GROUND_LAYOUT_THAT_SNAPS: Array[String] = [
	"grass_patch_metres",
	"block_metres",
	"cross_streets",
	"road_half_width_metres",
	"road_wander_metres",
	"lane_metres",
	"verge_metres",
	"verge_slab_metres",
	"crosswalks",
	"crack_cell_metres",
]

const BIOMES: Array[Dictionary] = [
	{
		"id": "desert",
		"title": "Desert",
		"ground": {},
		"scenery": {},
		"light": {"haze_tint": Color(1.0, 1.0, 1.0), "dust_tint": Color(1.0, 1.0, 1.0)},
	},
	{
		"id": "plains",
		"title": "Plains",
		"ground": {
			"low_ground": Color(0.42, 0.58, 0.30),
			"mid_ground": Color(0.56, 0.73, 0.38),
			"high_ground": Color(0.74, 0.85, 0.49),
			"broad_stroke_contrast": 0.045,
			"fine_stroke_contrast": 0.025,
			"hue_wander": 0.02,
			"ground_ink_color": Color(0.24, 0.33, 0.18),
			"contour_ink_strength": 0.16,
			"pencil_mark_strength": 0.28,
			"path_meander": 1.05,
			"grass_cover": 0.0,
			"grass_light": Color(0.72, 0.84, 0.45),
			"grass_dark": Color(0.42, 0.58, 0.28),
			"grass_patch_metres": 18.0,
			"grass_blade_contrast": 0.25,
			"shadow_keeps_hue": 0.35,
			"cracks": 0.0,
			"path_dirt": Color(0.58, 0.43, 0.30),
		},
		"scenery": {
			"ink_color": Color(0.25, 0.18, 0.13),
			"outline_ink": Color(0.25, 0.18, 0.13, 0.72),
			"strata_density": 0.75,
			"crack_density": 0.36,
			"grain_density": 0.34,
		},
		"light": {"haze_tint": Color(0.97, 1.0, 0.98), "dust_tint": Color(0.95, 0.92, 0.82)},
	},
	{
		"id": "rainforest",
		"title": "Rainforest",
		"ground": {
			"low_ground": Color(0.24, 0.42, 0.22),
			"mid_ground": Color(0.32, 0.52, 0.25),
			"high_ground": Color(0.44, 0.63, 0.30),
			"broad_stroke_contrast": 0.045,
			"fine_stroke_contrast": 0.025,
			"hue_wander": 0.02,
			"ground_saturation": 0.80,
			"ground_ink_color": Color(0.16, 0.25, 0.15),
			"contour_ink_strength": 0.16,
			"pencil_mark_strength": 0.28,
			"path_meander": 1.0,
			"grass_cover": 0.0,
			"grass_light": Color(0.42, 0.62, 0.24),
			"grass_dark": Color(0.14, 0.36, 0.18),
			"grass_patch_metres": 9.0,
			"grass_blade_contrast": 0.20,
			"canopy_dapple": 0.22,
			"shadow_keeps_hue": 0.75,
			"path_dirt": Color(0.38, 0.27, 0.18),
			"path_dirt_cover": 0.82,
		},
		"scenery": {
			"ink_color": Color(0.13, 0.20, 0.14),
			"outline_ink": Color(0.13, 0.20, 0.14, 0.72),
			"seam_strength": 0.40,
			"strata_density": 0.32,
			"crack_density": 0.38,
			"grain_density": 0.38,
			"crease_strength": 0.34,
		},
		"light": {"haze_tint": Color(0.72, 0.95, 0.8), "dust_tint": Color(0.5, 0.47, 0.36)},
	},
	{
		"id": "highway",
		"title": "Highway",
		"ground": {
			"low_ground": Color(0.46, 0.48, 0.31),
			"mid_ground": Color(0.58, 0.61, 0.38),
			"high_ground": Color(0.72, 0.72, 0.48),
			"broad_stroke_contrast": 0.045,
			"fine_stroke_contrast": 0.025,
			"hue_wander": 0.02,
			"ground_ink_color": Color(0.28, 0.26, 0.21),
			"contour_ink_strength": 0.16,
			"pencil_mark_strength": 0.28,
			"path_meander": 0.0,
			"grass_cover": 0.0,
			"grass_light": Color(0.66, 0.7, 0.34),
			"grass_dark": Color(0.33, 0.42, 0.22),
			"grass_patch_metres": 12.0,
			"grass_blade_contrast": 0.20,
			"shadow_keeps_hue": 0.4,
			"road_edge_wear": 0.7,
			"verge_metres": 2.4,
			"verge_color": Color(0.56, 0.52, 0.45),
		},
		"scenery": {
			"ink_color": Color(0.20, 0.18, 0.16),
			"outline_ink": Color(0.20, 0.18, 0.16, 0.74),
			"seam_strength": 0.44,
			"strata_density": 0.95,
			"crack_density": 0.46,
			"grain_density": 0.18,
			"crease_strength": 0.40,
		},
		"light": {"haze_tint": Color(0.85, 0.95, 0.92), "dust_tint": Color(0.72, 0.7, 0.64)},
	},
	{
		"id": "suburban",
		"title": "Suburban",
		"ground": {
			"low_ground": Color(0.5, 0.43, 0.3),
			"mid_ground": Color(0.52, 0.6, 0.33),
			"high_ground": Color(0.66, 0.72, 0.42),
			"ground_saturation": 0.82,
			"ground_ink_color": Color(0.29, 0.25, 0.23),
			"slab_ink_strength": 0.36,
			"contour_ink_strength": 0.08,
			"pencil_mark_strength": 0.08,
			"path_meander": 0.0,
			"grass_cover": 0.72,
			"grass_light": Color(0.52, 0.64, 0.34),
			"grass_dark": Color(0.36, 0.49, 0.27),
			"grass_patch_metres": 10.0,
			"grass_blade_contrast": 0.42,
			"shadow_keeps_hue": 0.5,
			"paving": 1.0,
			"block_metres": Vector2(112.0, 84.0),
			"cross_streets": 1.0,
			"road_half_width_metres": 4.6,
			"road_edge_wear": 0.25,
			"asphalt": Color(0.24, 0.24, 0.27),
			"verge_metres": 2.2,
			"verge_color": Color(0.72, 0.7, 0.66),
			"verge_slab_metres": 2.0,
		},
		"scenery": {
			"ink_color": Color(0.21, 0.18, 0.16),
			"outline_ink": Color(0.21, 0.18, 0.16, 0.75),
			"seam_strength": 0.46,
			"strata_density": 1.35,
			"crack_density": 0.34,
			"grain_density": 0.18,
			"crease_strength": 0.42,
		},
		"light": {"haze_tint": Color(0.9, 0.95, 1.0), "dust_tint": Color(0.74, 0.72, 0.66)},
	},
	{
		"id": "urban",
		"title": "Urban",
		"ground": {
			"low_ground": Color(0.4, 0.39, 0.4),
			"mid_ground": Color(0.5, 0.49, 0.5),
			"high_ground": Color(0.6, 0.59, 0.58),
			"hue_wander": 0.015,
			"ground_saturation": 0.84,
			"ground_ink_color": Color(0.24, 0.24, 0.28),
			"slab_ink_strength": 0.38,
			"contour_ink_strength": 0.04,
			"pencil_mark_strength": 0.04,
			"path_meander": 0.0,
			"paving": 1.0,
			"block_metres": Vector2(128.0, 96.0),
			"cross_streets": 1.0,
			"road_half_width_metres": 10.0,
			"road_edge_wear": 0.12,
			"asphalt": Color(0.4, 0.4, 0.43),
			"lane_paint": Color(0.8, 0.8, 0.76),
			"centre_paint": Color(0.82, 0.66, 0.24),
			"verge_metres": 5.0,
			"verge_color": Color(0.68, 0.67, 0.65),
			"verge_slab_metres": 1.6,
			"crosswalks": 1.0,
			"lots_paved": 1.0,
			"lot_color": Color(0.6, 0.58, 0.55),
			"shadow_keeps_hue": 0.2,
			"cracks": 0.3,
			"crack_cell_metres": 9.0,
			"crack_width": 0.016,
			"crack_color": Color(0.16, 0.16, 0.18),
			"path_dirt": Color(0.86, 0.7, 0.45),
		},
		"scenery": {
			"ink_color": Color(0.17, 0.18, 0.21),
			"outline_ink": Color(0.17, 0.18, 0.21, 0.76),
			"seam_strength": 0.46,
			"strata_density": 1.15,
			"crack_density": 0.46,
			"grain_density": 0.12,
			"crease_strength": 0.44,
		},
		"light": {"haze_tint": Color(0.78, 0.82, 0.9), "dust_tint": Color(0.74, 0.72, 0.7)},
	},
	{
		"id": "subterranean",
		"title": "Subterranean",
		"ground": {
			"low_ground": Color(0.21, 0.20, 0.24),
			"mid_ground": Color(0.32, 0.30, 0.33),
			"high_ground": Color(0.46, 0.43, 0.44),
			"broad_stroke_contrast": 0.045,
			"fine_stroke_contrast": 0.025,
			"hue_wander": 0.015,
			"ground_saturation": 0.86,
			"ground_lift": 0.0,
			"ground_ink_color": Color(0.11, 0.12, 0.18),
			"contour_ink_strength": 0.20,
			"pencil_mark_strength": 0.34,
			"path_meander": 0.0,
			"cracks": 0.0,
			"fleck_density": 0.045,
			"fleck_glow": Vector3(0.5, 1.6, 1.5),
			"path_dirt": Color(0.48, 0.42, 0.36),
		},
		"scenery": {
			"ink_color": Color(0.10, 0.11, 0.16),
			"outline_ink": Color(0.10, 0.11, 0.16, 0.66),
			"seam_strength": 0.44,
			"strata_density": 0.90,
			"crack_density": 0.52,
			"grain_density": 0.16,
			"crease_strength": 0.40,
			"saturation": 0.88,
			"matte_lift": 0.0,
		},
		"light": {
			"dust_tint": Color(0.5, 0.48, 0.5),
			"midnight_dim": 0.25,
			"cave": {
				"sun_color": Color(0.72, 0.8, 1.0),
				"sun_energy": 0.55,
				"sun_elevation_deg": 70.0,
				"shadow_opacity": 0.6,
				"ambient_color": Color(0.5, 0.55, 0.8),
				"ambient_energy": 0.75,
				"haze": Color(0.035, 0.035, 0.06),
				"ground_light": Color(0.42, 0.44, 0.56),
				"shadow_pigment": Color(0.04, 0.04, 0.12),
				"scenery_shadow_fill": Color(0.01, 0.012, 0.04),
				"unlit_tint": Color(0.55, 0.58, 0.75),
				"glow": 0.8,
			},
		},
	},
	{
		"id": "magma",
		"title": "Magma",
		"ground": {
			"low_ground": Color(0.13, 0.11, 0.115),
			"mid_ground": Color(0.21, 0.185, 0.185),
			"high_ground": Color(0.34, 0.3, 0.29),
			"broad_stroke_contrast": 0.07,
			"ground_saturation": 0.90,
			"ground_lift": 0.0,
			"ground_ink_color": Color(0.19, 0.11, 0.10),
			"contour_ink_strength": 0.10,
			"path_meander": 0.0,
			"cracks": 1.0,
			"crack_cell_metres": 9.0,
			"crack_width": 0.04,
			"crack_color": Color(0.95, 0.38, 0.08),
			"crack_glow": Vector3(1.7, 0.42, 0.05),
			"crack_heat_spread": 0.7,
			"crack_lit_reach": 0.3,
			"fleck_density": 0.012,
			"fleck_glow": Vector3(2.0, 0.8, 0.2),
			"path_dirt": Color(0.56, 0.62, 0.66),
			"path_dirt_cover": 0.92,
		},
		"scenery": {
			"ink_color": Color(0.13, 0.08, 0.08),
			"outline_ink": Color(0.13, 0.08, 0.08, 0.64),
			"seam_strength": 0.44,
			"strata_density": 0.75,
			"crack_density": 0.55,
			"grain_density": 0.12,
			"crease_strength": 0.42,
			"saturation": 0.90,
			"matte_lift": 0.0,
		},
		"light": {
			"dust_tint": Color(0.4, 0.3, 0.28),
			"midnight_dim": 0.3,
			"cave": {
				"sun_color": Color(1.0, 0.7, 0.5),
				"sun_energy": 0.6,
				"sun_elevation_deg": 66.0,
				"shadow_opacity": 0.65,
				"ambient_color": Color(0.95, 0.5, 0.36),
				"ambient_energy": 0.7,
				"haze": Color(0.09, 0.025, 0.015),
				"ground_light": Color(0.85, 0.62, 0.5),
				"shadow_pigment": Color(0.1, 0.02, 0.05),
				"scenery_shadow_fill": Color(0.05, 0.01, 0.0),
				"unlit_tint": Color(0.85, 0.6, 0.5),
				"glow": 0.7,
			},
		},
	},
	{
		"id": "hell",
		"title": "Hell",
		"ground": {
			"low_ground": Color(0.20, 0.05, 0.06),
			"mid_ground": Color(0.35, 0.09, 0.09),
			"high_ground": Color(0.52, 0.19, 0.14),
			"broad_stroke_contrast": 0.045,
			"fine_stroke_contrast": 0.025,
			"hue_wander": 0.015,
			"ground_saturation": 0.86,
			"ground_lift": 0.0,
			"ground_ink_color": Color(0.13, 0.03, 0.05),
			"contour_ink_strength": 0.20,
			"pencil_mark_strength": 0.34,
			"path_meander": 0.0,
			"grass_cover": 0.0,
			"grass_light": Color(0.52, 0.4, 0.4),
			"grass_dark": Color(0.3, 0.17, 0.19),
			"grass_patch_metres": 16.0,
			"grass_blade_contrast": 0.12,
			"cracks": 0.0,
			"crack_color": Color(0.6, 0.02, 0.05),
			"crack_glow": Vector3(1.15, 0.05, 0.04),
			"molten_level": 0.0, # its lava is in the sump pools, which are real: Lava.set_pool
			"fleck_density": 0.035,
			"fleck_glow": Vector3(2.4, 1.0, 0.25),
			"path_dirt": Color(0.085, 0.07, 0.085), # poured slag
			"path_dirt_cover": 0.94,
		},
		"scenery": {
			"ink_color": Color(0.14, 0.05, 0.07),
			"outline_ink": Color(0.14, 0.05, 0.07, 0.66),
			"seam_strength": 0.44,
			"strata_density": 0.85,
			"crack_density": 0.54,
			"grain_density": 0.18,
			"crease_strength": 0.42,
			"saturation": 0.88,
			"matte_lift": 0.0,
		},
		"light": {
			"dust_tint": Color(0.55, 0.3, 0.28),
			"midnight_dim": 0.3,
			"cave": {
				"sun_color": Color(1.0, 0.6, 0.5),
				"sun_energy": 0.6,
				"sun_elevation_deg": 66.0,
				"shadow_opacity": 0.65,
				"ambient_color": Color(0.9, 0.36, 0.4),
				"ambient_energy": 0.7,
				"haze": Color(0.06, 0.0, 0.012),
				"ground_light": Color(0.9, 0.6, 0.56),
				"shadow_pigment": Color(0.07, 0.0, 0.07),
				"scenery_shadow_fill": Color(0.05, 0.0, 0.02),
				"unlit_tint": Color(0.85, 0.5, 0.5),
				"glow": 0.7,
			},
		},
	},
]

const MOODS_BY_RUN_SECONDS: Array[Dictionary] = [
	{
		"name": "day",
		"at": 0.0,
		"sun_color": Color(1.0, 0.88, 0.7),
		"sun_energy": 1.0,
		"sun_elevation_deg": 47.0,
		"shadow_opacity": 1.0,
		"ambient_color": Color(0.8, 0.78, 1.0),
		"ambient_energy": 0.62,
		"haze": Color("#f3c9a0"),
		"ground_light": Color(1.0, 1.0, 1.0),
		"shadow_pigment": Color(0.33, 0.27, 0.62),
		"scenery_shadow_fill": Color(0.07, 0.05, 0.2),
		"unlit_tint": Color(1.0, 1.0, 1.0),
		"glow": 0.35,
		"lamps_on": 0.0,
		"night": 0.0,
	},
	{
		"name": "late day",
		"at": 540.0,
		"sun_color": Color(1.0, 0.88, 0.7),
		"sun_energy": 1.0,
		"sun_elevation_deg": 47.0,
		"shadow_opacity": 1.0,
		"ambient_color": Color(0.8, 0.78, 1.0),
		"ambient_energy": 0.62,
		"haze": Color("#f3c9a0"),
		"ground_light": Color(1.0, 1.0, 1.0),
		"shadow_pigment": Color(0.33, 0.27, 0.62),
		"scenery_shadow_fill": Color(0.07, 0.05, 0.2),
		"unlit_tint": Color(1.0, 1.0, 1.0),
		"glow": 0.35,
		"lamps_on": 0.0,
		"night": 0.0,
	},
	{
		"name": "golden hour",
		"at": 720.0,
		"sun_color": Color(1.0, 0.66, 0.4),
		"sun_energy": 1.15,
		"sun_elevation_deg": 19.0,
		"shadow_opacity": 1.0,
		"ambient_color": Color(0.86, 0.66, 0.82),
		"ambient_energy": 0.6,
		"haze": Color(0.98, 0.68, 0.52),
		"ground_light": Color(1.0, 0.72, 0.5),
		"shadow_pigment": Color(0.42, 0.2, 0.5),
		"scenery_shadow_fill": Color(0.12, 0.04, 0.2),
		"unlit_tint": Color(1.0, 0.84, 0.72),
		"glow": 0.45,
		"lamps_on": 0.0,
		"night": 0.1,
	},
	{
		"name": "twilight",
		"at": 840.0,
		"sun_color": Color(0.85, 0.55, 0.68),
		"sun_energy": 0.5,
		"sun_elevation_deg": 9.0,
		"shadow_opacity": 0.0,
		"ambient_color": Color(0.66, 0.6, 0.95),
		"ambient_energy": 0.8,
		"haze": Color(0.6, 0.5, 0.74),
		"ground_light": Color(0.46, 0.4, 0.66),
		"shadow_pigment": Color(0.3, 0.2, 0.52),
		"scenery_shadow_fill": Color(0.08, 0.05, 0.2),
		"unlit_tint": Color(0.74, 0.66, 0.9),
		"glow": 0.55,
		"lamps_on": 0.7,
		"night": 0.35,
	},
	{
		"name": "dusk",
		"at": 1020.0,
		"sun_color": Color(0.58, 0.7, 1.0),
		"sun_energy": 0.6,
		"sun_elevation_deg": 56.0,
		"shadow_opacity": 0.55,
		"ambient_color": Color(0.44, 0.54, 0.96),
		"ambient_energy": 0.85,
		"haze": Color(0.34, 0.42, 0.72),
		"ground_light": Color(0.15, 0.27, 0.68),
		"shadow_pigment": Color(0.13, 0.16, 0.44),
		"scenery_shadow_fill": Color(0.02, 0.04, 0.16),
		"unlit_tint": Color(0.5, 0.58, 0.92),
		"glow": 0.7,
		"lamps_on": 1.0,
		"night": 0.55,
	},
	{
		"name": "late dusk",
		"at": 1620.0,
		"sun_color": Color(0.5, 0.62, 1.0),
		"sun_energy": 0.5,
		"sun_elevation_deg": 58.0,
		"shadow_opacity": 0.5,
		"ambient_color": Color(0.36, 0.46, 0.92),
		"ambient_energy": 0.78,
		"haze": Color(0.22, 0.29, 0.58),
		"ground_light": Color(0.09, 0.17, 0.5),
		"shadow_pigment": Color(0.09, 0.11, 0.34),
		"scenery_shadow_fill": Color(0.015, 0.03, 0.13),
		"unlit_tint": Color(0.42, 0.5, 0.84),
		"glow": 0.75,
		"lamps_on": 1.0,
		"night": 0.7,
	},
	{
		"name": "midnight",
		"at": MIDNIGHT_SECONDS,
		"sun_color": Color(0.4, 0.5, 0.95),
		"sun_energy": 0.22,
		"sun_elevation_deg": 62.0,
		"shadow_opacity": 0.4,
		"ambient_color": Color(0.2, 0.25, 0.6),
		"ambient_energy": 0.5,
		"haze": Color(0.025, 0.03, 0.09),
		"ground_light": Color(0.022, 0.03, 0.085),
		"shadow_pigment": Color(0.02, 0.025, 0.09),
		"scenery_shadow_fill": Color(0.0, 0.005, 0.03),
		"unlit_tint": Color(0.2, 0.24, 0.46),
		"glow": 0.95,
		"lamps_on": 1.0,
		"night": 1.0,
	},
]

static var _paint_luts: Array[ImageTexture] = []

var ground_material: ShaderMaterial
var scenery_material: ShaderMaterial
var scenery_outline_material: ShaderMaterial
var mover_material: StandardMaterial3D
var _scenery_outline_ink := Color(0.24, 0.16, 0.12, 0.72)
var _last_night := 0.0
var lamps_on := 0.0
var biome_id := STARTING_BIOME

var _sun: DirectionalLight3D
var _environment: Environment
var _sun_heading := Vector2.RIGHT
var _shown_run_seconds := 0.0
var _biome_from: Dictionary = BIOMES[0]
var _biome_to: Dictionary = BIOMES[0]
var _biome_fade := 1.0
var _biome_fade_seconds := BIOME_CROSS_FADE_SECONDS
var _dressed_biome_id := STARTING_BIOME
var _fade_runs := false # true while show_biome()'s cross-fade plays out in time
var _debug_dressed := false # show_biome() has had the world's props re-dressed
var _followed := {} # the blend follow() last showed
var _light_is_stale := true
var _ground_is_stale := true
var _relight := {}
var _relight_weight := 0.0


static func mood_at(run_seconds: float) -> Dictionary:
	var moods := MOODS_BY_RUN_SECONDS
	var later := 1
	while later < moods.size() - 1 and float(moods[later]["at"]) < run_seconds:
		later += 1
	var from := moods[later - 1]
	var to := moods[later]
	var span := float(to["at"]) - float(from["at"])
	return _between(from, to, clampf((run_seconds - float(from["at"])) / span, 0.0, 1.0))


static func biome_named(id: String) -> Dictionary:
	for biome in BIOMES:
		if biome["id"] == id:
			return biome
	return BIOMES[0]


# The light of a biome at a run time, for a scene that is not the game world
# (an outpost garage): the keys of MOODS_BY_RUN_SECONDS, plus "dust_tint".
static func biome_mood(id: String, run_seconds: float) -> Dictionary:
	return _mood_in_biome(biome_named(id), mood_at(run_seconds))


# Every parameter of the ground shader for a biome.
static func biome_ground(id: String) -> Dictionary:
	var ground: Dictionary = biome_named(id)["ground"]
	return _ground_between(ground, ground, 1.0)


static func _between(from: Dictionary, to: Dictionary, progress: float) -> Dictionary:
	var mixed := {}
	for key: String in from:
		if from[key] is String:
			mixed[key] = to[key] if progress > 0.5 else from[key]
		else:
			mixed[key] = lerp(from[key], to[key], progress)
	return mixed


# Underground the clock is the biome's to show (Biome.show_clock), and its
# lamps need not fail in a straight line. set_cave_light() says what share of
# the biome's "cave" light is showing, in place of the line from 1 to its
# midnight_dim, and a short-lived multiplier on top of either: a blackout, a
# flicker in a quake. A share under 0 goes back to the line. Call it every
# frame from show_clock(), and clear_cave_light() from the biome's exit().
static var _cave_share := -1.0
static var _cave_flicker := 1.0


func set_cave_light(share: float, flicker: float = 1.0) -> void:
	share = -1.0 if share < 0.0 else snappedf(share, 0.01)
	flicker = snappedf(flicker, 0.02)
	if is_equal_approx(share, _cave_share) and is_equal_approx(flicker, _cave_flicker):
		return
	_cave_share = share
	_cave_flicker = flicker
	_light_is_stale = true
	_repaint()


func clear_cave_light() -> void:
	set_cave_light(-1.0, 1.0)


static func _mood_in_biome(biome: Dictionary, sky_mood: Dictionary) -> Dictionary:
	var light: Dictionary = biome["light"]
	var mood := sky_mood.duplicate()
	mood["dust_tint"] = light["dust_tint"]
	if not light.has("cave"):
		mood["haze"] = sky_mood["haze"] * light["haze_tint"]
		return mood
	var cave: Dictionary = light["cave"]
	var dim: float = lerpf(1.0, light["midnight_dim"], sky_mood["night"]) if _cave_share < 0.0 else _cave_share
	dim *= _cave_flicker
	for key: String in cave:
		mood[key] = cave[key]
	mood["sun_energy"] = cave["sun_energy"] * dim
	mood["ground_light"] = cave["ground_light"] * dim
	mood["haze"] = cave["haze"] * dim
	mood["shadow_pigment"] = cave["shadow_pigment"] * dim
	mood["ambient_energy"] = cave["ambient_energy"] * lerpf(1.0, dim, 0.6)
	mood["unlit_tint"] = cave["unlit_tint"] * lerpf(1.0, dim, 0.7)
	mood["lamps_on"] = 1.0
	return mood


static func _ground_between(from: Dictionary, to: Dictionary, progress: float) -> Dictionary:
	var past_halfway := progress >= 0.5
	var ground := {}
	for param: String in DESERT_GROUND:
		var before: Variant = from.get(param, DESERT_GROUND[param])
		var after: Variant = to.get(param, DESERT_GROUND[param])
		if GROUND_LAYOUT_THAT_SNAPS.has(param):
			ground[param] = after if past_halfway else before
		elif GROUND_LAYERS_THAT_DISSOLVE.has(param):
			ground[param] = after * (progress * 2.0 - 1.0) if past_halfway else before * (1.0 - progress * 2.0)
		else:
			ground[param] = lerp(before, after, progress)
	return ground


static func _scenery_between(from: Dictionary, to: Dictionary, progress: float) -> Dictionary:
	var scenery := {}
	for param: String in DESERT_SCENERY:
		var before: Variant = from.get(param, DESERT_SCENERY[param])
		var after: Variant = to.get(param, DESERT_SCENERY[param])
		scenery[param] = lerp(before, after, progress)
	return scenery


# Older native builds need the same periodic fields. Cache the lattice values
# and wrap the corners before interpolation so even the warp tiles cleanly.
class PaintNoise:
	var width: int
	var height: int
	var values := PackedFloat32Array()

	func _init(w: int, h: int, seed: float = 0.0) -> void:
		width = w
		height = h
		values.resize(w * h)
		for y in h:
			for x in w:
				var a := fposmod((x + seed) * 0.1031, 1.0)
				var b := fposmod((y + seed) * 0.1031, 1.0)
				var d := a * (b + 33.33) + b * (a + 33.33) + a * (a + 33.33)
				values[y * w + x] = fposmod((a + b + 2.0 * d) * (a + d), 1.0)

	func at(x: float, y: float) -> float:
		var ix := floori(x)
		var iy := floori(y)
		var fx := smoothstep(0.0, 1.0, x - ix)
		var fy := smoothstep(0.0, 1.0, y - iy)
		var x0 := posmod(ix, width)
		var x1 := (x0 + 1) % width
		var y0 := posmod(iy, height) * width
		var y1 := posmod(iy + 1, height) * width
		return lerpf(lerpf(values[y0 + x0], values[y0 + x1], fx),
				lerpf(values[y1 + x0], values[y1 + x1], fx), fy)


static func _noise_image(size: int) -> Image:
	var base := PaintNoise.new(32, 32)
	var shifted := PaintNoise.new(32, 32, 71.0)
	var image := Image.create_empty(size, size, false, Image.FORMAT_RG8)
	for y in size:
		var v := (y + 0.5) * 32.0 / size
		for x in size:
			var u := (x + 0.5) * 32.0 / size
			image.set_pixel(x, y, Color(base.at(u, v), shifted.at(u, v), 0.0))
	return image


static func _brush_image(size: int) -> Image:
	var warp := PaintNoise.new(14, 11)
	var stagger := PaintNoise.new(32, 1)
	var ends := PaintNoise.new(160, 32)
	var value := PaintNoise.new(16, 32)
	var hue := PaintNoise.new(16, 32, 71.0)
	var bristles := PaintNoise.new(24, 288)
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		var v := (y + 0.5) / size
		for x in size:
			var u := (x + 0.5) / size
			var py := v * 32.0 + (warp.at(u * 14.0, v * 11.0) - 0.5) * 1.6
			var row := posmod(floori(py), 32)
			var px := u * 16.0 + stagger.values[row] * 7.0 + (ends.at(py * 5.0, row) - 0.5) * 0.45
			var id := row * 16 + posmod(floori(px), 16)
			image.set_pixel(x, y, Color(value.values[id], hue.values[id],
					bristles.at(px * 1.5, py * 9.0), value.at(u * 16.0, v * 32.0)))
	return image


static func _fissure_image(size: int) -> Image:
	var warp_x := PaintNoise.new(14, 14, 3.0)
	var warp_y := PaintNoise.new(14, 14, 11.0)
	var seeds := PaintNoise.new(8, 8, 113.0)
	var sites := PackedVector2Array()
	for y in 8:
		for x in 8:
			var p := Vector3(x * 0.1031, y * 0.1030, x * 0.0973)
			p += Vector3.ONE * p.dot(Vector3(p.y, p.z, p.x) + Vector3.ONE * 33.33)
			var site := Vector2((p.x + p.y) * p.z, (p.x + p.z) * p.y).posmod(1.0)
			sites.append(Vector2(0.2, 0.2) + site * 0.6)
	var image := Image.create_empty(size, size, false, Image.FORMAT_RG8)
	for y in size:
		var v := (y + 0.5) / size
		for x in size:
			var u := (x + 0.5) / size
			var warp := Vector2(warp_x.at(u * 14.0, v * 14.0), warp_y.at(u * 14.0, v * 14.0))
			var p := Vector2(u, v) * 8.0 + (warp - Vector2(0.5, 0.5)) * 0.55
			var cell := Vector2i(p.floor())
			var nearest := 8.0
			var second := 8.0
			var plate := 0
			for cy in range(cell.y - 1, cell.y + 2):
				for cx in range(cell.x - 1, cell.x + 2):
					var id := posmod(cy, 8) * 8 + posmod(cx, 8)
					var d := p.distance_squared_to(Vector2(cx, cy) + sites[id])
					if d < nearest:
						second = nearest
						nearest = d
						plate = id
					elif d < second:
						second = d
			var gap := clampf(sqrt(second) - sqrt(nearest), 0.0, 1.0)
			image.set_pixel(x, y, Color(gap, seeds.values[plate], 0.0))
	return image


static func _bind_paint_luts(material: ShaderMaterial) -> void:
	if _paint_luts.is_empty():
		var images: Array
		if ClassDB.class_exists(&"FastHud") and ClassDB.class_has_method(&"FastHud", &"generate_paint_luts"):
			images = ClassDB.class_call_static(&"FastHud", &"generate_paint_luts", 256, 512, 512)
			if images.size() == 3 and images[0] is PackedByteArray and images[0].size() == 256 * 256 * 2 \
					and images[1].size() == 512 * 512 * 4 and images[2].size() == 512 * 512 * 2:
				images = [
					Image.create_from_data(256, 256, false, Image.FORMAT_RG8, images[0]),
					Image.create_from_data(512, 512, false, Image.FORMAT_RGBA8, images[1]),
					Image.create_from_data(512, 512, false, Image.FORMAT_RG8, images[2]),
				]
		if images.size() != 3 or not images[0] is Image:
			images = [_noise_image(128), _brush_image(256), _fissure_image(256)]
		for image: Image in images:
			_paint_luts.append(ImageTexture.create_from_image(image))
	material.set_shader_parameter("paint_noise_tex", _paint_luts[0])
	material.set_shader_parameter("paint_brush_tex", _paint_luts[1])
	material.set_shader_parameter("paint_fissure_tex", _paint_luts[2])
	material.set_shader_parameter("use_paint_luts", true)


func setup(camera: Camera3D, sun: DirectionalLight3D, environment: Environment, classic_material: StandardMaterial3D) -> void:
	_sun = sun
	_environment = environment
	_sun.shadow_blur = CRISP_SHADOW_BLUR
	var to_sun := _sun.global_transform.basis.z
	_sun_heading = Vector2(to_sun.x, to_sun.z).normalized()

	ground_material = _shader_material(GROUND_SHADER)
	scenery_material = _shader_material(SCENERY_SHADER)
	_bind_paint_luts(ground_material)
	_bind_paint_luts(scenery_material)

	mover_material = cel_shaded(classic_material)

	var scenery_quad := scenery_outline_quad()
	scenery_outline_material = scenery_quad.material_override as ShaderMaterial
	camera.add_child(scenery_quad)
	camera.add_child(mover_outline_quad())
	_repaint()


func show_run_time(run_seconds: float) -> void:
	if not is_equal_approx(run_seconds, _shown_run_seconds):
		_shown_run_seconds = run_seconds
		_light_is_stale = true
	_repaint()


# Relights the world for as long as it is called with a weight above zero: a
# false dawn, an eruption, a flare. `mood` holds any of a mood's keys (as in
# MOODS_BY_RUN_SECONDS), and the light is the time of day's blended that far
# toward them. "sun_heading" may be added: a Vector2 pointing at the light
# in sim (x, z), which the sun and every shadow then turn to. Weight 0 gives
# the sky back.
func relight(mood: Dictionary, weight: float, with_run_clock: bool = false) -> void:
	weight = clampf(weight, 0.0, 1.0)
	if weight <= 0.0 and _relight_weight <= 0.0:
		return
	_relight = mood
	_relight_weight = weight
	_light_is_stale = true
	# Biome clocks run just before show_run_time(), which repaints both changes.
	if not with_run_clock:
		_repaint()


func show_biome(id: String, fade_seconds: float = BIOME_CROSS_FADE_SECONDS) -> void:
	var biome := biome_named(id)
	if biome["id"] == biome_id:
		return
	biome_id = biome["id"]
	_biome_from = _biome_to
	_biome_to = biome
	_biome_fade_seconds = fade_seconds
	_biome_fade = 0.0 if fade_seconds > 0.0 else 1.0
	_fade_runs = true
	_debug_dressed = true
	_light_is_stale = true
	_ground_is_stale = true
	_repaint()


# Shows the look of where the car is: one biome's, or two mixed part way
# through a border's blend band. `blend` is what Route.look_blend_at() gives.
# A look picked by hand with show_biome() stays until the blend next changes.
func follow(blend: Dictionary) -> void:
	if blend == _followed:
		return
	_followed = blend
	_fade_runs = false
	_biome_from = biome_named(blend["from"])
	_biome_to = biome_named(blend["to"])
	_biome_fade = float(blend["t"]) if _biome_from != _biome_to else 1.0
	biome_id = _biome_to["id"] if _biome_fade >= 0.5 else _biome_from["id"]
	# Chunks are dressed by biome as they are made; only a look picked by hand
	# re-dresses the world, and that is undone here.
	_dressed_biome_id = biome_id
	if _debug_dressed:
		_debug_dressed = false
		biome_dressed.emit(STARTING_BIOME)
	_light_is_stale = true
	_ground_is_stale = true
	_repaint()


func _process(delta: float) -> void:
	if not _fade_runs or _biome_fade >= 1.0:
		return
	_biome_fade = minf(1.0, _biome_fade + delta / _biome_fade_seconds)
	_light_is_stale = true
	_ground_is_stale = true
	_repaint()


func _repaint() -> void:
	var fade := smoothstep(0.0, 1.0, _biome_fade) if _fade_runs else _biome_fade
	if _ground_is_stale:
		_ground_is_stale = false
		var ground := _ground_between(_biome_from["ground"], _biome_to["ground"], fade)
		for param: String in ground:
			ground_material.set_shader_parameter(param, ground[param])
		var scenery := _scenery_between(_biome_from.get("scenery", {}), _biome_to.get("scenery", {}), fade)
		for param: String in scenery:
			if param == "outline_ink":
				_scenery_outline_ink = scenery[param]
			else:
				scenery_material.set_shader_parameter(param, scenery[param])
		_apply_scenery_outline_ink(_last_night)
		if fade >= 0.5 and _dressed_biome_id != biome_id:
			_dressed_biome_id = biome_id
			biome_dressed.emit(biome_id)
	if _light_is_stale:
		_light_is_stale = false
		var sky_mood := mood_at(_shown_run_seconds)
		var mood := _mood_in_biome(_biome_to, sky_mood)
		if fade < 1.0:
			mood = _between(_mood_in_biome(_biome_from, sky_mood), mood, fade)
		var heading := _sun_heading
		if _relight_weight > 0.0:
			var toward := mood.duplicate()
			for key: String in _relight:
				if toward.has(key):
					toward[key] = _relight[key]
			# Keep exact endpoints, especially at the shadow opacity cutoff.
			mood = toward if _relight_weight == 1.0 else _between(mood, toward, _relight_weight)
			if _relight.has("sun_heading"):
				# Sim +z is Godot -z.
				var asked: Vector2 = _relight["sun_heading"]
				var turned := Vector2(asked.x, -asked.y).normalized()
				heading = Vector2.from_angle(lerp_angle(heading.angle(), turned.angle(), _relight_weight))
		_light_with(mood, heading)


func _light_with(mood: Dictionary, heading: Vector2 = _sun_heading) -> void:
	lamps_on = mood["lamps_on"]

	var elevation := deg_to_rad(float(mood["sun_elevation_deg"]))
	var to_sun := Vector3(heading.x * cos(elevation), sin(elevation), heading.y * cos(elevation))
	_sun.look_at_from_position(to_sun * SUN_DISTANCE, Vector3.ZERO, Vector3.UP)
	_sun.light_color = mood["sun_color"]
	_sun.light_energy = mood["sun_energy"]
	var opacity: float = mood["shadow_opacity"]
	_sun.shadow_opacity = opacity
	var shadows := _sun.shadow_opacity > SHADOW_CUTOFF
	if _sun.shadow_enabled != shadows:
		_sun.shadow_enabled = shadows
		# Lighting may change after smoke was drawn or while play is paused.
		sun_shadows_changed.emit()

	_environment.ambient_light_color = mood["ambient_color"]
	_environment.ambient_light_energy = mood["ambient_energy"]
	_environment.background_color = mood["haze"]
	_environment.fog_light_color = mood["haze"]
	_environment.glow_intensity = mood["glow"]

	ground_material.set_shader_parameter("daylight", _as_multiplier(mood["ground_light"]))
	ground_material.set_shader_parameter("shadow_pigment", mood["shadow_pigment"])
	ground_material.set_shader_parameter("canopy_shadow_strength", mood["shadow_opacity"])
	scenery_material.set_shader_parameter("shadow_fill", _as_multiplier(mood["scenery_shadow_fill"]))
	_last_night = float(mood.get("night", 0.0))
	_apply_scenery_outline_ink(_last_night)
	RenderingServer.global_shader_parameter_set(UNLIT_TINT_GLOBAL, _as_multiplier(mood["unlit_tint"]))
	RenderingServer.global_shader_parameter_set(DUST_TINT_GLOBAL, _as_multiplier(mood["dust_tint"]))


func _as_multiplier(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)


static func _shader_material(shader_path: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(shader_path)
	return material


# The two-tone material movers wear, from the game's flat vertex-colour one.
static func cel_shaded(classic_material: StandardMaterial3D) -> StandardMaterial3D:
	var material: StandardMaterial3D = classic_material.duplicate()
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	material.roughness = MOVER_TOON_EDGE_SOFTNESS
	return material


func _apply_scenery_outline_ink(night: float) -> void:
	if scenery_outline_material == null:
		return
	var dim := lerpf(1.0, 0.5, night)
	var ink := Color(
		_scenery_outline_ink.r * dim,
		_scenery_outline_ink.g * dim,
		_scenery_outline_ink.b * dim,
		_scenery_outline_ink.a * lerpf(1.0, 0.65, night),
	)
	scenery_outline_material.set_shader_parameter("ink", ink)


# The fine drafting ink line around background scenery: a quad to hang on a camera.
static func scenery_outline_quad() -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	mesh.flip_faces = true
	var outline_material := _shader_material(SCENERY_OUTLINE_SHADER)
	outline_material.render_priority = RenderingServer.MATERIAL_RENDER_PRIORITY_MIN
	var quad := MeshInstance3D.new()
	quad.name = "SceneryOutline"
	quad.mesh = mesh
	quad.material_override = outline_material
	quad.extra_cull_margin = NEVER_CULLED_MARGIN
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return quad


# The ink line around movers: a quad to hang on a camera.
static func mover_outline_quad() -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	mesh.flip_faces = true
	var outline_material := _shader_material(MOVER_OUTLINE_SHADER)
	outline_material.render_priority = RenderingServer.MATERIAL_RENDER_PRIORITY_MIN
	var quad := MeshInstance3D.new()
	quad.name = "MoverOutline"
	quad.mesh = mesh
	quad.material_override = outline_material
	quad.extra_cull_margin = NEVER_CULLED_MARGIN
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return quad
