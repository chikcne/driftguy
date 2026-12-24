extends SceneTree

# Films the looping picture on each upgrade card: the real game, played by a
# script, on a quiet warm-paper studio floor. Raiders are matte grey models so
# only the car and the upgrade's effect carry colour. The tail of each loop
# cross-dissolves directly into its head (zero blank flash frames).
#
#   ... -s res://tools/record_upgrades.gd -- [draft] <frame folder> [id ...]
#
# Needs a real renderer (Forward+, for soft shadows), so not --headless, and
# --fixed-fps 24. `draft`, as the first argument, films 6 small stills per clip.

const SIZE := Vector2i(960, 640)
const FPS := 24
const SECONDS := 3.5
const BLEND_FRAMES := 8 # seamless direct cross-dissolve across the loop wrap
const STEP := 1.0 / 90.0
const LENS := 20.0 # long lens keeps perspective calm and graphic
const PAPER := Color(0.925, 0.908, 0.878)
const KEYS := {"W": KEY_W, "A": KEY_A, "S": KEY_S, "D": KEY_D, "_": KEY_SPACE, "E": KEY_E, "X": KEY_X}

const CIRCLE := [[0.0, 99.0, "WD"]]
const DRIFT := [[0.0, 99.0, "WD_"]]
const AHEAD := [[0.0, 99.0, "W"]]
const WEAVE := [
	[0.0, 99.0, "W"], [0.0, 0.45, "D"], [0.45, 1.15, "A"], [1.15, 1.85, "D"], [1.85, 2.55, "A"],
	[2.55, 3.25, "D"], [3.25, 3.95, "A"], [3.95, 4.65, "D"],
]
const RING := [["buggy", 40, 14, 1.0], ["buggy", 165, 15, 1.0], ["buggy", -85, 16, 1.0]]
const CHASERS := [["buggy", 172, 12, 1.0], ["buggy", 190, 15, 1.0], ["buggy", 178, 19, 1.0]]
const PURSUIT := [["buggy", 180, 11, 0.55], ["buggy", 170, 14, 0.55], ["buggy", 188, 16, 0.55], ["buggy", 178, 21, 0.55]]

