class_name BiomeProps
extends RefCounted

const HALF_PI := PI * 0.5
const BONE := Color(0.82, 0.76, 0.64)
const STEEL := Color(0.3, 0.31, 0.34)
const STEEL_DARK := Color(0.17, 0.18, 0.2)
const LAMP_GLOW := Color(1.0, 0.86, 0.55)

static var _meshes_by_biome: Dictionary = {}


static func meshes_for(biome_id: String) -> Dictionary:
	if not _meshes_by_biome.has(biome_id):
		_meshes_by_biome[biome_id] = _build(biome_id)
	return _meshes_by_biome[biome_id]


static func _build(biome_id: String) -> Dictionary:
	var kit := ModelKit.new()
	match biome_id:
		"plains":
			return _plains(kit)
		"rainforest":
			return _rainforest(kit)
		"highway":
			return _highway(kit)
		"suburban":
			return _suburban(kit)
		"urban":
			return _urban(kit)
		"subterranean":
			return _subterranean(kit)
		"magma":
			return _magma(kit)
		"hell":
			return _hell(kit)
	return {}


static func _self_lit(color: Color, strength: float = 0.8) -> Color:
	return Color(color.r, color.g, color.b, 1.0 - strength)


static func _plains(kit: ModelKit) -> Dictionary:
	var granite := Color(0.62, 0.56, 0.5)
	var granite_light := Color(0.74, 0.69, 0.6)
	var granite_dark := Color(0.46, 0.41, 0.38)
	var straw := Color(0.9, 0.76, 0.4)
	var straw_dark := Color(0.72, 0.6, 0.3)
	var termite_clay := Color(0.72, 0.5, 0.32)
	var termite_mound := kit \
		.cylinder(0.3, 1.15, 2.7, 6, Vector3(0.0, 1.35, 0.0), termite_clay, Vector3(0.0, 0.0, 0.05)) \
		.cylinder(0.2, 0.7, 1.5, 5, Vector3(0.45, 0.75, 0.2), termite_clay.darkened(0.12), Vector3(0.0, 0.6, -0.12)) \
		.cylinder(0.15, 0.5, 1.0, 5, Vector3(-0.4, 0.5, -0.25), termite_clay.lightened(0.1), Vector3(0.0, 0.0, 0.15)) \
		.blob(0.55, Vector3(0.0, -0.4, 0.0), termite_clay.darkened(0.2), Vector3(1.2, 0.6, 1.2), 0.3, 17) \
		.build()
	# Things only the Plains has, set down by PlainsScenery under names of
	# their own. Each is modelled about its own origin, standing on y = 0.
	var timber := Color(0.62, 0.55, 0.45)
	var timber_dark := Color(0.44, 0.38, 0.31)
	var iron := Color(0.56, 0.6, 0.62)
	var bone := Color(0.94, 0.9, 0.8)
	# A length of stock fence, 4 m along X.
	var fence := kit \
		.box(Vector3(0.24, 1.5, 0.24), Vector3(-1.9, 0.75, 0.0), timber_dark) \
		.box(Vector3(0.24, 1.5, 0.24), Vector3(0.0, 0.75, 0.0), timber_dark) \
		.box(Vector3(4.0, 0.16, 0.12), Vector3(0.0, 1.3, 0.0), bone) \
		.box(Vector3(4.0, 0.16, 0.12), Vector3(0.0, 0.85, 0.0), bone) \
		.box(Vector3(4.0, 0.16, 0.12), Vector3(0.0, 0.4, 0.0), bone) \
		.build()
	# A mile cairn: three stones and a whitewashed cap.
	var cairn := kit \
		.blob(0.75, Vector3(0.0, 0.4, 0.0), granite_dark, Vector3(1.1, 0.7, 1.0), 0.25, 3) \
		.blob(0.55, Vector3(0.05, 1.05, 0.0), granite, Vector3(1.0, 0.7, 1.0), 0.25, 5) \
		.blob(0.4, Vector3(-0.05, 1.55, 0.05), bone, Vector3(1.0, 0.8, 1.0), 0.2, 9) \
		.build()
	# A windpump: a 9 m lattice tower, its fan and vane, and a lantern.
	for side_x: float in [-1.0, 1.0]:
		for side_z: float in [-1.0, 1.0]:
			kit.box(Vector3(0.14, 8.6, 0.14), Vector3(0.75 * side_x, 4.2, 0.75 * side_z), iron, Vector3(0.13 * side_z, 0.0, -0.13 * side_x))
	for level: float in [2.2, 4.6, 6.8]:
		var span := 2.5 - level * 0.24
		kit.box(Vector3(span, 0.1, 0.1), Vector3(0.0, level, span * 0.5), iron)
		kit.box(Vector3(span, 0.1, 0.1), Vector3(0.0, level, -span * 0.5), iron)
		kit.box(Vector3(0.1, 0.1, span), Vector3(span * 0.5, level, 0.0), iron)
		kit.box(Vector3(0.1, 0.1, span), Vector3(-span * 0.5, level, 0.0), iron)
	for blade in 8:
		var turn := float(blade) / 8.0 * TAU
		kit.box(Vector3(0.5, 1.7, 0.05), Vector3(sin(turn) * 1.05, 8.9 + cos(turn) * 1.05, 0.55), bone if blade % 2 == 0 else iron, Vector3(0.0, 0.3, -turn))
	var windpump := kit \
		.box(Vector3(0.12, 0.12, 2.6), Vector3(0.0, 8.9, -0.9), iron) \
		.box(Vector3(0.06, 1.0, 1.0), Vector3(0.0, 8.9, -2.3), Color(0.25, 0.36, 0.7)) \
		.box(Vector3(0.34, 0.4, 0.34), Vector3(0.9, 2.6, 0.9), _self_lit(Color(1.0, 0.82, 0.45), 0.85)) \
		.build()
	# The stock tank beside it.
	var tank := kit \
		.cylinder(5.0, 5.0, 1.3, 12, Vector3(0.0, 0.65, 0.0), iron.darkened(0.12)) \
		.cylinder(4.6, 4.6, 0.1, 12, Vector3(0.0, 1.31, 0.0), Color(0.3, 0.5, 0.62)) \
		.build()
	# A burrow mound: a low heap of spoil round a hole.
	var burrow := kit \
		.blob(1.0, Vector3(0.0, 0.05, 0.0), termite_clay.lightened(0.12), Vector3(1.0, 0.36, 1.0), 0.22, 11) \
		.cylinder(0.5, 0.5, 0.06, 6, Vector3(0.1, 0.4, 0.05), Color(0.2, 0.15, 0.12)) \
		.build()
	# One plate of a hardpan: pale, flat, a metre across before it is scaled.
	var pan := kit \
		.cylinder(1.0, 1.0, 0.05, 7, Vector3(0.0, 0.0, 0.0), Color(0.83, 0.77, 0.6)) \
		.cylinder(0.6, 0.6, 0.052, 5, Vector3(0.08, 0.0, 0.05), Color(0.87, 0.81, 0.65)) \
		.build()
	# A telegraph pole, for the railway.
	var pole := kit \
		.cylinder(0.2, 0.28, 7.2, 6, Vector3(0.0, 3.6, 0.0), timber_dark) \
		.box(Vector3(2.0, 0.14, 0.14), Vector3(0.0, 6.6, 0.0), timber) \
		.box(Vector3(1.4, 0.12, 0.12), Vector3(0.0, 6.0, 0.0), timber) \
		.box(Vector3(0.12, 0.2, 0.12), Vector3(-0.85, 6.8, 0.0), bone) \
		.box(Vector3(0.12, 0.2, 0.12), Vector3(0.85, 6.8, 0.0), bone) \
		.build()
	return {
		"fence": fence,
		"cairn": cairn,
		"windpump": windpump,
		"tank": tank,
		"burrow": burrow,
		"pan": pan,
		"pylon": pole,
		"rockA": _boulder(kit, granite, granite),
		"rockB": _boulder_cluster(kit, granite_light, granite, granite_dark),
		"spire": _rock_stack(kit, granite_dark, Color(0.8, 0.76, 0.66), granite, granite_light),
		"cactus": termite_mound,
		"deadTree": _canopy_tree(kit, Color(0.42, 0.33, 0.25), Color(0.5, 0.56, 0.28), Color(0.62, 0.66, 0.34), 3.3, 1.55, 0.3),
		"shrub": _tuft(kit, straw, straw_dark, 1.15, straw),
		"pebble": _pebble(kit, granite_light),
	}


