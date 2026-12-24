class_name RainforestProps
extends RefCounted

# The Rainforest's own scenery, beyond the seven stock props BiomeProps
# redraws for it: the brush the car ploughs through, ferns, stumps, log
# piles, trail markers and foxfire. Biome.own_props() hands these to World.

const BARK := Color(0.34, 0.25, 0.18)
const BARK_DARK := Color(0.24, 0.17, 0.13)
const CUT_WOOD := Color(0.78, 0.62, 0.4)
const LEAF := Color(0.2, 0.46, 0.2)
const LEAF_LIGHT := Color(0.36, 0.62, 0.24)
const LEAF_DEEP := Color(0.05, 0.19, 0.13)
const BUSH := Color(0.07, 0.25, 0.13)
const BUSH_LIGHT := Color(0.15, 0.4, 0.15)
const RUST_LEAF := Color(0.52, 0.27, 0.14)
const FOXFIRE := Color(0.45, 1.0, 0.72)
const MARKER_PAINT := Color(0.95, 0.5, 0.12)

const BUSH_RADIUS := 1.25 # of the bush mesh at scale 1
const BUSH_HIT_RADIUS := 1.0 # and of what the car meets: brushing a leaf is free
const LOG_PILE_RADIUS := 1.6
const LOG_LENGTH := 7.0


static func defs() -> Dictionary:
	var none := Props._no_colliders()
	return {
		# Brush. Dark, round and waist high: it must read as "this costs speed"
		# beside the pale, flat ferns, which cost nothing.
		"bush": Props.PropDef.new("bush", bush(), none, 1.0, 1.0, false, 0.05),
		"fern": Props.PropDef.new("fern", fern(), none, 0.9, 1.7, false, 0.0),
		"stump": Props.PropDef.new("stump", stump(), Props._solid(0.55), 0.9, 1.5, true, 0.05, null, null, false),
		"logPile": Props.PropDef.new("logPile", log_pile(), none, 1.0, 1.0, true, 0.0),
		"marker": Props.PropDef.new("marker", marker(), none, 1.0, 1.0, false, 0.0),
		"foxfire": Props.PropDef.new("foxfire", foxfire(), none, 1.0, 1.0, false, 0.0),
	}


static func bush() -> ArrayMesh:
	return ModelKit.new() \
		.blob(BUSH_RADIUS, Vector3(0.0, 0.5, 0.0), BUSH, Vector3(1.0, 0.85, 1.0), 0.32, 5, 0) \
		.blob(BUSH_RADIUS * 0.62, Vector3(0.3, 1.05, 0.15), BUSH_LIGHT, Vector3(1.1, 0.6, 1.0), 0.3, 9, 0) \
		.blob(BUSH_RADIUS * 0.55, Vector3(-0.55, 0.6, -0.5), LEAF_DEEP, Vector3(1.0, 0.8, 1.1), 0.3, 13, 0) \
		.build()


static func fern() -> ArrayMesh:
	var kit := ModelKit.new()
	for i in 5:
		var yaw := float(i) / 5.0 * TAU
		kit.box(Vector3(0.3, 0.04, 1.1), Vector3(sin(yaw) * 0.45, 0.4, cos(yaw) * 0.45), LEAF_LIGHT if i % 2 == 0 else LEAF.lightened(0.12), Vector3(-0.55, yaw, 0.0))
	return kit.build()


static func stump() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(0.9, 1.25, 0.7, 7, Vector3(0.0, 0.35, 0.0), BARK) \
		.cylinder(0.82, 0.82, 0.06, 7, Vector3(0.0, 0.72, 0.0), CUT_WOOD) \
		.build()


# One felled trunk lying along the model's forward axis, its middle at the
# origin: for log piles, a Log Truck's spill and a fallen Rootwalker.
static func add_log(kit: ModelKit, length: float, girth: float, at: Vector3, yaw: float = 0.0) -> void:
	kit.cylinder(girth, girth * 1.12, length, 6, at, BARK, Vector3(PI * 0.5, yaw, 0.0))
	var end := Vector3(sin(yaw), 0.0, cos(yaw)) * (length * 0.5 + 0.02)
	kit.cylinder(girth * 0.8, girth * 0.8, 0.05, 6, at + end, CUT_WOOD, Vector3(PI * 0.5, yaw, 0.0))
	kit.cylinder(girth * 0.9, girth * 0.9, 0.05, 6, at - end, CUT_WOOD, Vector3(PI * 0.5, yaw, 0.0))


static func fallen_log(length: float = LOG_LENGTH, girth: float = 0.9) -> ArrayMesh:
	var kit := ModelKit.new()
	add_log(kit, length, girth, Vector3(0.0, girth * 0.45, 0.0))
	return kit.build()


# Three trunks stacked across the model's forward axis, behind one round
# collider the biome adds itself (so that two piles make a drift gate).
static func log_pile() -> ArrayMesh:
	var kit := ModelKit.new()
	add_log(kit, 4.6, 0.95, Vector3(-0.55, 0.45, 0.0))
	add_log(kit, 4.2, 0.9, Vector3(0.55, 0.43, 0.1), 0.05)
	add_log(kit, 4.4, 0.85, Vector3(0.0, 1.2, -0.05), -0.04)
	kit.box(Vector3(0.14, 1.9, 0.14), Vector3(1.15, 0.9, 1.3), BARK_DARK)
	kit.box(Vector3(0.14, 1.9, 0.14), Vector3(-1.15, 0.9, -1.3), BARK_DARK)
	return kit.build()


# A blazed post beside the path.
static func marker() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.22, 2.2, 0.22), Vector3(0.0, 1.1, 0.0), CUT_WOOD.darkened(0.25), Vector3(0.0, 0.0, 0.05)) \
		.box(Vector3(0.3, 0.5, 0.3), Vector3(0.07, 1.9, 0.0), BiomeProps._self_lit(MARKER_PAINT, 0.4)) \
		.build()


# A cluster of mushrooms that glow, so the path can be followed at midnight.
static func foxfire() -> ArrayMesh:
	var kit := ModelKit.new()
	var glow := BiomeProps._self_lit(FOXFIRE, 0.85)
	var spots := [Vector3(0.0, 0.0, 0.0), Vector3(0.7, 0.0, 0.3), Vector3(-0.45, 0.0, 0.6), Vector3(0.2, 0.0, -0.65), Vector3(-0.7, 0.0, -0.3)]
	for i in spots.size():
		var tall := 0.55 - 0.07 * float(i)
		kit.box(Vector3(0.1, tall, 0.1), spots[i] + Vector3(0.0, tall * 0.5, 0.0), Color(0.8, 0.86, 0.74))
		kit.cylinder(0.16, 0.62 - 0.06 * float(i), 0.16, 6, spots[i] + Vector3(0.0, tall + 0.08, 0.0), glow)
	return kit.build()


# The Rootwalker's body: the canopy tree every other tree of the forest is,
# but with its lightest leaves gone a dull rust. That is its daylight tell.
static func walker_tree() -> ArrayMesh:
	return BiomeProps._canopy_tree(ModelKit.new(), BARK, LEAF, RUST_LEAF, 3.9, 1.35, 0.8)