const CLIPS := {
	# --- CHASSIS (before/after ghost comparisons & clear visual cues) ---
	"engine": {
		"levels": {"engine": 5}, "keys": AHEAD, "speed": 0.0,
		"ghost": {"offset": [0.0, -4.6], "smoke": false},
		"lead": 0.05, "cross": 12.0, "wide": 26.0, "yaw": 54.0, "pitch": 25.0, "slow": 0.65,
	},
	"gearing": {
		"levels": {"gearing": 5}, "keys": AHEAD, "speed": 33.0,
		"ghost": {"offset": [0.0, -4.6], "smoke": false},
		"lead": 0.10, "cross": 16.0, "wide": 30.0, "yaw": 58.0, "pitch": 25.0, "slow": 0.55,
	},
	"steering": {
		"levels": {"steering": 5}, "keys": WEAVE, "speed": 17.0,
		"ghost": {"offset": [0.0, -5.0], "smoke": false},
		"lead": 0.15, "cross": 6.0, "wide": 32.0, "yaw": 42.0, "pitch": 44.0, "slow": 0.70,
	},
	"armor": {
		"levels": {"armor": 5}, "keys": AHEAD, "speed": 6.0, "armor_shield": true,
		"foes": [["buggy", 35, 11, 4.0], ["buggy", -40, 14, 4.0], ["buggy", 145, 13, 4.0], ["buggy", -145, 17, 4.0]],
		"lead": 0.20, "wide": 21.0, "yaw": 36.0, "pitch": 29.0, "slow": 0.55,
	},
	"magnet": {
		"levels": {"magnet": 4}, "keys": AHEAD, "speed": 9.0, "scrap": "ring", "magnet_ring": true,
		"lead": 0.0, "cross": 7.0, "wide": 36.0, "yaw": 35.0, "pitch": 46.0, "slow": 0.42,
	},
	"sifter": {
		"levels": {"sifter": 4}, "keys": AHEAD, "speed": 13.0, "scrap": "line", "sifter_burst": true,
		"lead": 0.0, "cross": 7.0, "wide": 22.0, "yaw": 54.0, "pitch": 28.0, "slow": 0.55,
	},
	"overdrive": {
		"fire": true, "levels": {"overdrive": 2}, "speed": 16.0,
		"keys": [[0.0, 99.0, "W"], [0.25, 0.35, "E"]],
		"foes": [["buggy", 174, 5.5, 0.7], ["buggy", 185, 8.0, 0.7], ["buggy", 179, 11.5, 0.7]],
		"lead": 0.25, "cross": 5.0, "shift": [-4.5, 0.0], "wide": 25.0, "yaw": 56.0, "pitch": 26.0, "slow": 0.42,
	},

	# --- SMOKE MODS (side-by-side ghost baseline on warm-paper floor) ---
	"rich": {
		"levels": {"rich": 5}, "speed": 17.0, "heat": 1.0,
		"keys": [[0.0, 0.7, "WD_"], [0.7, 1.8, "WA_"], [1.8, 2.9, "WD_"], [2.9, 4.5, "WA_"]],
		"ghost": {"offset": [0.0, -16.0], "smoke": true, "smoke_rate_scale": 0.45, "smoke_size_scale": 0.65},
		"lead": 0.90, "wide": 42.0, "shift": [-3.0, 0.0], "yaw": 22.0, "pitch": 46.0, "slow": 0.65,
	},
	"fan": {
		"levels": {"fan": 5, "rich": 1}, "speed": 17.0, "heat": 1.0,
		"keys": [[0.0, 99.0, "W_"]],
		"ghost": {"offset": [0.0, -15.0], "smoke": true, "smoke_spread_scale": 0.55},
		"lead": 0.85, "wide": 40.0, "shift": [-6.0, 0.0], "yaw": 24.0, "pitch": 48.0, "slow": 0.65,
	},
	"linger": {
		"levels": {"linger": 4}, "speed": 21.0, "heat": 1.0,
		"keys": [[0.0, 0.7, "WD_"], [0.7, 1.8, "WA_"], [1.8, 2.9, "WD_"], [2.9, 4.5, "WA_"]],
		"ghost": {"offset": [0.0, -16.0], "smoke": true, "smoke_life_scale": 0.25},
		"lead": 1.50, "wide": 50.0, "shift": [-8.0, 0.0], "yaw": 20.0, "pitch": 48.0, "slow": 0.75,
	},

	# --- SMOKE COMPOUNDS (tight centered zoom on the exact payoff!) ---
	"ember": {
		"fire": true, "levels": {"ember": 3}, "speed": 14.0, "heat": 1.0, "keys": DRIFT,
		"foes": [["buggy", 40, 10, 0.28], ["buggy", 160, 10.5, 0.28], ["buggy", -80, 11, 0.28], ["buggy", 110, 12, 0.28]],
		"refill": [["buggy"], 5, 13.0, 0.26],
		"lead": 0.95, "wide": 28.0, "yaw": 34.0, "pitch": 38.0, "slow": 0.58,
	},
	"toxic": {
		"levels": {"toxic": 3}, "speed": 14.0, "heat": 1.0, "toxic_ring": true,
		"keys": [[0.0, 0.70, "WD_"], [0.70, 99.0, "WD"]],
		"foes": [["buggy", 165, 9.0, 0.34], ["buggy", 180, 10.0, 0.38], ["buggy", 195, 11.0, 0.36], ["buggy", 150, 12.0, 0.36]],
		"refill": [["buggy"], 4, 13.0, 0.34],
		"lead": 0.85, "wide": 27.0, "yaw": 32.0, "pitch": 36.0, "slow": 0.62,
	},
	"static": {
		"levels": {"static": 3}, "speed": 14.0, "heat": 1.0, "keys": DRIFT,
		"foes": [
			["buggy", 40, 7.5, 8.0], ["buggy", 120, 8.0, 8.0], ["buggy", 200, 8.5, 8.0],
			["buggy", -60, 8.5, 8.0], ["buggy", 160, 9.5, 8.0],
		],
		"refill": [["buggy"], 5, 10.0, 8.0],
		"seed": 11, "lead": 1.05, "wide": 27.0, "yaw": 32.0, "pitch": 36.0, "slow": 0.80,
	},
	"coolant": {
		"levels": {"coolant": 3, "gun": 4}, "speed": 13.0, "heat": 1.0, "shatter_ring": true,
		"keys": [[0.0, 0.65, "WD_"], [0.65, 99.0, "WD"]],
		"foes": [["buggy", 45, 9.5, 0.70], ["buggy", 160, 10.0, 0.70], ["buggy", -80, 10.5, 0.70], ["buggy", 190, 11.5, 0.70]],
		"refill": [["buggy"], 4, 12.5, 0.70],
		"lead": 1.10, "wide": 28.0, "yaw": 32.0, "pitch": 36.0, "slow": 0.62,
	},

	# --- ARMORY MODS (multi-weapon / before→after so they never read as one weapon) ---
	"hotloads": {
		"fire": true, "levels": {"gun": 3, "saws": 3, "rockets": 3, "hotloads": 5},
		"speed": 11.0, "keys": CIRCLE,
		"foes": [["truck", 25, 14, 0.6], ["truck", 110, 15, 0.6], ["buggy", -70, 12, 0.4], ["buggy", 170, 13, 0.4]],
		"refill": [["buggy", "truck"], 4, 16.0, 0.5],
		"lead": 0.35, "wide": 30.0, "yaw": 32.0, "pitch": 38.0, "slow": 0.55,
	},
	"beltfeed": {
		"fire": true, "levels": {"gun": 3, "coil": 4, "rockets": 4, "beltfeed": 5},
		"speed": 11.0, "keys": CIRCLE,
		"foes": [["truck", 35, 15, 5.0], ["buggy", 110, 12, 3.0], ["buggy", -55, 13, 3.0], ["buggy", 170, 14, 3.0]],
		"refill": [["buggy"], 4, 15.0, 3.0],
		"lead": 0.30, "wide": 32.0, "yaw": 32.0, "pitch": 38.0, "slow": 0.90,
	},
	"overbore": {
		"fire": true, "levels": {"grenades": 6, "saws": 4, "overbore": 5}, "overbore_ring": true,
		"speed": 11.0, "keys": AHEAD,
		"foes": [["buggy", 180, 8.0, 0.55], ["buggy", 170, 10.5, 0.55], ["buggy", 190, 11.5, 0.55], ["buggy", 178, 14.0, 0.55]],
		"refill": [["buggy"], 4, 12.5, 0.55, 180],
		"seed": 33, "lead": 1.50, "wide": 28.0, "shift": [-5.0, 0.0], "yaw": 48.0, "pitch": 40.0, "slow": 0.65,
	},
	"dynamo": {
		"levels": {"gun": 3, "saws": 3, "dynamo": 5}, "speed": 16.0, "heat": 0.0, "heat_at": 1.30,
		"keys": [[0.0, 1.30, "W"], [1.30, 99.0, "WD_"]],
		"foes": [["buggy", 30, 13, 3.0], ["buggy", 145, 14, 3.0], ["buggy", -75, 14, 3.0], ["buggy", 180, 16, 3.0]],
		"refill": [["buggy"], 4, 15.0, 3.0],
		"lead": 0.05, "wide": 30.0, "yaw": 34.0, "pitch": 40.0, "slow": 0.72,
	},
	"salvo": {
		"fire": true, "levels": {"gun": 2, "saws": 2, "rockets": 2, "salvo": 2},
		"speed": 11.0, "keys": CIRCLE,
		"foes": [["truck", 40, 16, 2.5], ["truck", 130, 17, 2.5], ["buggy", -60, 14, 1.5]],
		"refill": [["buggy", "truck"], 3, 17.0, 2.0],
		"lead": 0.30, "wide": 32.0, "yaw": 32.0, "pitch": 38.0, "slow": 0.55,
	},

	# --- WEAPONS (Tier 1 first-unlock preview, tight framing, zero grey death-smoke occlusion) ---
	"gun": {
		"levels": {"gun": 1}, "speed": 12.0, "keys": CIRCLE,
		"foes": [["buggy", 40, 14, 0.35], ["buggy", 165, 15, 0.35], ["buggy", -85, 15, 0.35]],
		"refill": [["buggy"], 3, 16.0, 0.35], "lead": 0.4, "wide": 29.0, "slow": 0.72,
	},
	"ram": {
		"levels": {"ram": 1}, "speed": 26.0, "keys": AHEAD,
		"foes": [["buggy", 0, 10, 0.24], ["buggy", 0, 16, 0.24], ["buggy", 0, 22, 0.24], ["buggy", 0, 29, 0.24]],
		"seed": 18, "lead": 0.08, "cross": 11.0, "wide": 24.0, "yaw": 52.0, "pitch": 26.0, "slow": 0.34,
	},
	"mines": {
		"fire": true, "levels": {"mines": 1}, "speed": 13.0, "keys": CIRCLE,
		"foes": [["buggy", 179, 15.0, 0.24], ["buggy", 181, 16.5, 0.24], ["buggy", 177, 17.5, 0.24], ["buggy", 183, 18.5, 0.24]],
		"seed": 20, "lead": 0.0, "wide": 26.0, "shift": [-5.0, 0.0], "pitch": 36.0, "slow": 0.42,
	},
	"grenades": {
		"fire": true, "levels": {"grenades": 1}, "speed": 8.0, "keys": [[0.0, 99.0, "AD"], [1.55, 2.05, "W"]],
		"foes": [
			["buggy", 177.5, 35.5, 0.16],
			["buggy", 178.0, 37.5, 0.16], ["buggy", 179.8, 36.5, 0.16],
		],
		"seed": 18, "lead": 0.0, "wide": 26.0, "shift": [-9.0, 0.0], "yaw": 48.0, "pitch": 36.0, "slow": 0.65,
	},
	"net": {
		"levels": {"net": 1}, "speed": 7.0, "keys": CIRCLE,
		"foes": [["buggy", 175, 11.5, 3.0], ["buggy", 185, 12.5, 3.5], ["buggy", 180, 14.5, 4.0]],
		"lead": 0.05, "still": true, "wide": 32.0, "shift": [-10.0, 0.0], "slow": 0.56,
	},
	"oil": {
		"levels": {"oil": 1}, "speed": 15.0,
		"keys": [[0.0, 99.0, "W"], [0.0, 1.4, "D"], [1.6, 3.0, "A"]],
		"foes": [["buggy", 177, 11, 1.0], ["buggy", 182, 14, 1.0], ["buggy", 179, 17, 1.0]],
		"lead": 0.8, "shift": [-6.0, 0.0], "wide": 29.0, "slow": 0.72,
	},
	"flamethrower": {
		"fire": true, "levels": {"flamethrower": 1}, "speed": 11.0, "keys": CIRCLE,
		"foes": [["buggy", 35, 9.5, 0.55], ["buggy", 155, 10.5, 0.55], ["buggy", -75, 11.0, 0.55]],
		"refill": [["buggy"], 3, 11.5, 0.55],
		"lead": 0.35, "wide": 24.0, "pitch": 34.0, "slow": 0.62,
	},
	"saws": {
		"levels": {"saws": 1}, "speed": 10.0, "keys": CIRCLE,
		"foes": [["buggy", 35, 9.5, 0.35], ["buggy", 160, 10.0, 0.35], ["buggy", -85, 10.5, 0.35]],
		"refill": [["buggy"], 3, 11.5, 0.35], "lead": 0.5, "wide": 22.0, "slow": 0.72,
	},
	"coil": {
		"levels": {"coil": 1}, "speed": 12.0, "keys": CIRCLE,
		"foes": [["buggy", 35, 9.5, 4.0], ["buggy", 55, 11.5, 4.0], ["buggy", 165, 10.5, 4.0], ["buggy", -80, 10.5, 4.0]],
		"refill": [["buggy"], 4, 12.0, 4.0], "lead": 1.65, "wide": 28.0, "slow": 0.78,
	},
	"rockets": {
		"fire": true, "levels": {"rockets": 1}, "speed": 10.0, "keys": CIRCLE,
		"foes": [["truck", 130, 19.0, 0.36], ["buggy", 25, 10.5, 0.60], ["buggy", -45, 11.5, 0.60]],
		"lead": 0.0, "wide": 33.0, "shift": [-4.0, 5.5], "yaw": 34.0, "pitch": 36.0, "slow": 0.32,
	},

	# --- EVOLUTIONS (each clearly distinct from its base weapon!) ---
	"evo_gun": {
		"levels": {"gun": 6, "beltfeed": 1, "evo_gun": 1}, "speed": 12.0, "keys": CIRCLE,
		"foes": RING, "refill": [["buggy"], 4, 18.0], "lead": 0.5, "wide": 34.0, "slow": 0.55,
	},
	"evo_ram": {
		"fire": true, "levels": {"ram": 6, "armor": 1, "evo_ram": 1}, "speed": 23.0, "keys": AHEAD,
		"foes": [["buggy", 0, 14, 0.8], ["buggy", 14, 16, 0.8], ["buggy", -14, 17, 0.8], ["buggy", 0, 29, 0.8], ["buggy", 13, 31, 0.8], ["buggy", -12, 32, 0.8]],
		"lead": 0.15, "cross": 10.0, "wide": 26.0, "yaw": 48.0, "pitch": 32.0, "slow": 0.48,
	},
	"evo_mines": {
		"fire": true, "levels": {"mines": 6, "magnet": 1, "evo_mines": 1}, "speed": 14.0, "keys": CIRCLE,
		"foes": [["buggy", 158, 12, 0.75], ["buggy", 198, 13, 0.75], ["buggy", 168, 17, 0.75], ["buggy", 190, 19, 0.75]],
		"refill": [["buggy"], 4, 16.0, 0.75, 180],
		"seed": 22, "lead": 1.15, "shift": [-4.5, 0.0], "wide": 26.0, "pitch": 36.0, "slow": 0.62,
	},
	"evo_grenades": {
		"fire": true, "levels": {"grenades": 6, "overbore": 1, "evo_grenades": 1}, "speed": 11.0, "keys": AHEAD,
		"foes": PURSUIT, "refill": [["buggy"], 4, 17.0, 0.55, 180],
		"seed": 27, "lead": 0.45, "wide": 28.0, "shift": [-9.5, 0.0], "yaw": 54.0, "pitch": 36.0, "slow": 0.65,
	},
	"evo_net": {
		"levels": {"net": 6, "toxic": 1, "evo_net": 1}, "speed": 9.0, "keys": CIRCLE, "acid_net": true,
		"foes": [["buggy", 172, 14, 0.7], ["buggy", 186, 15, 0.85], ["buggy", 180, 18, 1.0]],
		"lead": 0.35, "still": true, "wide": 34.0, "shift": [-15.0, 1.0], "slow": 0.7,
	},
	"evo_oil": {
		"fire": true, "levels": {"oil": 6, "ember": 1, "evo_oil": 1}, "speed": 15.0,
		"keys": [[0.0, 99.0, "W"], [0.0, 1.4, "D"], [1.6, 3.0, "A"]],
		"foes": CHASERS, "lead": 0.8, "shift": [-6.5, 0.0], "wide": 36.0, "slow": 0.7,
	},
	"evo_flamethrower": {
		"fire": true, "levels": {"flamethrower": 6, "rich": 1, "evo_flamethrower": 1}, "speed": 10.0, "keys": CIRCLE,
		"foes": [["buggy", 30, 11, 0.4], ["buggy", 45, 13, 0.4], ["buggy", 155, 12, 0.4], ["buggy", -70, 12, 0.4]],
		"refill": [["buggy"], 5, 15.0, 0.4],
		"lead": 0.35, "wide": 30.0, "pitch": 36.0, "slow": 0.58,
	},
	"evo_saws": {
		"levels": {"saws": 6, "steering": 1, "evo_saws": 1}, "speed": 10.0, "keys": CIRCLE,
		"foes": RING, "refill": [["buggy"], 4, 17.0], "lead": 0.6, "wide": 32.0, "slow": 0.6,
	},
	"evo_coil": {
		"levels": {"coil": 6, "static": 1, "evo_coil": 1}, "speed": 15.0, "heat": 1.0,
		"keys": [[0.0, 1.1, "WD_"], [1.1, 99.0, "WD"]],
		"foes": [
			["buggy", 165, 10, 6.0], ["buggy", 180, 12, 6.0], ["buggy", 195, 11, 6.0],
			["buggy", 172, 15, 6.0], ["buggy", 188, 15, 6.0],
		],
		"refill": [["buggy"], 5, 14.0, 6.0, 180],
		"lead": 1.05, "wide": 34.0, "yaw": 34.0, "pitch": 23.0, "slow": 0.55,
	},
	"evo_rockets": {
		"fire": true, "levels": {"rockets": 6, "hotloads": 1, "beltfeed": 3, "evo_rockets": 1}, "speed": 11.0, "keys": CIRCLE,
		"foes": [["truck", 18, 15, 1.5], ["truck", 95, 16, 1.5], ["truck", -70, 16, 1.5]],
		"refill": [["truck"], 3, 17.0, 1.5],
		"lead": 0.2, "wide": 30.0, "pitch": 32.0, "slow": 0.68,
	},

	# --- FILLERS ---
	"patch": {
		"levels": {}, "speed": 12.0, "keys": AHEAD, "crates": [[8.0, 0.0], [22.0, 0.0]], "hurt": 0.15, "patch_ring": true,
		"lead": 0.0, "cross": 7.0, "wide": 21.0, "yaw": 50.0, "pitch": 30.0, "slow": 0.58,
	},
	"overtune": {
		"levels": {"gun": 6, "coil": 6, "saws": 6, "overtune": 9}, "speed": 14.0, "heat": 1.0,
		"keys": DRIFT, "foes": RING, "refill": [["buggy"], 4, 17.0],
		"lead": 0.65, "wide": 34.0, "slow": 0.55,
	},
}

