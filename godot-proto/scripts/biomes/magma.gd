class_name BiomeMagma
extends Biome

# The Magma. Brief: design/biomes/magma.md.


func _init() -> void:
	id = "magma"
	title = "Magma"
	underground = true

	scatter = [
		["rockA", 4.0], ["rockB", 4.0], ["spire", 2.0], ["cactus", 3.0], ["deadTree", 2.0], ["wreck", 0.6],
	]
	scatter_min = 1
	scatter_max = 3
	pebbles = 12
	shrubs = 6
	ruins_chance = 0.02
	open_half_width = 150.0