static func _rainforest(kit: ModelKit) -> Dictionary:
	var stone := Color(0.36, 0.38, 0.36)
	var stone_light := Color(0.48, 0.5, 0.45)
	var stone_dark := Color(0.24, 0.27, 0.27)
	var moss := Color(0.33, 0.55, 0.22)
	var bark := Color(0.34, 0.25, 0.18)
	var leaf := Color(0.2, 0.46, 0.2)
	var leaf_light := Color(0.36, 0.62, 0.24)
	var leaf_deep := Color(0.12, 0.34, 0.2)

	for i in 5:
		var yaw := float(i) / 5.0 * TAU + 0.3
		kit.box(Vector3(0.7, 3.4, 3.0), Vector3(sin(yaw) * 2.3, 1.2, cos(yaw) * 2.3), bark.darkened(0.15), Vector3(-0.5, yaw, 0.0))
	var giant_tree := kit \
		.cylinder(2.6, 4.2, 9.5, 8, Vector3(0.0, 4.75, 0.0), bark, Vector3(0.0, 0.0, 0.03)) \
		.blob(3.6, Vector3(0.0, 11.4, 0.0), leaf, Vector3(1.15, 0.6, 1.1), 0.25, 5) \
		.blob(2.6, Vector3(2.3, 10.2, 1.5), leaf_light, Vector3(1.1, 0.55, 1.1), 0.28, 9) \
		.blob(2.5, Vector3(-2.2, 10.5, -1.6), leaf_deep, Vector3(1.1, 0.55, 1.1), 0.28, 13) \
		.blob(2.0, Vector3(0.4, 13.0, 0.3), leaf_light, Vector3(1.1, 0.6, 1.1), 0.28, 21) \
		.box(Vector3(0.12, 4.2, 0.12), Vector3(2.9, 7.6, 1.2), leaf_deep, Vector3(0.0, 0.0, 0.06)) \
		.box(Vector3(0.12, 3.2, 0.12), Vector3(-2.6, 8.4, -2.0), leaf_deep, Vector3(0.05, 0.0, -0.05)) \
		.build()

	Props._sink_roots(kit, 5, 1.0, 0.2, 1.0, 0.7, 0.45, bark)
	kit.cylinder(0.2, 0.32, 2.2, 6, Vector3(0.0, 1.1, 0.0), Color(0.36, 0.5, 0.24))
	for i in 6:
		var yaw := float(i) / 6.0 * TAU
		var droop := 0.45 + 0.2 * float(i % 2)
		kit.box(
			Vector3(0.62, 0.05, 1.9),
			Vector3(sin(yaw) * 0.85, 2.35 - droop * 0.5, cos(yaw) * 0.85),
			leaf_light if i % 2 == 0 else leaf,
			Vector3(droop, yaw, 0.0),
		)
	var broadleaf := kit.build()

	return {
		"rockA": _boulder(kit, stone, moss),
		"rockB": _boulder_cluster(kit, stone_light, stone, stone_dark, moss),
		"spire": giant_tree,
		"cactus": broadleaf,
		"deadTree": _canopy_tree(kit, bark, leaf, leaf_light, 3.9, 1.35, 0.8),
		"shrub": _fern(kit, leaf_light, leaf),
		"pebble": _pebble(kit, stone_light),
	}