# Subsequent base-weapon tier clips (<id>_t2 .. <id>_t6). Each entry inherits
# from CLIPS[<id>] (Tier 1), sets levels[<id>] = tier, and overrides only the
# framing/timing/targets needed to showcase that tier's actual upgrade cleanly.
const WEAPON_TIER_OVERRIDES := {
	"gun": {
		2: {"foes": [["buggy", 40, 14, 0.45], ["buggy", 130, 15, 0.45], ["buggy", -140, 15, 0.45], ["buggy", -50, 14, 0.45]], "refill": [["buggy"], 4, 16.0, 0.45], "slow": 0.68},
		3: {"foes": [["buggy", 40, 14, 0.55], ["buggy", 130, 15, 0.55], ["buggy", -140, 15, 0.55], ["buggy", -50, 14, 0.55]], "refill": [["buggy"], 4, 16.0, 0.55], "slow": 0.68},
		4: {"foes": [["buggy", 40, 14, 0.60], ["buggy", 130, 15, 0.60], ["buggy", -140, 15, 0.60], ["buggy", -50, 14, 0.60]], "refill": [["buggy"], 4, 16.0, 0.60], "slow": 0.66},
		5: {"foes": [["buggy", 40, 14, 0.70], ["buggy", 130, 15, 0.70], ["buggy", -140, 15, 0.70], ["buggy", -50, 14, 0.70]], "refill": [["buggy"], 4, 16.5, 0.70], "wide": 30.0, "slow": 0.62},
		6: {"foes": [["buggy", 35, 13, 0.75], ["buggy", 42, 17, 0.75], ["buggy", 165, 13, 0.75], ["buggy", -85, 13, 0.75], ["buggy", -78, 17, 0.75]], "refill": [["buggy"], 5, 16.5, 0.75], "wide": 30.0, "slow": 0.60},
	},
	"ram": {
		2: {"foes": [["buggy", 0, 10, 0.28], ["buggy", 0, 16, 0.28], ["buggy", 0, 22, 0.28], ["buggy", 0, 29, 0.28]], "slow": 0.35},
		3: {"foes": [["buggy", 0, 10, 0.32], ["buggy", 0, 16, 0.32], ["buggy", 0, 22, 0.32], ["buggy", 0, 28, 0.32], ["buggy", 0, 35, 0.32]], "slow": 0.38},
		4: {"foes": [["buggy", 0, 10, 0.35], ["buggy", 0, 16, 0.35], ["buggy", 0, 22, 0.35], ["buggy", 0, 28, 0.35], ["buggy", 0, 35, 0.35]], "slow": 0.38},
		5: {"foes": [["buggy", 0, 11, 0.40], ["buggy", 0, 18, 0.40], ["buggy", 0, 25, 0.40], ["buggy", 0, 32, 0.40], ["buggy", 0, 39, 0.40]], "slow": 0.40},
		6: {"foes": [["buggy", 0, 11, 0.45], ["buggy", 0, 18, 0.45], ["buggy", 0, 25, 0.45], ["buggy", 0, 32, 0.45], ["buggy", 0, 39, 0.45]], "slow": 0.42},
	},
	"mines": {
		2: {"foes": [["buggy", 179, 15.0, 0.28], ["buggy", 181, 16.5, 0.28], ["buggy", 177, 18.0, 0.28], ["buggy", 183, 19.5, 0.28]], "refill": [["buggy"], 4, 16.0, 0.28, 180], "slow": 0.72},
		3: {"foes": [["buggy", 174, 14.5, 0.38], ["buggy", 180, 15.5, 0.38], ["buggy", 186, 16.5, 0.38], ["buggy", 178, 18.0, 0.38]], "wide": 27.0, "slow": 0.45},
		4: {"speed": 14.0, "foes": [["buggy", 177, 13.0, 0.42], ["buggy", 183, 15.5, 0.42], ["buggy", 172, 18.0, 0.42], ["buggy", 188, 20.5, 0.42]], "refill": [["buggy"], 4, 16.0, 0.42, 180], "wide": 28.0, "slow": 0.62},
		5: {"speed": 14.0, "foes": [["buggy", 170, 13.0, 0.55], ["buggy", 188, 15.0, 0.55], ["buggy", 164, 17.5, 0.55], ["buggy", 194, 19.0, 0.55]], "refill": [["buggy"], 4, 16.0, 0.55, 180], "wide": 28.0, "slow": 0.62},
		6: {"speed": 14.0, "foes": [["buggy", 168, 13.0, 0.60], ["buggy", 190, 15.0, 0.60], ["buggy", 162, 17.5, 0.60], ["buggy", 196, 19.0, 0.60]], "refill": [["buggy"], 4, 15.5, 0.60, 180], "lead": 0.0, "wide": 28.0, "shift": [-5.0, 0.0], "slow": 0.72},
	},
	"grenades": {
		2: {},
		3: {"foes": [["buggy", 176.5, 34.0, 0.22], ["buggy", 181.5, 35.5, 0.22], ["buggy", 177.5, 36.5, 0.22], ["buggy", 182.0, 37.0, 0.22]], "wide": 27.0, "shift": [-9.2, 0.0]},
		4: {"foes": [["buggy", 176.5, 34.0, 0.22], ["buggy", 181.5, 35.5, 0.22], ["buggy", 177.5, 36.5, 0.22], ["buggy", 182.0, 37.0, 0.22]], "wide": 27.0, "shift": [-9.2, 0.0]},
		5: {"foes": [["buggy", 176.5, 33.0, 0.25], ["buggy", 181.5, 35.5, 0.25], ["buggy", 177.0, 36.5, 0.25], ["buggy", 183.0, 37.0, 0.25]], "wide": 28.0, "shift": [-9.5, 0.0]},
		6: {"foes": [["buggy", 176.5, 33.0, 0.25], ["buggy", 181.5, 35.5, 0.25], ["buggy", 177.0, 36.5, 0.25], ["buggy", 183.0, 37.0, 0.25]], "wide": 28.0, "shift": [-9.5, 0.0]},
	},
	"net": {
		2: {"foes": [["buggy", 171, 11.5, 3.5], ["buggy", 189, 12.0, 3.5], ["buggy", 176, 14.5, 3.5], ["buggy", 184, 15.0, 3.5]], "wide": 34.0, "shift": [-10.5, 0.0], "slow": 0.56},
		3: {"foes": [["buggy", 171, 11.5, 3.5], ["buggy", 189, 12.0, 3.5], ["buggy", 176, 14.5, 3.5], ["buggy", 184, 15.0, 3.5]], "speed": 6.5, "wide": 34.0, "shift": [-10.5, 0.0], "slow": 0.64},
		4: {"foes": [["buggy", 171, 11.5, 3.5], ["buggy", 189, 12.0, 3.5], ["buggy", 176, 14.5, 3.5], ["buggy", 184, 15.0, 3.5]], "speed": 6.5, "wide": 35.0, "shift": [-11.0, 0.0], "slow": 0.66},
		5: {"foes": [["buggy", 167, 11.5, 3.5], ["buggy", 193, 12.0, 3.5], ["buggy", 174, 14.5, 3.5], ["buggy", 186, 15.0, 3.5], ["buggy", 180, 17.0, 3.5]], "wide": 36.0, "shift": [-11.5, 0.0], "slow": 0.58},
		6: {"foes": [["buggy", 167, 11.5, 3.5], ["buggy", 193, 12.0, 3.5], ["buggy", 174, 14.5, 3.5], ["buggy", 186, 15.0, 3.5], ["buggy", 180, 17.0, 3.5]], "speed": 6.5, "wide": 36.0, "shift": [-11.5, 0.0], "slow": 0.66},
	},
	"oil": {
		2: {"lead": 1.0, "wide": 30.0, "shift": [-6.5, 0.0]},
		3: {"foes": [["buggy", 176, 11, 1.0], ["buggy", 183, 14, 1.0], ["buggy", 179, 17, 1.0]], "lead": 0.85, "wide": 30.0, "shift": [-6.5, 0.0]},
		4: {"foes": [["buggy", 176, 11, 1.0], ["buggy", 183, 14, 1.0], ["buggy", 178, 17, 1.0], ["buggy", 182, 20, 1.0]], "lead": 1.05, "wide": 31.0, "shift": [-6.5, 0.0]},
		5: {"foes": [["buggy", 175, 11, 1.0], ["buggy", 184, 14, 1.0], ["buggy", 177, 17, 1.0], ["buggy", 183, 20, 1.0]], "lead": 0.9, "wide": 32.0, "shift": [-6.5, 0.0]},
		6: {"foes": [["buggy", 175, 11, 1.0], ["buggy", 184, 14, 1.0], ["buggy", 177, 17, 1.0], ["buggy", 183, 20, 1.0]], "lead": 1.0, "wide": 33.0, "shift": [-6.5, 0.0]},
	},
	"flamethrower": {
		2: {"foes": [["buggy", 35, 9.5, 0.75], ["buggy", 155, 10.5, 0.75], ["buggy", -75, 11.0, 0.75]], "refill": [["buggy"], 3, 12.0, 0.75]},
		3: {"foes": [["buggy", 35, 11.0, 0.85], ["buggy", 155, 12.0, 0.85], ["buggy", -75, 12.5, 0.85]], "refill": [["buggy"], 3, 13.5, 0.85], "wide": 25.5},
		4: {"foes": [["buggy", 30, 10.5, 1.0], ["buggy", 50, 12.0, 1.0], ["buggy", 155, 11.5, 1.0], ["buggy", -75, 12.0, 1.0]], "refill": [["buggy"], 4, 13.5, 1.0], "wide": 26.0, "slow": 0.60},
		5: {"foes": [["buggy", 30, 12.0, 1.15], ["buggy", 50, 13.5, 1.15], ["buggy", 155, 13.0, 1.15], ["buggy", -75, 13.5, 1.15]], "refill": [["buggy"], 4, 15.0, 1.15], "wide": 27.0, "slow": 0.60},
		6: {"foes": [["buggy", 28, 11.5, 1.35], ["buggy", 52, 13.0, 1.35], ["buggy", 155, 12.5, 1.35], ["buggy", -75, 13.0, 1.35]], "refill": [["buggy"], 4, 14.5, 1.35], "wide": 27.0, "slow": 0.60},
	},
	"saws": {
		2: {"foes": [["buggy", 35, 9.5, 0.45], ["buggy", 160, 10.0, 0.45], ["buggy", -85, 10.5, 0.45]], "refill": [["buggy"], 3, 12.0, 0.45], "slow": 0.70},
		3: {"foes": [["buggy", 35, 11.0, 0.50], ["buggy", 160, 11.5, 0.50], ["buggy", -85, 12.0, 0.50]], "refill": [["buggy"], 3, 13.5, 0.50], "wide": 25.0, "slow": 0.65},
		4: {"foes": [["buggy", 35, 11.0, 0.65], ["buggy", 125, 12.0, 0.65], ["buggy", -140, 12.0, 0.65], ["buggy", -55, 11.5, 0.65]], "refill": [["buggy"], 4, 14.0, 0.65], "wide": 25.0, "slow": 0.65},
		5: {"foes": [["buggy", 35, 11.5, 0.75], ["buggy", 125, 12.5, 0.75], ["buggy", -140, 12.5, 0.75], ["buggy", -55, 12.0, 0.75]], "refill": [["buggy"], 4, 14.5, 0.75], "wide": 26.0, "slow": 0.62},
		6: {"foes": [["buggy", 35, 12.5, 0.90], ["buggy", 125, 13.5, 0.90], ["buggy", -140, 13.5, 0.90], ["buggy", -55, 13.0, 0.90]], "refill": [["buggy"], 4, 15.5, 0.90], "wide": 27.5, "slow": 0.60},
	},
	"coil": {
		2: {"foes": [["buggy", 30, 9.5, 4.0], ["buggy", 50, 11.0, 4.0], ["buggy", 70, 12.0, 4.0], ["buggy", 165, 10.5, 4.0]], "refill": [["buggy"], 4, 12.5, 4.0]},
		3: {"foes": [["buggy", 30, 9.5, 4.0], ["buggy", 50, 11.0, 4.0], ["buggy", 70, 12.0, 4.0], ["buggy", 165, 10.5, 4.0]], "refill": [["buggy"], 4, 12.5, 4.0], "lead": 1.35, "slow": 0.72},
		4: {"foes": [["buggy", 25, 10.0, 4.0], ["buggy", 45, 12.0, 4.0], ["buggy", 65, 13.5, 4.0], ["buggy", 165, 11.0, 4.0], ["buggy", -80, 11.5, 4.0]], "refill": [["buggy"], 5, 13.5, 4.0], "lead": 1.35, "wide": 30.0, "slow": 0.72},
		5: {"foes": [["buggy", 25, 10.0, 4.0], ["buggy", 45, 12.0, 4.0], ["buggy", 65, 13.5, 4.0], ["buggy", 165, 11.0, 4.0], ["buggy", -80, 11.5, 4.0]], "refill": [["buggy"], 5, 13.5, 4.0], "lead": 1.05, "wide": 30.0, "slow": 0.64},
		6: {"foes": [["buggy", 20, 10.0, 4.0], ["buggy", 40, 12.0, 4.0], ["buggy", 60, 14.0, 4.0], ["buggy", 80, 15.5, 4.0], ["buggy", 165, 11.5, 4.0], ["buggy", -80, 12.0, 4.0]], "refill": [["buggy"], 6, 14.5, 4.0], "lead": 1.05, "wide": 32.0, "slow": 0.60},
	},
	"rockets": {
		2: {"foes": [["truck", 130, 19.0, 0.36], ["truck", -120, 21.0, 0.36], ["buggy", 25, 10.5, 0.60], ["buggy", -45, 11.5, 0.60]], "wide": 33.0, "shift": [-3.0, 2.0], "slow": 0.85},
		3: {"foes": [["truck", 125, 19.0, 0.36], ["truck", -130, 19.5, 0.36], ["buggy", 25, 10.5, 0.60], ["buggy", -45, 11.5, 0.60]], "wide": 34.0, "shift": [-4.5, 0.0], "slow": 0.35},
		4: {"foes": [["truck", 125, 19.0, 0.48], ["truck", -130, 19.5, 0.48], ["buggy", 25, 10.5, 0.60], ["buggy", -45, 11.5, 0.60]], "wide": 34.0, "shift": [-4.5, 0.0], "slow": 0.35},
		5: {"foes": [["truck", 125, 19.0, 0.48], ["truck", -130, 19.5, 0.48], ["buggy", 25, 10.5, 0.60], ["buggy", -45, 11.5, 0.60]], "refill": [["truck"], 2, 19.0, 0.48], "wide": 34.0, "shift": [-4.0, 0.0], "slow": 0.72},
		6: {"foes": [["truck", 115, 19.0, 0.48], ["truck", -120, 19.5, 0.48], ["truck", 175, 21.0, 0.48], ["buggy", 20, 10.5, 0.60], ["buggy", -40, 11.5, 0.60]], "wide": 36.0, "shift": [-5.5, 0.0], "slow": 0.38},
	},
}


