class_name BiomeSubterranean
extends Biome

# The Subterranean. Brief: design/biomes/subterranean.md.


func _init() -> void:
	id = "subterranean"
	title = "Subterranean"
	underground = true

	# Mine galleries: rock closes in a little way off the path and the track.
	scatter = [
		["rockA", 4.0], ["rockB", 4.0], ["spire", 1.5], ["cactus", 3.0],
		["deadTree", 2.0], ["wreck", 1.0], ["tireStack", 0.6],
	]
	scatter_min = 1
	scatter_max = 3
	pebbles = 12
	shrubs = 10
	ruins_chance = 0.03
	open_half_width = 110.0
