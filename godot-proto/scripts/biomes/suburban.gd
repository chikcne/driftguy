class_name BiomeSuburban
extends Biome

# The Suburban. Brief: design/biomes/suburban.md.


func _init() -> void:
	id = "suburban"
	title = "Suburban"
	underground = false

	# Houses stand loosely on the lots between the streets its look paints.
	scatter = [
		["rockA", 2.0], ["rockB", 2.0], ["cactus", 2.0], ["deadTree", 4.0],
		["wreck", 2.5], ["tireStack", 1.0], ["pylon", 1.0], ["wall", 1.0],
	]
	scatter_min = 1
	scatter_max = 3
	scatter_scale = 0.8
	pebbles = 6
	shrubs = 10
	ruins_chance = 0.0
	gate_chance = 0.08
	path_half_width = 5.5
	path_paved = 1.0
	path_wrecks_per_km = 4.0
	lot_buildings = 0.45
	lot_plot_metres = 24.0
	lot_building_prop = "spire"
	lot_building_scale = Vector2(1.6, 1.5)
	lot_building_radius = 5.4
	opening = BiomeHighway.new()
	opening_metres = 4000.0