# A desert with nothing standing on it.
class BareWorld:
	extends World
	var ground: ShaderMaterial

	func _create_ground(cx: int, cz: int) -> MeshInstance3D:
		var node := super(cx, cz)
		node.material_override = ground
		return node

	func _place_depot(_chunk: ChunkData, _x: float, _z: float) -> void:
		pass

	func _place_drift_gate(_chunk: ChunkData, _x: float, _z: float, _chance: float) -> void:
		pass

	func _place_ruins(_chunk: ChunkData, _x: float, _z: float, _facing: float, _rng: SimMath.SeededRng) -> bool:
		return false

	func _place_outposts(_chunk: ChunkData, _x: float, _z: float) -> void:
		pass

	func _place_chunk_scraps(_chunk: ChunkData, _ox: float, _oz: float, _has: bool, _x: float, _z: float, _facing: float, _features: Array[Dictionary], _rng: SimMath.SeededRng) -> void:
		pass

	func _place_stack(_chunk: ChunkData, _parts: Array, _footprint: float, _x: float, _z: float, _yaw: float, _rng: SimMath.SeededRng) -> bool:
		return false

	func _place(_chunk: ChunkData, _name: String, _x: float, _z: float, _yaw: float, _rng: SimMath.SeededRng, _is_stack: bool = false, _scale: float = 1.0, _y: float = 0.0, _group: Array = [], _fixed: float = 0.0) -> bool:
		return false