static func _highway(kit: ModelKit) -> Dictionary:
	var stone := Color(0.5, 0.5, 0.5)
	var stone_light := Color(0.62, 0.62, 0.6)
	var stone_dark := Color(0.36, 0.37, 0.4)
	var verge_grass := Color(0.5, 0.56, 0.3)
	var faded_board := Color(0.84, 0.8, 0.68)
	var billboard := kit \
		.cylinder(3.4, 4.0, 1.1, 8, Vector3(0.0, 0.55, 0.0), Palette.CONCRETE_DARK) \
		.box(Vector3(0.5, 9.4, 0.5), Vector3(-2.1, 5.2, 0.0), STEEL, Vector3(0.0, 0.0, 0.02)) \
		.box(Vector3(0.5, 9.4, 0.5), Vector3(2.1, 5.2, 0.0), STEEL, Vector3(0.0, 0.0, -0.015)) \
		.box(Vector3(5.0, 0.2, 0.2), Vector3(0.0, 4.6, 0.0), STEEL_DARK, Vector3(0.0, 0.0, 0.62)) \
		.box(Vector3(8.6, 3.8, 0.35), Vector3(0.1, 10.2, 0.0), faded_board, Vector3(0.0, 0.0, 0.05)) \
		.box(Vector3(8.7, 1.1, 0.4), Vector3(0.1, 9.3, 0.0), Palette.TEAL, Vector3(0.0, 0.0, 0.05)) \
		.box(Vector3(2.4, 1.5, 0.42), Vector3(-2.3, 10.9, 0.0), Palette.RAIDER_YELLOW, Vector3(0.0, 0.0, 0.05)) \
		.box(Vector3(2.2, 2.3, 0.45), Vector3(3.4, 11.2, 0.0), STEEL_DARK, Vector3(0.0, 0.0, 0.3)) \
		.box(Vector3(9.0, 0.16, 1.3), Vector3(0.1, 8.1, 0.0), Palette.RUST_DARK, Vector3(0.0, 0.0, 0.05)) \
		.build()
	return {
		"rockA": _boulder(kit, stone, verge_grass),
		"rockB": _boulder_cluster(kit, stone_light, stone, stone_dark),
		"spire": billboard,
		"cactus": _sign_post(kit, Color(0.95, 0.76, 0.2), 4, PI * 0.25),
		"deadTree": _street_lamp(kit, 0.12),
		"shrub": _tuft(kit, Color(0.6, 0.64, 0.32), Color(0.4, 0.46, 0.24), 0.9, Color(0.7, 0.7, 0.4)),
		"pebble": _pebble(kit, stone_light),
	}


static func _suburban(kit: ModelKit) -> Dictionary:
	var concrete := Color(0.68, 0.66, 0.62)
	var concrete_dark := Color(0.5, 0.49, 0.47)
	var brick := Color(0.62, 0.3, 0.24)
	var siding := Color(0.8, 0.74, 0.62)
	var shingle := Color(0.5, 0.25, 0.2)
	var house := kit \
		.box(Vector3(6.2, 3.2, 5.2), Vector3(0.0, 1.6, 0.0), siding) \
		.box(Vector3(6.35, 0.5, 5.35), Vector3(0.0, 0.25, 0.0), concrete_dark) \
		.box(Vector3(3.9, 0.26, 5.9), Vector3(-1.5, 4.0, 0.0), shingle, Vector3(0.0, 0.0, 0.62)) \
		.box(Vector3(3.4, 0.26, 5.9), Vector3(1.75, 3.55, 0.3), shingle.darkened(0.15), Vector3(0.1, 0.05, -0.85)) \
		.box(Vector3(0.2, 1.9, 5.0), Vector3(0.0, 3.9, 0.0), siding.darkened(0.2)) \
		.box(Vector3(1.1, 2.2, 0.14), Vector3(-1.4, 1.1, 2.62), brick.darkened(0.3)) \
		.box(Vector3(1.5, 1.1, 0.14), Vector3(1.3, 1.9, 2.62), Palette.GLASS) \
		.box(Vector3(0.14, 1.1, 1.5), Vector3(-3.12, 1.9, -0.6), Palette.GLASS) \
		.box(Vector3(0.9, 2.6, 0.9), Vector3(-1.9, 4.4, -1.6), brick) \
		.box(Vector3(2.6, 0.2, 1.5), Vector3(-1.4, 0.3, 3.3), concrete) \
		.blob(1.1, Vector3(2.9, 0.4, 2.2), concrete, Vector3(1.3, 0.6, 1.1), 0.35, 7) \
		.box(Vector3(1.8, 0.2, 1.2), Vector3(3.0, 0.9, 1.6), shingle, Vector3(0.3, 0.5, 0.4)) \
		.build()
	return {
		"rockA": _rubble_mound(kit, concrete, concrete_dark, brick),
		"rockB": _rubble_heap(kit, concrete, concrete_dark, brick),
		"spire": house,
		"cactus": _sign_post(kit, Color(0.78, 0.16, 0.14), 8, PI / 8.0),
		"deadTree": _canopy_tree(kit, Color(0.4, 0.3, 0.22), Color(0.36, 0.5, 0.24), Color(0.5, 0.62, 0.3), 3.5, 1.5, 0.85),
		"shrub": _hedge(kit, Color(0.3, 0.46, 0.22), Color(0.42, 0.56, 0.28)),
		"pebble": _pebble(kit, Color(0.62, 0.5, 0.44)),
	}


