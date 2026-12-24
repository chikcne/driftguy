class_name Route
extends RefCounted

# The west-to-east corridor a run is driven along: which biome lies where, the
# dirt path, and the outposts. See design/PLAN.md.
#
# East is sim +X, so a car heading east has heading = PI / 2. Coordinates
# restart each round: the outpost the round starts from is at the origin and
# that round's biome runs east from it. Biomes further east follow on, for a
# player who drives past an outpost. West of the origin lies the biome just
# left, with its outposts closed.
#
# Owned by the world-and-route area. What is here now is the interface other
# areas call, answering as if the whole world were desert.

const BIOME_ORDER: Array[String] = ["desert", "plains", "rainforest", "suburban", "urban", "subterranean", "magma", "hell"]
const LAST_SURFACE_BIOME := 4 # urban: the only way further is the shaft in its outposts
const KIND_PATH := "path"
const KIND_RAIL := "rail"
const BIOME_SPAN := 22000.0 # metres of X one biome covers; the path wanders, so about 26 km driven
const BORDER_BLEND := 400.0 # metres over which one biome gives way to the next
const PARK_MAX_SPEED := 6.0 # an outpost takes a car in below this speed (m/s)

static var round_biome := 0 # index into BIOME_ORDER of the biome that starts at the origin


# Lays the corridor out for a round starting at `outpost_id`. Call it before
# the world is reset, as Rails.generate() was.
static func generate(_run_seed: int, outpost_id: String) -> void:
	round_biome = outpost_biome(outpost_id)


# "plains_rail" for (1, KIND_RAIL). The start of the Desert is "desert_path".
static func outpost_id(biome_index: int, kind: String) -> String:
	return "%s_%s" % [BIOME_ORDER[biome_index], kind]


# The biome an outpost opens into.
static func outpost_biome(id: String) -> int:
	return maxi(0, BIOME_ORDER.find(id.get_slice("_", 0)))


static func outpost_kind(id: String) -> String:
	return id.get_slice("_", 1)


# All 15, west to east.
static func all_outpost_ids() -> Array[String]:
	var ids: Array[String] = [outpost_id(0, KIND_PATH)]
	for i in range(1, BIOME_ORDER.size()):
		ids.append(outpost_id(i, KIND_PATH))
		ids.append(outpost_id(i, KIND_RAIL))
	return ids


static func biome_index_at(_x: float, _z: float) -> int:
	return round_biome


static func biome_id_at(x: float, z: float) -> String:
	return BIOME_ORDER[biome_index_at(x, z)]


# The two biomes mixed at a point and how far into the second it is:
# {"from": id, "to": id, "t": 0..1}. Away from a border, from == to.
static func biome_blend_at(x: float, z: float) -> Dictionary:
	var id := biome_id_at(x, z)
	return {"from": id, "to": id, "t": 0.0}


# The open outpost whose gate the car is inside and slow enough to be taken
# in, as its id, or "" when there is none.
static func outpost_parked_in(_x: float, _z: float, _speed: float) -> String:
	return ""


# Metres still to drive along the path to the next open path outpost.
static func distance_to_outpost(_x: float, _z: float) -> float:
	return BIOME_SPAN


# The nearest point on the dirt path, for the HUD's arrow back to it.
static func nearest_path_point(x: float, z: float) -> Vector2:
	return Vector2(x, z)


# The heading the corridor runs in at a point: east, bent to follow the path.
# Raiders are spawned ahead of and alongside this.
static func travel_heading_at(_x: float, _z: float) -> float:
	return PI * 0.5
