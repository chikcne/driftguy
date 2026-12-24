class_name BiomeHighway
extends Biome

# The Highway: the first kilometres of the Suburban round, where the dirt path
# becomes a road strewn with wrecks. Not a biome of its own in
# Route.BIOME_ORDER; BiomeSuburban opens on it. Brief: design/biomes/suburban.md.


func _init() -> void:
	id = "highway"
	title = "Highway"
	underground = false

	scatter = [
		["spire", 0.5], ["cactus", 2.0], ["deadTree", 3.0], ["rockA", 2.0], ["rockB", 2.0],
		["wreck", 2.0], ["tireStack", 1.0], ["wall", 0.6],
	]
	scatter_min = 0
	scatter_max = 2
	pebbles = 10
	shrubs = 12
	ruins_chance = 0.03
	gate_chance = 0.1
	path_half_width = 8.4
	path_paved = 1.0
	path_wrecks_per_km = 14.0
