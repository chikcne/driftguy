class_name BiomeHell
extends Biome

# The Hell. Brief: design/biomes/hell.md.


# --- Raiders, hazards and the nemesis ---


func raiders() -> void:
	# The boss at the end of Hell's path. Killing it wins the run. A
	# placeholder until Hell has its own: an Elder Worm twice the size.
	final_boss = {
		"name": "The Last Thing",
		"of": "elderworm",
		"scale": 2.0,
		"hp": 40.0,
		"damage": 3.0,
		"tint": Color(1.0, 0.45, 0.35),
	}


func _init() -> void:
	id = "hell"
	title = "Hell"
	underground = true

	# An open basin with no walls until the Throat, where slag banks close in
	# on the way to the Terminus.
	scatter = [
		["rockA", 4.0], ["rockB", 3.0], ["cactus", 3.5], ["wreck", 2.5], ["deadTree", 1.5],
		["spire", 1.2], ["tireStack", 0.6], ["wall", 0.5], ["pylon", 0.3],
	]
	scatter_min = 1
	scatter_max = 3
	pebbles = 10
	shrubs = 8
	ruins_chance = 0.04
	path_half_width = 6.0
	# Lanterns down the Slag Road, on alternate sides.
	features = [{"prop": "pylon", "every": 90.0, "first": 45.0, "across": 8.0, "alternate": true}]


func open_half_width_at(into: float) -> float:
	if into < THROAT_FROM:
		return 0.0
	return lerpf(THROAT_MOUTH, THROAT_NECK, clampf((into - THROAT_FROM) / THROAT_LENGTH, 0.0, 1.0))


const THROAT_FROM := 15000.0
const THROAT_LENGTH := 6000.0
const THROAT_MOUTH := 120.0 # half widths
const THROAT_NECK := 35.0
