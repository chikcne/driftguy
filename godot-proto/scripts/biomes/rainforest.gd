class_name BiomeRainforest
extends Biome

# The Rainforest. Brief: design/biomes/rainforest.md.


func _init() -> void:
	id = "rainforest"
	title = "Rainforest"
	underground = false

	# Thick with trees and broadleaf plants that a car can plough down, between
	# giant trees it cannot.
	scatter = [
		["deadTree", 7.0], ["cactus", 6.0], ["spire", 1.2], ["rockA", 2.0], ["rockB", 2.0], ["wreck", 0.5],
	]
	scatter_min = 5
	scatter_max = 9
	pebbles = 8
	shrubs = 10
	# Undergrowth the car shreds its way through, at a small cost in speed.
	brush = 70
	ruins_chance = 0.03
	gate_chance = 0.1