static func _urban(kit: ModelKit) -> Dictionary:
	var concrete := Color(0.46, 0.46, 0.49)
	var concrete_dark := Color(0.34, 0.34, 0.38)
	var concrete_light := Color(0.6, 0.6, 0.6)
	var dark_glass := Color(0.2, 0.24, 0.3)
	var ruined_tower := kit \
		.box(Vector3(6.0, 9.0, 6.0), Vector3(0.0, 4.5, 0.0), concrete) \
		.box(Vector3(6.12, 1.1, 6.12), Vector3(0.0, 2.3, 0.0), dark_glass) \
		.box(Vector3(6.12, 1.1, 6.12), Vector3(0.0, 5.1, 0.0), dark_glass) \
		.box(Vector3(6.12, 1.1, 6.12), Vector3(0.0, 7.9, 0.0), dark_glass) \
		.box(Vector3(6.3, 0.3, 6.3), Vector3(0.0, 9.15, 0.0), concrete_light) \
		.box(Vector3(4.0, 2.8, 6.0), Vector3(-1.0, 10.7, 0.0), concrete_dark) \
		.box(Vector3(4.1, 1.0, 6.1), Vector3(-1.0, 10.8, 0.0), dark_glass) \
		.box(Vector3(4.3, 0.3, 6.2), Vector3(-1.0, 12.2, 0.0), concrete_light, Vector3(0.0, 0.0, 0.06)) \
		.box(Vector3(2.2, 2.4, 3.0), Vector3(-1.8, 13.5, -1.4), concrete) \
		.box(Vector3(0.14, 2.6, 0.14), Vector3(1.6, 10.4, 1.8), Palette.RUST_DARK, Vector3(0.0, 0.0, -0.3)) \
		.box(Vector3(0.14, 2.2, 0.14), Vector3(2.2, 10.2, -0.6), Palette.RUST_DARK, Vector3(0.2, 0.0, 0.25)) \
		.box(Vector3(0.14, 1.8, 0.14), Vector3(0.4, 14.8, -0.6), Palette.RUST_DARK, Vector3(0.0, 0.0, -0.2)) \
		.blob(1.6, Vector3(3.2, 0.5, 1.4), concrete_dark, Vector3(1.2, 0.6, 1.1), 0.35, 5) \
		.blob(1.3, Vector3(-2.8, 0.45, -3.0), concrete, Vector3(1.2, 0.6, 1.1), 0.35, 9) \
		.box(Vector3(2.6, 0.3, 1.8), Vector3(2.8, 1.1, -2.6), concrete_light, Vector3(0.35, 0.4, 0.2)) \
		.build()
	var traffic_light := kit \
		.box(Vector3(0.55, 0.8, 0.55), Vector3(0.0, -0.4, 0.0), Palette.CONCRETE_DARK) \
		.cylinder(0.14, 0.2, 3.3, 6, Vector3(0.0, 1.65, 0.0), STEEL_DARK) \
		.box(Vector3(0.46, 1.25, 0.4), Vector3(0.0, 3.35, 0.0), Color(0.09, 0.09, 0.1)) \
		.box(Vector3(0.26, 0.26, 0.46), Vector3(0.0, 3.75, 0.0), _self_lit(Color(1.0, 0.2, 0.15), 0.9)) \
		.box(Vector3(0.26, 0.26, 0.46), Vector3(0.0, 3.35, 0.0), Color(0.4, 0.3, 0.08)) \
		.box(Vector3(0.26, 0.26, 0.46), Vector3(0.0, 2.95, 0.0), Color(0.08, 0.3, 0.14)) \
		.build()
	return {
		"rockA": _rubble_mound(kit, concrete, concrete_dark, Palette.RUST),
		"rockB": _rubble_heap(kit, concrete_light, concrete_dark, Palette.RUST),
		"spire": ruined_tower,
		"cactus": traffic_light,
		"deadTree": _street_lamp(kit, 0.3),
		"shrub": _tuft(kit, Color(0.42, 0.46, 0.34), Color(0.3, 0.34, 0.28), 0.6, Color(0.5, 0.52, 0.4)),
		"pebble": _pebble(kit, concrete_light),
	}


