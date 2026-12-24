class_name PlainsScenery
extends RefCounted

# What stands on the Plains (design/biomes/plains.md, section 2).


func set_up(biome: Biome) -> void:
	biome.scatter = [["rockA", 2.0], ["deadTree", 2.0], ["cactus", 3.0], ["wreck", 0.6]]
	biome.scatter_min = 0
	biome.scatter_max = 1
	biome.pebbles = 6
	biome.shrubs = 16
	biome.ruins_chance = 0.0
	biome.gate_chance = 0.05
	biome.path_sweep = 2.0


func update(_dt: float, _ctx: BiomeContext) -> void:
	pass
