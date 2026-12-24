class_name Biomes
extends RefCounted

# Hands out the one Biome object for each id in Route.BIOME_ORDER.

static var _by_id := {}


static func named(id: String) -> Biome:
	if _by_id.is_empty():
		for biome: Biome in [
			BiomeDesert.new(), BiomePlains.new(), BiomeRainforest.new(), BiomeSuburban.new(),
			BiomeUrban.new(), BiomeSubterranean.new(), BiomeMagma.new(), BiomeHell.new(),
		]:
			_by_id[biome.id] = biome
	return _by_id.get(id, _by_id["desert"])


static func at_index(index: int) -> Biome:
	return named(Route.BIOME_ORDER[clampi(index, 0, Route.BIOME_ORDER.size() - 1)])


static func at(x: float, z: float) -> Biome:
	return named(Route.biome_id_at(x, z))