static func _subterranean(kit: ModelKit) -> Dictionary:
	var slate := Color(0.3, 0.29, 0.33)
	var slate_light := Color(0.44, 0.42, 0.44)
	var slate_dark := Color(0.2, 0.19, 0.24)
	var dripstone := Color(0.52, 0.47, 0.43)
	var ore := _self_lit(Color(0.35, 0.95, 0.88), 0.75)
	var timber := Color(0.42, 0.3, 0.2)
	var column := kit \
		.cylinder(1.7, 6.6, 9.0, 7, Vector3(0.0, 4.5, 0.0), slate) \
		.cylinder(0.3, 2.0, 5.6, 6, Vector3(0.1, 11.2, 0.1), dripstone, Vector3(0.0, 0.4, 0.02)) \
		.cylinder(0.2, 2.4, 4.6, 6, Vector3(2.7, 2.3, 1.0), slate_light, Vector3(0.0, 0.0, -0.08)) \
		.cylinder(0.2, 1.8, 3.2, 6, Vector3(-2.5, 1.6, -1.4), slate_dark, Vector3(0.05, 0.0, 0.1)) \
		.cylinder(0.12, 0.7, 1.9, 6, Vector3(1.0, 6.6, 2.0), ore, Vector3(0.5, 0.2, 0.0)) \
		.cylinder(0.12, 0.6, 1.5, 6, Vector3(-1.6, 5.0, 1.6), ore, Vector3(0.4, -0.7, 0.0)) \
		.blob(1.4, Vector3(-1.2, 0.5, 3.0), slate_dark, Vector3(1.2, 0.8, 1.0), 0.3, 9) \
		.build()
	var crystals := kit \
		.blob(0.5, Vector3(0.0, -0.35, 0.0), slate_dark, Vector3(1.2, 0.6, 1.2), 0.3, 17) \
		.cylinder(0.12, 0.55, 3.1, 6, Vector3(0.0, 1.5, 0.0), ore, Vector3(0.0, 0.0, 0.06)) \
		.cylinder(0.1, 0.42, 2.1, 6, Vector3(0.42, 0.95, 0.1), _self_lit(Color(0.5, 0.8, 1.0), 0.7), Vector3(0.0, 0.0, -0.42)) \
		.cylinder(0.08, 0.36, 1.6, 6, Vector3(-0.35, 0.75, -0.15), ore, Vector3(-0.3, 0.0, 0.4)) \
		.build()
	var pit_prop := kit \
		.box(Vector3(0.5, 0.8, 0.5), Vector3(0.0, -0.4, 0.0), slate_dark) \
		.box(Vector3(0.32, 3.7, 0.32), Vector3(0.0, 1.85, 0.0), timber, Vector3(0.0, 0.0, 0.03)) \
		.box(Vector3(2.0, 0.28, 0.28), Vector3(0.15, 3.7, 0.0), timber.darkened(0.15), Vector3(0.0, 0.0, 0.04)) \
		.box(Vector3(0.9, 0.16, 0.16), Vector3(0.45, 3.2, 0.0), timber.darkened(0.25), Vector3(0.0, 0.0, 0.75)) \
		.box(Vector3(0.05, 0.5, 0.05), Vector3(0.95, 3.35, 0.0), STEEL_DARK) \
		.box(Vector3(0.3, 0.42, 0.3), Vector3(0.95, 2.95, 0.0), _self_lit(LAMP_GLOW, 0.9)) \
		.build()
	var mushrooms := kit \
		.cylinder(0.1, 0.14, 0.5, 5, Vector3(0.0, 0.25, 0.0), dripstone) \
		.cylinder(0.2, 0.62, 0.2, 7, Vector3(0.0, 0.56, 0.0), _self_lit(Color(0.55, 0.8, 1.0), 0.7)) \
		.cylinder(0.08, 0.1, 0.32, 5, Vector3(0.3, 0.16, 0.12), dripstone) \
		.cylinder(0.14, 0.42, 0.15, 7, Vector3(0.3, 0.38, 0.12), _self_lit(Color(0.5, 0.95, 0.9), 0.7)) \
		.cylinder(0.06, 0.08, 0.22, 5, Vector3(-0.2, 0.11, -0.2), dripstone) \
		.cylinder(0.1, 0.32, 0.12, 7, Vector3(-0.2, 0.26, -0.2), _self_lit(Color(0.55, 0.8, 1.0), 0.7)) \
		.build()
	return {
		"rockA": _boulder(kit, slate, dripstone),
		"rockB": _boulder_cluster(kit, slate_light, slate, slate_dark, ore),
		"spire": column,
		"cactus": crystals,
		"deadTree": pit_prop,
		"shrub": mushrooms,
		"pebble": _pebble(kit, slate_light),
	}


static func _magma(kit: ModelKit) -> Dictionary:
	var basalt := Color(0.2, 0.17, 0.17)
	var basalt_light := Color(0.3, 0.25, 0.23)
	var basalt_dark := Color(0.12, 0.1, 0.11)
	var lava := _self_lit(Color(1.0, 0.45, 0.1), 0.85)
	var obsidian := Color(0.12, 0.1, 0.16)
	var obsidian_facet := Color(0.32, 0.27, 0.38)
	var shards := kit \
		.blob(0.5, Vector3(0.0, -0.35, 0.0), basalt_dark, Vector3(1.2, 0.6, 1.2), 0.3, 17) \
		.cylinder(0.06, 0.62, 3.3, 4, Vector3(0.0, 1.6, 0.0), obsidian, Vector3(0.0, 0.3, 0.05)) \
		.cylinder(0.05, 0.46, 2.3, 4, Vector3(0.45, 1.0, 0.1), obsidian_facet, Vector3(0.0, 0.9, -0.4)) \
		.cylinder(0.05, 0.4, 1.8, 4, Vector3(-0.38, 0.8, -0.15), obsidian, Vector3(-0.3, 0.2, 0.42)) \
		.cylinder(0.7, 0.9, 0.12, 6, Vector3(0.0, 0.07, 0.0), lava) \
		.build()
	return {
		"rockA": _boulder(kit, basalt, basalt_light),
		"rockB": _boulder_cluster(kit, basalt_light, basalt, basalt_dark, lava),
		"spire": _rock_stack(kit, basalt_dark, lava, basalt, basalt_light),
		"cactus": shards,
		"deadTree": MagmaWorks.stanchion(kit),
		"shack": MagmaWorks.kiln(kit),
		"shrub": _tuft(kit, Color(0.16, 0.13, 0.13), Color(0.1, 0.08, 0.09), 0.7, lava),
		"pebble": _pebble(kit, basalt_light),
	}


