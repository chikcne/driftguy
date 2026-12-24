class_name BiomeUrban
extends Biome

# The Urban. Brief: design/biomes/urban.md.


func _init() -> void:
	id = "urban"
	title = "Urban"
	underground = false

	# Built up almost solid: the streets are the only way through.
	scatter = [
		["rockA", 3.0], ["rockB", 3.0], ["cactus", 1.5], ["deadTree", 2.5],
		["wreck", 3.0], ["tireStack", 1.0], ["wall", 1.5],
	]
	scatter_min = 0
	scatter_max = 2
	scatter_scale = 0.7
	pebbles = 8
	shrubs = 3
	ruins_chance = 0.0
	gate_chance = 0.05
	path_half_width = 8.0
	path_paved = 1.0
	path_wrecks_per_km = 6.0
	# Every block between the streets is solid, with flat sides: one building
	# to each 8 m cell of it. The path cuts its own way through.
	solid_mask = true
	wall_cell = 8.0
	walls_flat = true
	wall_prop = "spire"
	wall_scale = Vector2(1.15, 0.75)
	gates_between_obstacles = false


func solid_at(x: float, z: float) -> bool:
	if _grid == Vector3.ZERO:
		_grid = streets()
	# Walls stand back from the kerb by half a cell, so none overhangs a road.
	return StreetGrid.in_block(_grid, street_origin(), x, z, wall_cell * 0.5)


var _grid := Vector3.ZERO