# Smoke system for the studio: drops opaque grey death-smoke puffs and heavy
# soot balls so weapons, flames, plows, and blasts stay crisp and readable.
class StudioSmoke:
	extends SmokeSystem
	var keep_fire_puffs := false
	var kill_spots := PackedVector2Array()

	func emit_kill_puffs(x: float, _y: float, z: float, _vx: float, _vz: float, _radius: float, _puff_count: int) -> void:
		kill_spots.append(Vector2(x, z))

	func emit_fireball_puffs(x: float, y: float, z: float, radius: float) -> void:
		if not keep_fire_puffs:
			return
		# Crisp compact orange fire core only (no giant grey soot cloud).
		for i in 3:
			var a := float(i) * TAU / 3.0 + randf() * 0.5
			var dist := radius * 0.22
			emit(
				PUFF_FIRE,
				x + cos(a) * dist, y + 0.3, z + sin(a) * dist,
				cos(a) * 2.2, 2.2, sin(a) * 2.2,
				maxf(0.55, radius * 0.24), 0.7, 0.35, 0.85, 0.9,
			)


# Raiders come only from the clip.
class QuietSpawner:
	extends EnemySystem.Spawner

	func update(_dt: float, _time: float, _car: CarBody, _enemies: EnemySystem) -> void:
		pass


var _main: Node
var _studio_smoke: StudioSmoke
var _out := ""
var _draft := false
var _floor := ShaderMaterial.new()
var _clay := ShaderMaterial.new()
var _fade := ShaderMaterial.new()
var _now := 0.0

# Studio props: unupgraded ghost baseline car + subtle ring/shield/pulse accents.
var _ghost_car: CarBody
var _ghost_model: CarModel
var _ghost_active := false
var _ghost_smoke := false
var _ghost_smoke_life_scale := 1.0
var _ghost_smoke_rate_scale := 1.0
var _ghost_smoke_size_scale := 1.0
var _ghost_smoke_spread_scale := 1.0
var _ghost_smoke_acc := [0.0, 0.0]
var _ghost_prev_wheel := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

var _accent_ring: MeshInstance3D
var _accent_ring_mat: StandardMaterial3D
var _shield_dome: MeshInstance3D
var _shield_mat: StandardMaterial3D
var _shield_flash := 0.0
var _pulse_rings: Array[Dictionary] = [] # [{mesh, mat, age, max_age, start_r, end_r}]
var _default_net_mat: BaseMaterial3D
var _acid_net_mat: StandardMaterial3D
var _prev_hp := 100.0
var _prev_scrap := 0.0
var _prev_kills := 0
var _prev_shatters := 0
var _sifter_sparks: Array[Dictionary] = [] # [{mesh, x, y, z, vx, vy, vz, age, max_age}]


var _clips: Dictionary = {}
var _weapon_tier_ids: Array[String] = []


func _build_clips() -> void:
	_clips.clear()
	_weapon_tier_ids.clear()
	for id: String in CLIPS:
		_clips[id] = CLIPS[id]
	for w: String in WEAPON_TIER_OVERRIDES:
		var tiers: Dictionary = WEAPON_TIER_OVERRIDES[w]
		for tier: int in tiers:
			var cfg: Dictionary = CLIPS[w].duplicate(true)
			cfg["levels"][w] = tier
			cfg["seed_id"] = w
			var over: Dictionary = tiers[tier]
			for k: String in over:
				cfg[k] = over[k]
			var tid := "%s_t%d" % [w, tier]
			_clips[tid] = cfg
			_weapon_tier_ids.append(tid)


func _expand_targets(args: Array) -> Array[String]:
	var out: Array[String] = []
	if args.is_empty():
		for k: String in _clips:
			out.append(k)
		return out
	for raw in args:
		var token := String(raw)
		if token == "weapon_tiers":
			out.append_array(_weapon_tier_ids)
		elif token.ends_with("_tiers"):
			var w := token.trim_suffix("_tiers")
			for tier in range(2, Upgrades.WEAPON_TIERS + 1):
				out.append("%s_t%d" % [w, tier])
		else:
			out.append(token)
	return out


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_build_clips()
	var args := Array(OS.get_cmdline_user_args())
	_draft = not args.is_empty() and args[0] == "draft"
	if _draft:
		args.pop_front()
	_out = args.pop_front()
	root.size = SIZE / 2 if _draft else SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_4X
	Input.emulate_touch_from_mouse = false
	_build_set()
	for i in 6:
		await process_frame
	_main.set_process(false)
	for id: String in _expand_targets(args):
		await _film(id)
	quit()