static func _hell(kit: ModelKit) -> Dictionary:
	var flesh_rock := Color(0.34, 0.1, 0.11)
	var flesh_rock_light := Color(0.5, 0.18, 0.15)
	var flesh_rock_dark := Color(0.18, 0.05, 0.08)
	var hellfire := _self_lit(Color(1.0, 0.16, 0.1), 0.85)
	var thorn := Color(0.16, 0.04, 0.07)

	_append_rock_stack(kit, flesh_rock_dark, hellfire, flesh_rock, flesh_rock_light)
	var horned_spire := kit \
		.cylinder(0.12, 1.0, 4.6, 5, Vector3(2.3, 13.6, 0.2), BONE, Vector3(0.0, 0.0, -0.75)) \
		.cylinder(0.12, 1.0, 4.6, 5, Vector3(-1.9, 13.6, 0.2), BONE.darkened(0.12), Vector3(0.0, 0.0, 0.75)) \
		.cylinder(0.1, 0.7, 3.0, 5, Vector3(0.3, 14.2, -1.6), BONE, Vector3(-0.7, 0.0, 0.0)) \
		.build()

	kit.blob(0.5, Vector3(0.0, -0.35, 0.0), flesh_rock_dark, Vector3(1.2, 0.6, 1.2), 0.3, 17)
	kit.box(Vector3(0.24, 0.24, 2.0), Vector3(0.0, 0.16, 0.0), BONE.darkened(0.1))
	for i in 4:
		var along := -0.75 + float(i) * 0.5
		var rib_height := 2.7 - absf(along) * 0.7
		kit.cylinder(0.07, 0.2, rib_height, 5, Vector3(0.42, rib_height * 0.46, along), BONE, Vector3(0.0, 0.0, 0.34))
		kit.cylinder(0.07, 0.2, rib_height, 5, Vector3(-0.42, rib_height * 0.46, along), BONE.darkened(0.08), Vector3(0.0, 0.0, -0.34))
	var ribs := kit.build()

	return {
		"rockA": _boulder(kit, flesh_rock, BONE),
		"rockB": _boulder_cluster(kit, flesh_rock_light, flesh_rock, flesh_rock_dark, hellfire),
		"spire": horned_spire,
		"cactus": ribs,
		"deadTree": _bare_tree(kit, thorn, hellfire),
		"shrub": _tuft(kit, Color(0.3, 0.06, 0.08), thorn, 0.8, hellfire),
		"pebble": _pebble(kit, BONE),
	}


static func _boulder(kit: ModelKit, body: Color, cap: Color) -> ArrayMesh:
	return kit \
		.blob(1.1, Vector3(0.0, 0.72, 0.0), body, Vector3(1.3, 1.35, 1.08), 0.28, 3) \
		.blob(0.8, Vector3(0.05, 1.72, 0.0), cap, Vector3(1.25, 0.5, 1.05), 0.3, 17) \
		.build()


static func _boulder_cluster(kit: ModelKit, light: Color, body: Color, dark: Color, vein: Color = Color(0.0, 0.0, 0.0, 0.0)) -> ArrayMesh:
	kit \
		.blob(1.08, Vector3(-0.3, 0.75, 0.0), light, Vector3(1.05, 1.45, 1.15), 0.3, 7) \
		.blob(0.78, Vector3(0.8, 0.48, 0.38), body, Vector3(1.05, 1.25, 1.05), 0.3, 11) \
		.blob(0.52, Vector3(0.22, 0.32, -1.0), dark, Vector3(1.05, 1.2, 1.05), 0.3, 13)
	if vein != Color(0.0, 0.0, 0.0, 0.0):
		kit \
			.blob(0.34, Vector3(0.42, 1.38, 0.5), vein, Vector3(1.2, 0.7, 1.0), 0.35, 19) \
			.blob(0.26, Vector3(-0.9, 1.5, -0.45), vein, Vector3(1.0, 0.8, 1.2), 0.35, 23)
	return kit.build()


static func _append_rock_stack(kit: ModelKit, dark: Color, band: Color, body: Color, light: Color) -> void:
	kit \
		.cylinder(5.5, 6.9, 5.4, 7, Vector3(0.0, 2.5, 0.0), dark) \
		.cylinder(4.8, 5.3, 1.4, 7, Vector3(0.1, 5.9, 0.0), band, Vector3(0.0, 0.4, 0.0)) \
		.cylinder(4.2, 4.9, 4.3, 7, Vector3(0.15, 8.7, 0.1), body, Vector3(0.0, 0.2, 0.0)) \
		.cylinder(3.8, 4.4, 1.1, 7, Vector3(0.2, 11.4, 0.1), band, Vector3(0.0, 0.9, 0.0)) \
		.cylinder(2.5, 3.9, 2.9, 6, Vector3(0.3, 13.3, 0.2), light, Vector3(0.0, 0.5, 0.0)) \
		.blob(1.75, Vector3(3.0, 0.65, 1.25), body, Vector3(1.2, 0.9, 1.0), 0.3, 5) \
		.blob(1.25, Vector3(-2.7, 0.5, -1.85), dark, Vector3(1.0, 0.95, 1.2), 0.3, 9)


