class_name BiomePlains
extends Biome

# The Plains. Brief: design/biomes/plains.md.


func _init() -> void:
	id = "plains"
	title = "Plains"
	underground = false

	# Open ground: few obstacles, a lot of grass.
	scatter = [
		["rockA", 3.0], ["rockB", 2.0], ["deadTree", 3.0], ["cactus", 2.0],
		["wreck", 1.0], ["pylon", 0.6], ["tireStack", 0.5],
	]
	scatter_min = 0
	scatter_max = 1
	pebbles = 8
	shrubs = 14
	ruins_chance = 0.04
	gate_chance = 0.08
	# Long sweepers: nothing tighter than about 350 m.
	path_sweep = 2.0