func _build_set() -> void:
	_main = preload("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_floor.shader = preload("res://tools/recording/floor.gdshader")
	_clay.shader = preload("res://tools/recording/clay.gdshader")
	_fade.shader = preload("res://tools/recording/fade.gdshader")

	# Move HUD offscreen.
	var elsewhere := SubViewport.new()
	root.add_child(elsewhere)
	_main._hud.process_mode = Node.PROCESS_MODE_DISABLED
	for layer: Node in _main._hud.find_children("*", "CanvasLayer", true, false) + [_main._hud]:
		if layer is CanvasLayer:
			layer.custom_viewport = elsewhere

	var bare := BareWorld.new()
	bare.ground = _floor
	var old_world: World = _main._world
	_main.add_child(bare)
	bare.setup(old_world._material, old_world._ground_material)
	_main._world = bare
	old_world.queue_free()

	# Swap SmokeSystem for StudioSmoke so grey death-smoke never buries effects.
	_studio_smoke = StudioSmoke.new()
	var old_smoke: SmokeSystem = _main._smoke
	_main.add_child(_studio_smoke)
	_studio_smoke.setup(PAPER, 9000.0, 10000.0, -_main._sun.global_transform.basis.z)
	_main._smoke = _studio_smoke
	old_smoke.queue_free()

	_main._rails.visible = false
	_main._spawner = QuietSpawner.new()

	_paint_grey(_main._enemies._batch_nodes)
	_paint_grey(_main._enemies._wreck_batch_nodes)
	_paint_grey([_main._enemies._riders.node, _main._enemies._legs.node, _main._enemies._arms.node])
	for kind: String in _main._enemies.specs:
		_main._enemies.specs[kind].scrap = 0.0

	var env: Environment = _main._env
	env.background_color = PAPER
	env.fog_enabled = false
	env.glow_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_color = Color(0.95, 0.94, 0.92)
	env.ambient_light_energy = 0.72
	var sun: DirectionalLight3D = _main._sun
	sun.light_color = Color(1.0, 0.98, 0.94)
	sun.light_energy = 0.80
	sun.light_angular_distance = 2.2
	sun.directional_shadow_max_distance = 260.0
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)

	# Rich sculpted white smoke against the warm-paper floor.
	_studio_smoke._look_colors[SmokeSystem.PUFF_WHITE] = Color(1.0, 1.0, 1.0)
	_studio_smoke._look_colors[SmokeSystem.PUFF_SOOT] = Color(0.76, 0.76, 0.79)
	_studio_smoke._look_colors[SmokeSystem.PUFF_DUST] = Color(0.88, 0.86, 0.82)
	for mmi: MultiMeshInstance3D in [_studio_smoke._dense_mmi, _studio_smoke._dust_mmi]:
		mmi.material_override.set_shader_parameter("fog_range", Vector2(9000.0, 10000.0))
	_studio_smoke._dust_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_studio_smoke._dense_mat.set_shader_parameter("rim_color", Color.WHITE)
	_studio_smoke._dense_mat.set_shader_parameter("shade_tint", Vector3(0.70, 0.71, 0.77))

	var bolts: BaseMaterial3D = _main._combat._bolt_batch.node.material_override.duplicate()
	bolts.no_depth_test = true
	bolts.render_priority = 10
	_main._combat._bolt_batch.node.material_override = bolts
	_main._car_model._material.next_pass.set_shader_parameter("veil_color", Color(0.93, 0.45, 0.32, 0.45))
	_main._tracks._mat.set_shader_parameter("mark_color", Color(0.45, 0.44, 0.46, 0.48))
	_main._enemy_tracks._mat.set_shader_parameter("mark_color", Color(0.55, 0.54, 0.56, 0.22))

	# Acid Web green net material override (for evo_net only).
	_default_net_mat = _main._combat._net_cord_batch.node.material_override
	_acid_net_mat = _default_net_mat.duplicate()
	_acid_net_mat.albedo_color = Color(0.32, 0.94, 0.22)
	_acid_net_mat.emission_enabled = true
	_acid_net_mat.emission = Color(0.24, 0.78, 0.16)
	_acid_net_mat.emission_energy_multiplier = 0.55

	# Build ghost baseline car (translucent neutral grey unupgraded car).
	_ghost_car = CarBody.new()
	_ghost_model = CarModel.new()
	var ghost_mat := StandardMaterial3D.new()
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.albedo_color = Color(0.52, 0.53, 0.56, 0.55)
	ghost_mat.roughness = 0.9
	ghost_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_ghost_model.build(ghost_mat)
	_ghost_model._material = ghost_mat
	for child: Node in _ghost_model.find_children("*", "MeshInstance3D", true, false):
		if child is MeshInstance3D:
			child.material_override = ghost_mat
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost_model.visible = false
	_main.add_child(_ghost_model)

	# Reference ring (for overbore / magnet radius cues).
	var ref_torus := TorusMesh.new()
	ref_torus.inner_radius = 0.96
	ref_torus.outer_radius = 1.00
	ref_torus.rings = 48
	ref_torus.ring_segments = 8
	_accent_ring_mat = StandardMaterial3D.new()
	_accent_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_accent_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_accent_ring_mat.albedo_color = Color(0.35, 0.36, 0.40, 0.42)
	_accent_ring_mat.render_priority = 15
	_accent_ring = MeshInstance3D.new()
	_accent_ring.mesh = ref_torus
	_accent_ring.material_override = _accent_ring_mat
	_accent_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_accent_ring.visible = false
	_main.add_child(_accent_ring)

	# Translucent shield shell around the car (for armor clip).
	var dome := SphereMesh.new()
	dome.radius = 2.8
	dome.height = 3.2
	dome.radial_segments = 24
	dome.rings = 12
	_shield_mat = StandardMaterial3D.new()
	_shield_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shield_mat.cull_mode = BaseMaterial3D.CULL_BACK
	_shield_mat.albedo_color = Color(0.95, 0.68, 0.24, 0.22)
	_shield_mat.render_priority = 18
	_shield_dome = MeshInstance3D.new()
	_shield_dome.mesh = dome
	_shield_dome.material_override = _shield_mat
	_shield_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_dome.visible = false
	_main.add_child(_shield_dome)

	var layer := CanvasLayer.new()
	layer.layer = 120
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.material = _fade
	layer.add_child(veil)
	root.add_child(layer)


func _paint_grey(nodes: Array) -> void:
	for node: MultiMeshInstance3D in nodes:
		var veil := node.material_override.next_pass if not _main._enemies._wreck_batch_nodes.has(node) else null
		var own := _clay
		if veil != null:
			own = _clay.duplicate()
			own.next_pass = veil
		node.material_override = own


func _clear_studio_fx() -> void:
	for r in _pulse_rings:
		(r["mesh"] as Node).queue_free()
	_pulse_rings.clear()
	for sp in _sifter_sparks:
		(sp["mesh"] as Node).queue_free()
	_sifter_sparks.clear()
	_shield_flash = 0.0
	_accent_ring.visible = false
	_shield_dome.visible = false


func _spawn_studio_ring(x: float, z: float, start_r: float, end_r: float, col: Color, max_age: float = 0.55) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.06
	torus.rings = 36
	torus.ring_segments = 10
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mat.render_priority = 22
	var m := MeshInstance3D.new()
	m.mesh = torus
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(x, DesertTerrain.ground_height(x, z) + 0.65, -z)
	m.scale = Vector3(start_r, 1.8, start_r)
	_main.add_child(m)
	_pulse_rings.append({"mesh": m, "mat": mat, "age": 0.0, "max_age": max_age, "start_r": start_r, "end_r": end_r, "col": col})


func _spawn_sifter_sparks(x: float, z: float) -> void:
	var hex := CylinderMesh.new()
	hex.top_radius = 0.36
	hex.bottom_radius = 0.36
	hex.height = 0.22
	hex.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#ffcf33")
	mat.render_priority = 21
	for i in 5:
		var a := float(i) * TAU / 5.0 + randf() * 0.4
		var m := MeshInstance3D.new()
		m.mesh = hex
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var y := DesertTerrain.ground_height(x, z) + 1.5
		m.position = Vector3(x, y, -z)
		_main.add_child(m)
		_sifter_sparks.append({
			"mesh": m, "x": x, "y": y, "z": z,
			"vx": cos(a) * randf_range(3.0, 5.5), "vy": randf_range(5.0, 8.5), "vz": sin(a) * randf_range(3.0, 5.5),
			"age": 0.0, "max_age": 0.65,
		})


func _step_studio_fx(dt: float) -> void:
	for i in range(_pulse_rings.size() - 1, -1, -1):
		var r: Dictionary = _pulse_rings[i]
		r["age"] = float(r["age"]) + dt
		var t := float(r["age"]) / float(r["max_age"])
		if t >= 1.0:
			(r["mesh"] as Node).queue_free()
			_pulse_rings.remove_at(i)
			continue
		var eased := 1.0 - (1.0 - t) * (1.0 - t)
		var rad := lerpf(float(r["start_r"]), float(r["end_r"]), eased)
		var m: MeshInstance3D = r["mesh"]
		m.scale = Vector3(rad, 1.8 * (1.0 - 0.5 * t), rad)
		var c: Color = r["col"]
		(r["mat"] as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, c.a * (1.0 - t))

	for i in range(_sifter_sparks.size() - 1, -1, -1):
		var sp: Dictionary = _sifter_sparks[i]
		sp["age"] = float(sp["age"]) + dt
		var t := float(sp["age"]) / float(sp["max_age"])
		if t >= 1.0:
			(sp["mesh"] as Node).queue_free()
			_sifter_sparks.remove_at(i)
			continue
		sp["x"] = float(sp["x"]) + float(sp["vx"]) * dt
		sp["z"] = float(sp["z"]) + float(sp["vz"]) * dt
		sp["vy"] = float(sp["vy"]) - 14.0 * dt
		sp["y"] = maxf(DesertTerrain.ground_height(float(sp["x"]), float(sp["z"])) + 0.3, float(sp["y"]) + float(sp["vy"]) * dt)
		var m: MeshInstance3D = sp["mesh"]
		m.position = Vector3(float(sp["x"]), float(sp["y"]), -float(sp["z"]))
		m.rotation.y += 6.0 * dt
		m.scale = Vector3.ONE * (1.0 - 0.65 * t)