static func _rock_stack(kit: ModelKit, dark: Color, band: Color, body: Color, light: Color) -> ArrayMesh:
	_append_rock_stack(kit, dark, band, body, light)
	return kit.build()


static func _canopy_tree(kit: ModelKit, bark: Color, leaf: Color, leaf_light: Color, trunk_height: float, canopy_radius: float, canopy_flatness: float) -> ArrayMesh:
	Props._sink_roots(kit, 4, 1.1, 0.26, 0.8, 0.9, 0.42, bark)
	var crown := trunk_height + canopy_radius * canopy_flatness * 0.35
	return kit \
		.cylinder(0.2, 0.42, trunk_height, 5, Vector3(0.0, trunk_height * 0.5, 0.0), bark, Vector3(0.0, 0.0, 0.07)) \
		.cylinder(0.08, 0.18, 1.5, 5, Vector3(0.5, trunk_height - 0.5, 0.0), bark, Vector3(0.0, 0.0, -0.8)) \
		.cylinder(0.07, 0.16, 1.3, 5, Vector3(-0.5, trunk_height - 0.3, 0.2), bark, Vector3(0.3, 0.0, 0.9)) \
		.blob(canopy_radius, Vector3(0.15, crown, 0.0), leaf, Vector3(1.2, canopy_flatness, 1.1), 0.28, 5) \
		.blob(canopy_radius * 0.66, Vector3(canopy_radius * 0.6, crown + canopy_radius * canopy_flatness * 0.35, 0.3), leaf_light, Vector3(1.15, canopy_flatness, 1.1), 0.3, 9) \
		.blob(canopy_radius * 0.58, Vector3(-canopy_radius * 0.62, crown - canopy_radius * canopy_flatness * 0.1, -0.4), leaf.darkened(0.18), Vector3(1.1, canopy_flatness, 1.15), 0.3, 13) \
		.build()


static func _bare_tree(kit: ModelKit, wood: Color, tip: Color) -> ArrayMesh:
	Props._sink_roots(kit, 4, 1.1, 0.26, 0.8, 0.9, 0.42, wood)
	return kit \
		.cylinder(0.2, 0.42, 3.4, 5, Vector3(0.0, 1.7, 0.0), wood, Vector3(0.0, 0.0, 0.08)) \
		.cylinder(0.08, 0.18, 1.8, 5, Vector3(0.55, 3.0, 0.0), wood, Vector3(0.0, 0.0, -0.8)) \
		.cylinder(0.07, 0.16, 1.5, 5, Vector3(-0.55, 3.4, 0.2), wood, Vector3(0.3, 0.0, 0.9)) \
		.cylinder(0.06, 0.14, 1.3, 5, Vector3(0.0, 3.8, -0.4), wood, Vector3(-0.7, 0.0, 0.0)) \
		.box(Vector3(0.2, 0.2, 0.2), Vector3(1.22, 3.64, 0.0), tip) \
		.box(Vector3(0.18, 0.18, 0.18), Vector3(-1.15, 3.9, 0.36), tip) \
		.box(Vector3(0.18, 0.18, 0.18), Vector3(0.0, 4.32, -0.84), tip) \
		.box(Vector3(0.16, 0.16, 0.16), Vector3(0.14, 3.5, 0.0), tip) \
		.build()


static func _tuft(kit: ModelKit, blade: Color, blade_dark: Color, height: float, tip: Color) -> ArrayMesh:
	var leans := [Vector3(0.5, 0.0, 0.3), Vector3(-0.4, 0.0, -0.5), Vector3(0.2, 0.0, 0.7), Vector3(-0.6, 0.0, 0.1), Vector3(0.1, 0.0, -0.3)]
	for i in leans.size():
		var lean: Vector3 = leans[i]
		var blade_height := height * (1.0 - 0.09 * float(i))
		var root := Vector3(0.1 * float(i % 3 - 1), blade_height * 0.44, 0.1 * float(i % 2))
		kit.box(Vector3(0.09, blade_height, 0.09), root, blade if i % 2 == 0 else blade_dark, lean)
		var blade_up: Vector3 = SimMath.sim_basis_ypr(lean.y, lean.x, lean.z, 1.0, 1.0, 1.0).y
		kit.box(Vector3(0.13, 0.13, 0.13), root + Vector3(blade_up.x, blade_up.y, -blade_up.z) * blade_height * 0.5, tip)
	return kit \
		.blob(0.3, Vector3(0.0, 0.1, 0.0), blade_dark, Vector3(1.3, 0.5, 1.3), 0.4, 4) \
		.build()


static func _fern(kit: ModelKit, frond: Color, frond_dark: Color) -> ArrayMesh:
	for i in 7:
		var yaw := float(i) / 7.0 * TAU
		kit.box(
			Vector3(0.3, 0.04, 1.1),
			Vector3(sin(yaw) * 0.45, 0.42, cos(yaw) * 0.45),
			frond if i % 2 == 0 else frond_dark,
			Vector3(-0.55, yaw, 0.0),
		)
	return kit \
		.blob(0.22, Vector3(0.0, 0.1, 0.0), frond_dark, Vector3(1.2, 0.6, 1.2), 0.4, 4) \
		.build()


