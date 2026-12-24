class_name BiomeSubterranean
extends Biome

# The Subterranean zone: Pit Nine, a worked-out mine. Brief:
# design/biomes/subterranean.md. The pieces are in scripts/biomes/subterranean/:
# MinePlan says where the floor is, MineRock builds the rock.


func _init() -> void:
	id = "subterranean"
	title = "Subterranean"
	underground = true

	# The mine is cut out of solid rock: MinePlan is the mask, and MineRock
	# lays the walls chunk by chunk. Nothing is scattered by the world; what
	# stands in the galleries is set down in lay_out_chunk().
	solid_mask = true
	builds_own_walls = true
	wall_prop = ""
	open_half_width = 0.0
	scatter = []
	scatter_min = 0
	scatter_max = 0
	pebbles = 0
	shrubs = 0
	ruins_chance = 0.0
	gate_chance = 0.0
	gates_between_obstacles = false
	# The path's paint is the running lane: the middle 12 m, kept clear.
	path_half_width = 6.0


func solid_at(x: float, z: float) -> bool:
	MinePlan.ensure()
	return MinePlan.depth(x, z) < 0.0


func lay_out_chunk(layout: ChunkLayout) -> void:
	MineRock.lay_out(layout)