func _start(id: String) -> void:
	var clip: Dictionary = _clips[id]
	var luck := hash(String(clip.get("seed_id", id))) + int(clip.get("seed", 0))
	seed(luck)
	_clear_studio_fx()
	_main._start_run()
	seed(luck)
	var levels: Dictionary = clip["levels"]
	for k: String in levels:
		_main._levels[k] = levels[k]
	var fire := bool(clip.get("fire", false))
	_studio_smoke.keep_fire_puffs = fire
	_studio_smoke._look_colors[SmokeSystem.PUFF_FIRE] = Color(1.0, 0.55, 0.14) if fire else Color(0.76, 0.76, 0.79)
	var show_blasts := fire or bool(clip.get("shatter_ring", false))
	_main._effects._blast_batch.node.layers = 1 if fire else 0
	_main._effects._ring_batch.node.layers = 1 if show_blasts else 0
	_studio_smoke.sync_mix_tables()

	# Acid Web net tint vs standard brown rope.
	var acid_net := bool(clip.get("acid_net", false))
	_main._combat._net_cord_batch.node.material_override = _acid_net_mat if acid_net else _default_net_mat
	_main._combat._net_knot_batch.node.material_override = _acid_net_mat if acid_net else _default_net_mat

	var crates := 1 if clip.has("crates") else 0
	for batch: SimMath.InstanceBatch in [_main._combat._repair_batch, _main._combat._repair_halo_batch, _main._combat._repair_beacon_batch]:
		batch.node.layers = crates
	_main._stats = Upgrades.derive_stats(_main._levels)
	Upgrades.apply_to_car(_main._car, _main._stats)
	_main._sync_car_attachments()
	_main._hp = _main._stats.max_hp * float(clip.get("hurt", 1.0))
	_prev_hp = _main._hp
	_prev_scrap = 0.0
	_prev_kills = 0
	_prev_shatters = 0
	_main._next_crate = 1e9
	_main._nitro_tanks = 6
	_studio_smoke.kill_spots.clear()

	var car: CarBody = _main._car
	car.vz = float(clip.get("speed", 0.0))
	var heat := float(clip.get("heat", 0.0))
	car.rear_tyre_temp = heat
	car._rear_bulk = heat * 0.9
	car._rear_soak = heat * 0.8

	# Setup ghost baseline car when requested.
	_ghost_active = clip.has("ghost")
	_ghost_model.visible = _ghost_active
	if _ghost_active:
		var g: Dictionary = clip["ghost"]
		var off: Array = g.get("offset", [0.0, -5.0])
		_ghost_car.reset()
		Upgrades.apply_to_car(_ghost_car, Upgrades.derive_stats({}))
		_ghost_car.x = car.x + float(off[1])
		_ghost_car.z = car.z + float(off[0])
		_ghost_car.heading = car.heading
		_ghost_car.vz = float(clip.get("speed", 0.0))
		_ghost_car.rear_tyre_temp = heat
		_ghost_car._rear_bulk = heat * 0.9
		_ghost_car._rear_soak = heat * 0.8
		_ghost_smoke = bool(g.get("smoke", false))
		_ghost_smoke_life_scale = float(g.get("smoke_life_scale", 1.0))
		_ghost_smoke_rate_scale = float(g.get("smoke_rate_scale", 1.0))
		_ghost_smoke_size_scale = float(g.get("smoke_size_scale", 1.0))
		_ghost_smoke_spread_scale = float(g.get("smoke_spread_scale", 1.0))
		_ghost_smoke_acc = [0.0, 0.0]
		_ghost_prev_wheel = PackedFloat32Array([_ghost_car.x, _ghost_car.z, _ghost_car.x, _ghost_car.z])
		_ghost_model.sync_attachments(false, false, false)

	_shield_dome.visible = bool(clip.get("armor_shield", false))

	for foe: Array in clip.get("foes", []):
		_spawn(foe[0], deg_to_rad(float(foe[1])), float(foe[2]), float(foe[3]))
	match clip.get("scrap", ""):
		"ring":
			for i in 26:
				var spot := Vector2.from_angle(float(i) * 2.4) * (4.0 + 3.8 * sqrt(float(i)))
				_main._combat.place_pickup("scrap", spot.x, spot.y + 11.0, 1.0)
		"line":
			for i in 12:
				_main._combat.place_pickup("scrap", 0.0, 6.0 + 2.8 * float(i), 1.0)
	for spot: Array in clip.get("crates", []):
		_main._combat.place_pickup("repair", float(spot[1]), float(spot[0]), 35.0)
	_now = 0.0


func _spawn(kind: String, bearing: float, metres: float, health: float) -> void:
	var car: CarBody = _main._car
	var a := car.heading + bearing
	_main._enemies.spawn(kind, car.x + sin(a) * metres, car.z + cos(a) * metres, health, a + PI)


func _active_keys(clip: Dictionary) -> String:
	var down := ""
	for span: Array in clip["keys"]:
		if _now >= float(span[0]) and _now < float(span[1]):
			down += String(span[2])
	return down


func _press(down: String) -> void:
	for letter: String in KEYS:
		var held := down.contains(letter)
		if Input.is_key_pressed(KEYS[letter]) != held:
			var event := InputEventKey.new()
			event.keycode = KEYS[letter]
			event.physical_keycode = KEYS[letter]
			event.pressed = held
			Input.parse_input_event(event)
	Input.flush_buffered_events()


func _step_ghost(dt: float, down: String) -> void:
	if not _ghost_active:
		return
	var throttle := 1.0 if down.contains("W") else 0.0
	var brake := 1.0 if down.contains("S") else 0.0
	var steer := (1.0 if down.contains("D") else 0.0) - (1.0 if down.contains("A") else 0.0)
	var hb := down.contains("_")
	_ghost_car.step(dt, throttle, brake, steer, hb, 0.0, 0.0, 1.0 if hb else 0.0)
	var gh := DesertTerrain.ground_height(_ghost_car.x, _ghost_car.z)
	_ghost_model.update_visuals(_ghost_car, gh, 0.0, 0.0, hb, 0.0, 0.0, _main._clock, dt)

	if _ghost_smoke:
		var fx := sin(_ghost_car.heading)
		var fz := cos(_ghost_car.heading)
		var rear_int: float = _ghost_car.smoke_intensity()
		for k in 2:
			var side := -CarBody.HALF_TRACK if k == 0 else CarBody.HALF_TRACK
			var wx := _ghost_car.x - fx * CarBody.AXLE_REAR + fz * side
			var wz := _ghost_car.z - fz * CarBody.AXLE_REAR - fx * side
			if rear_int > 0.04:
				_ghost_smoke_acc[k] += DevTuning.smoke_puffs_per_second * rear_int * _ghost_smoke_rate_scale * dt
				var n := int(floor(_ghost_smoke_acc[k]))
				_ghost_smoke_acc[k] -= float(n)
				var ramp := SimMath.saturate(rear_int / DevTuning.smoke_max_intensity())
				var size_scale := lerpf(DevTuning.smoke_min_size_scale, DevTuning.smoke_max_size_scale(), ramp * sqrt(ramp)) * _ghost_smoke_size_scale
				var puff_density := lerpf(DevTuning.smoke_min_density_scale, 1.0, ramp)
				var life_scale := lerpf(DevTuning.smoke_min_life_scale, 1.0, ramp)
				for i in n:
					var frac := (float(i) + randf()) / float(n)
					var sx := lerpf(_ghost_prev_wheel[k * 2], wx, frac)
					var sz := lerpf(_ghost_prev_wheel[k * 2 + 1], wz, frac)
					_studio_smoke.emit(
						SmokeSystem.PUFF_WHITE,
						sx, DesertTerrain.ground_height(sx, sz) + 0.35, sz,
						_ghost_car.vx * DevTuning.smoke_carry - fx * DevTuning.smoke_fling + SimMath.rand_signed(0.4),
						randf_range(0.9, 2.2),
						_ghost_car.vz * DevTuning.smoke_carry - fz * DevTuning.smoke_fling + SimMath.rand_signed(0.4),
						randf_range(0.65, 0.90) * size_scale,
						DevTuning.smoke_growth * size_scale * _ghost_smoke_spread_scale * randf_range(0.85, 1.15),
						DevTuning.smoke_life_seconds * life_scale * _ghost_smoke_life_scale * randf_range(0.8, 1.2),
						0.85 * puff_density, 0.0,
					)
			_ghost_prev_wheel[k * 2] = wx
			_ghost_prev_wheel[k * 2 + 1] = wz