static func _hedge(kit: ModelKit, leaf: Color, leaf_light: Color) -> ArrayMesh:
	return kit \
		.blob(0.42, Vector3(0.0, 0.3, 0.0), leaf, Vector3(1.3, 0.9, 1.2), 0.35, 4) \
		.blob(0.3, Vector3(0.3, 0.42, 0.15), leaf_light, Vector3(1.1, 0.9, 1.1), 0.35, 8) \
		.blob(0.26, Vector3(-0.28, 0.36, -0.2), leaf_light, Vector3(1.1, 0.9, 1.1), 0.35, 12) \
		.build()


static func _pebble(kit: ModelKit, color: Color) -> ArrayMesh:
	return kit.blob(0.3, Vector3(0.0, 0.05, 0.0), color, Vector3(1.2, 0.6, 1.0), 0.3, 21).build()


static func _sign_post(kit: ModelKit, face: Color, face_sides: int, face_turn: float) -> ArrayMesh:
	return kit \
		.box(Vector3(0.5, 0.8, 0.5), Vector3(0.0, -0.4, 0.0), Palette.CONCRETE_DARK) \
		.box(Vector3(0.12, 2.9, 0.12), Vector3(0.0, 1.45, 0.0), STEEL, Vector3(0.0, 0.0, 0.05)) \
		.cylinder(1.15, 1.15, 0.07, face_sides, Vector3(0.14, 2.75, 0.07), face, Vector3(HALF_PI, 0.0, face_turn)) \
		.cylinder(0.78, 0.78, 0.09, face_sides, Vector3(0.14, 2.75, 0.07), face.lightened(0.55), Vector3(HALF_PI, 0.0, face_turn)) \
		.build()


static func _street_lamp(kit: ModelKit, lean: float) -> ArrayMesh:
	var arm_tip := Vector3(1.5 - lean * 5.0, 5.2, 0.0)
	return kit \
		.box(Vector3(0.6, 0.8, 0.6), Vector3(0.0, -0.4, 0.0), Palette.CONCRETE_DARK) \
		.cylinder(0.42, 0.5, 0.5, 6, Vector3(0.0, 0.25, 0.0), Palette.CONCRETE_DARK) \
		.cylinder(0.14, 0.24, 5.3, 6, Vector3(-lean * 2.6, 2.65, 0.0), STEEL, Vector3(0.0, 0.0, lean)) \
		.box(Vector3(1.7, 0.12, 0.12), arm_tip - Vector3(0.75, 0.0, 0.0), STEEL, Vector3(0.0, 0.0, lean)) \
		.box(Vector3(0.7, 0.16, 0.34), arm_tip, STEEL_DARK, Vector3(0.0, 0.0, lean)) \
		.box(Vector3(0.52, 0.08, 0.24), arm_tip - Vector3(0.0, 0.11, 0.0), _self_lit(LAMP_GLOW, 0.9), Vector3(0.0, 0.0, lean)) \
		.build()


static func _rubble_mound(kit: ModelKit, concrete: Color, concrete_dark: Color, accent: Color) -> ArrayMesh:
	return kit \
		.blob(1.05, Vector3(0.0, 0.45, 0.0), concrete_dark, Vector3(1.35, 0.8, 1.15), 0.36, 3) \
		.box(Vector3(1.7, 0.28, 1.2), Vector3(0.15, 1.2, 0.1), concrete, Vector3(0.32, 0.4, 0.22)) \
		.box(Vector3(1.0, 0.24, 0.8), Vector3(-0.7, 0.85, -0.45), concrete.lightened(0.12), Vector3(-0.4, 1.1, 0.3)) \
		.box(Vector3(0.6, 0.4, 0.4), Vector3(0.85, 0.55, 0.7), accent, Vector3(0.2, 0.7, 0.3)) \
		.box(Vector3(0.07, 1.5, 0.07), Vector3(0.3, 1.7, -0.2), Palette.RUST_DARK, Vector3(0.3, 0.0, -0.35)) \
		.box(Vector3(0.07, 1.2, 0.07), Vector3(-0.3, 1.5, 0.3), Palette.RUST_DARK, Vector3(-0.4, 0.0, 0.3)) \
		.build()


static func _rubble_heap(kit: ModelKit, concrete: Color, concrete_dark: Color, accent: Color) -> ArrayMesh:
	return kit \
		.blob(1.0, Vector3(-0.3, 0.5, 0.0), concrete_dark, Vector3(1.1, 0.9, 1.2), 0.36, 7) \
		.blob(0.75, Vector3(0.8, 0.38, 0.38), concrete, Vector3(1.1, 0.8, 1.05), 0.36, 11) \
		.box(Vector3(1.9, 0.3, 1.1), Vector3(-0.2, 1.3, 0.0), concrete, Vector3(-0.28, 0.9, 0.3)) \
		.box(Vector3(0.9, 0.9, 0.3), Vector3(0.3, 0.8, -1.0), concrete.lightened(0.1), Vector3(0.5, 0.2, 0.15)) \
		.box(Vector3(0.7, 0.36, 0.4), Vector3(0.9, 0.9, 0.5), accent, Vector3(0.1, 0.4, -0.3)) \
		.box(Vector3(0.07, 1.6, 0.07), Vector3(-0.5, 1.9, 0.2), Palette.RUST_DARK, Vector3(0.25, 0.0, 0.3)) \
		.build()
