class_name Biomes
extends RefCounted

# Hands out the one Biome object for each id in Route.BIOME_ORDER.

static var _by_id := {}


static func named(id: String) -> Biome:
	if _by_id.is_empty():
		_build()
	return _by_id.get(id, _by_id["desert"])


static func at_index(index: int) -> Biome:
	return named(Route.BIOME_ORDER[clampi(index, 0, Route.BIOME_ORDER.size() - 1)])


static func at(x: float, z: float) -> Biome:
	return named(Route.biome_id_at(x, z))


# Every biome, west to east.
static func all() -> Array[Biome]:
	var list: Array[Biome] = []
	for id in Route.BIOME_ORDER:
		list.append(named(id))
	return list


# Puts `biome` in place of the one with its id, for tools/verify_biome.gd.
# Call it before the game is set up: enemy kinds are registered then.
static func replace(biome: Biome) -> void:
	if _by_id.is_empty():
		_build()
	_by_id[biome.id] = biome
	_declare(biome)


static func _build() -> void:
	for biome: Biome in [
		BiomeDesert.new(), BiomePlains.new(), BiomeRainforest.new(), BiomeSuburban.new(),
		BiomeUrban.new(), BiomeSubterranean.new(), BiomeMagma.new(), BiomeHell.new(),
	]:
		_by_id[biome.id] = biome
	for id: String in Route.BIOME_ORDER:
		_declare(_by_id[id])


# Lets the biome say what its raiders are, then fills what it left out with
# the Desert's.
static func _declare(biome: Biome) -> void:
	biome.raiders()
	var desert: Biome = _by_id["desert"]
	if biome.waves.is_empty():
		biome.waves = desert.waves
		biome.waves_loop = desert.waves_loop
	if biome.quotas.is_empty():
		biome.quotas = desert.quotas
	if biome.events.is_empty():
		biome.events = desert.events
	var defaults := biome.default_baseline()
	for stat: String in defaults:
		if not biome.baseline.has(stat):
			biome.baseline[stat] = defaults[stat]
	if biome.nemesis.is_empty():
		biome.nemesis = biome.placeholder_nemesis()