func _update_studio_props(clip: Dictionary, dt: float) -> void:
	var car: CarBody = _main._car
	var cy := DesertTerrain.ground_height(car.x, car.z)

	# Armor shield dome flashes amber on impact.
	if bool(clip.get("armor_shield", false)):
		if _main._hp < _prev_hp - 0.1:
			_shield_flash = 1.0
			_spawn_studio_ring(car.x, car.z, 2.2, 5.2, Color(0.95, 0.66, 0.18, 0.90), 0.45)
			_main._hp = _main._stats.max_hp
		_prev_hp = _main._hp
		_shield_flash = maxf(0.0, _shield_flash - dt * 2.8)
		_shield_dome.visible = true
		_shield_dome.position = Vector3(car.x, cy + 0.9, -car.z)
		_shield_dome.rotation.y = -car.heading
		_shield_mat.albedo_color = Color(0.96, 0.68, 0.22, 0.20 + 0.38 * _shield_flash)

	# Sifter golden starburst on every scrap pickup.
	if bool(clip.get("sifter_burst", false)):
		if _main._scrap > _prev_scrap + 0.01:
			_spawn_sifter_sparks(car.x, car.z)
			_spawn_studio_ring(car.x, car.z, 1.4, 4.2, Color(1.0, 0.80, 0.18, 0.85), 0.40)
		_prev_scrap = _main._scrap

	# Patch green repair ring on crate pickup.
	if bool(clip.get("patch_ring", false)):
		if _main._hp > _prev_hp + 1.0:
			_spawn_studio_ring(car.x, car.z, 1.6, 6.2, Color(0.18, 0.88, 0.40, 0.92), 0.65)
		_prev_hp = _main._hp

	# Overbore reference ring (base tier-4 saw orbit vs enlarged overbore orbit).
	if bool(clip.get("overbore_ring", false)):
		_accent_ring.visible = true
		_accent_ring.position = Vector3(car.x, cy + 0.55, -car.z)
		var base_r: float = float(Upgrades.SAW_ORBIT[4])
		_accent_ring.scale = Vector3(base_r, 1.0, base_r)
		_accent_ring_mat.albedo_color = Color(0.32, 0.34, 0.38, 0.42)
	elif bool(clip.get("magnet_ring", false)):
		_accent_ring.visible = true
		_accent_ring.position = Vector3(car.x, cy + 0.35, -car.z)
		var r: float = float(_main._stats.magnet_radius) * 0.55
		_accent_ring.scale = Vector3(r, 1.0, r)
		_accent_ring_mat.albedo_color = Color(0.95, 0.76, 0.18, 0.30)

	# Acid Web: visibly coat netted raiders with toxic green clumps & fizz ring.
	if bool(clip.get("acid_net", false)):
		for e: EnemySystem.Enemy in _main._enemies.active:
			if e.net_timer > 0.0:
				e.toxic_timer = maxf(e.toxic_timer, 0.5)
		for spot in _studio_smoke.kill_spots:
			_spawn_studio_ring(spot.x, spot.y, 1.0, 4.0, Color(0.36, 0.90, 0.22, 0.88), 0.45)

	# Toxic Smoke: vivid green kill pulse when a corroded raider drops outside the cloud.
	if bool(clip.get("toxic_ring", false)):
		for spot in _studio_smoke.kill_spots:
			_spawn_studio_ring(spot.x, spot.y, 1.0, 4.5, Color(0.40, 0.86, 0.24, 0.90), 0.50)

	# Frost Smoke: crisp icy-cyan shatter ring whenever a frozen raider shatters.
	if bool(clip.get("shatter_ring", false)):
		for spot in _studio_smoke.kill_spots:
			_spawn_studio_ring(spot.x, spot.y, 1.2, 5.2, Color(0.34, 0.84, 1.0, 0.92), 0.55)

	_studio_smoke.kill_spots.clear()
	_prev_kills = _main._kills


func _play(clip: Dictionary, seconds: float) -> void:
	var steps := maxi(1, ceili(seconds / STEP))
	var dt := seconds / float(steps)
	for i in steps:
		_now += dt
		if clip.has("heat_at") and _now >= float(clip["heat_at"]) and _main._car.rear_tyre_temp < 0.9:
			_main._car.rear_tyre_temp = 1.0
			_main._car._rear_bulk = 0.9
			_main._car._rear_soak = 0.8
		var down := _active_keys(clip)
		_press(down)
		if clip.has("refill"):
			var refill: Array = clip["refill"]
			while _main._enemies.active.size() < int(refill[1]):
				var from := deg_to_rad(float(refill[4]) + randf_range(-14.0, 14.0)) if refill.size() > 4 else randf() * TAU
				_spawn(refill[0][randi() % refill[0].size()], from, float(refill[2]) * randf_range(0.9, 1.3), float(refill[3]) if refill.size() > 3 else 1.0)
		if not clip.has("hurt") and not bool(clip.get("armor_shield", false)):
			_main._hp = _main._stats.max_hp
		if not bool(clip.get("sifter_burst", false)):
			_main._scrap = 0.0
		_main._clock += dt
		_main._simulate(dt)
		_step_ghost(dt, down)
		_update_studio_props(clip, dt)
		_step_studio_fx(dt)
		_main._gibs.clear()


func _rehearse(id: String, frames: int) -> PackedVector2Array:
	var clip: Dictionary = _clips[id]
	_start(id)
	_play(clip, float(clip.get("lead", 0.5)))
	var halves := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
	for frame in frames:
		_play(clip, float(clip.get("slow", 1.0)) / FPS)
		var px: float = (_main._car.x + _ghost_car.x) * 0.5 if _ghost_active else _main._car.x
		var pz: float = (_main._car.z + _ghost_car.z) * 0.5 if _ghost_active else _main._car.z
		halves[0 if frame * 2 < frames else 1] += Vector2(px, pz) / (frames * 0.5)
	return halves


func _place_camera(clip: Dictionary, path: PackedVector2Array, share: float) -> void:
	var shift: Array = clip.get("shift", [0.0, 0.0])
	var along := 0.5 if clip.has("still") else (share - 0.25) * 2.0
	var spot := path[0].lerp(path[1], along) + Vector2(float(shift[1]), float(shift[0]))
	spot -= (path[1] - path[0]).normalized() * float(clip.get("cross", 0.0)) * (share - 0.5)
	var look := Vector3(spot.x, DesertTerrain.ground_height(spot.x, spot.y) + 0.6, -spot.y)
	var a := deg_to_rad(float(clip.get("yaw", 30.0)) + 4.0 * (share - 0.5))
	var pitch := deg_to_rad(float(clip.get("pitch", 40.0)))
	var across := tan(deg_to_rad(LENS * 0.5)) * float(SIZE.x) / float(SIZE.y)
	var metres := float(clip["wide"]) * 0.5 / across
	var camera: Camera3D = _main._camera
	camera.fov = LENS
	camera.position = look + Vector3(-sin(a) * cos(pitch), sin(pitch), cos(a) * cos(pitch)) * metres
	camera.look_at(look, Vector3.UP)
	SimMath.update_view(camera)
	_main._enemies.render_all(_main._clock)
	_main._combat.render_all(_main._clock)


func _film(id: String) -> void:
	var clip: Dictionary = _clips[id]
	var folder := "%s/%s" % [_out, id]
	DirAccess.make_dir_recursive_absolute(folder)
	var frames := roundi(SECONDS * FPS)
	var blend := 0 if _draft else BLEND_FRAMES
	# Frame 0 opens cleanly mid-action; the gentle cross-dissolve wraps later
	# at slightly different offsets per card so a row never dissolves in unison.
	var base_id := String(clip.get("seed_id", id))
	var opening := blend + 4 * (CLIPS.keys().find(base_id) % 5)
	RenderingServer.render_loop_enabled = false
	var path := _rehearse(id, frames)
	_start(id)
	_play(clip, float(clip.get("lead", 0.5)))

	var head_tex: Array[ImageTexture] = []
	head_tex.resize(blend)
	var total := frames + blend
	for frame in total:
		_play(clip, float(clip.get("slow", 1.0)) / FPS)
		_place_camera(clip, path, float(frame) / float(frames))
		if _draft and frame % 14 != 7:
			await process_frame
			continue
		if frame >= frames:
			var bi := frame - frames
			_fade.set_shader_parameter("other", head_tex[bi])
			_fade.set_shader_parameter("gone", smoothstep(0.0, 1.0, float(bi + 1) / float(blend + 1)))
		else:
			_fade.set_shader_parameter("gone", 0.0)
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if frame < blend:
			head_tex[frame] = ImageTexture.create_from_image(img)
		else:
			var slot := (frame - frames) if frame >= frames else frame
			img.save_png("%s/%04d.png" % [folder, posmod(slot - opening, frames)])
		RenderingServer.render_loop_enabled = not _draft
	_fade.set_shader_parameter("gone", 0.0)
	print("filmed ", id, " kills ", _main._kills)
