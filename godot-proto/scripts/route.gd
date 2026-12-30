class_name Route
extends RefCounted

# The west-to-east corridor a run is driven along: which biome lies where, the
# dirt path, the line the railway follows, and the outposts. See
# design/PLAN.md.
#
# East is sim +X, so a car heading east has heading = PI / 2. Coordinates
# restart each round: the outpost the round starts from is at the origin and
# that round's biome runs east from it. Biomes further east follow on, for a
# player who drives past an outpost. West of the origin lies the biome just
# left, with its outposts closed.
#
# The whole corridor is laid out from the run's seed alone, in corridor
# coordinates: the Desert's start outpost at (0, 0) and border b at
# x = b * BIOME_SPAN. A round only chooses which outpost is the origin, so a
# place looks the same whether it is reached by parking at the outpost before
# it or by driving past. The path and the railway are both a height z over x:
# a smooth line through their waypoints (outposts and junction depots) with a
# wander added that fades out near each waypoint.
#
# There are two worlds. The surface holds the Desert to the Urban zone and
# ends in a wall behind Urban's outposts. Underground holds the last three
# biomes and begins at the foot of the shaft, with rock behind it.
#
# Owned by the world-and-route area. Every function takes and returns round
# coordinates unless its name starts with an underscore.

const BIOME_ORDER: Array[String] = ["desert", "plains", "rainforest", "suburban", "urban", "subterranean", "magma", "hell"]
const LAST_SURFACE_BIOME := 4 # urban: the only way further is the shaft in its outposts
const KIND_PATH := "path"
const KIND_RAIL := "rail"
const BIOME_SPAN := 9400.0 # metres of X one biome covers; the path wanders, so about 10.5 km driven (~8 min real play)
const BORDER_BLEND := 400.0 # metres over which one biome gives way to the next
const PARK_MAX_SPEED := 6.0 # an outpost takes a car in below this speed (m/s)
const START_HEADING := PI * 0.5 # a round starts with the car facing east
const DEFAULT_SEED := 20261224 # the corridor laid out when generate() was never called

# The path and the railway are stored as samples this many metres of X apart.
const STEP := 8.0
const RAIL_BIN_SEGMENTS := 32
const RAIL_BIN_WIDTH := STEP * RAIL_BIN_SEGMENTS
const RAIL_EXACT_RANGE := 200.0 # largest clearance in use is 150 m (Plains sites)
# Wander, as (metres of swing, metres of X per radian). A wave is at full
# swing once it is STRAIGHT_NEAR_WAYPOINT + swing * RAMP_PER_SWING from the
# nearest waypoint; closer than STRAIGHT_NEAR_WAYPOINT the line runs straight.
const PATH_WAVES: Array[Vector2] = [Vector2(230.0, 340.0), Vector2(30.0, 110.0)]
const RAIL_WAVES: Array[Vector2] = [Vector2(62.0, 260.0), Vector2(15.5, 97.0)]
const STRAIGHT_NEAR_WAYPOINT := 110.0
const RAMP_PER_SWING := 4.5
const RAMP_PER_WAVE := 4.0 # and over at least this many of its wavelengths (as metres per radian)

# The path outpost on the next border lies up to this far north or south of
# the last one, and the railway outpost this far from the path outpost.
const PATH_DRIFT := 1000.0
const OUTPOST_GAP_MIN := 860.0
const OUTPOST_GAP_MAX := 1360.0
# The junction depot is this many metres of X into a biome for each metre the
# two outposts behind it are apart (1.2-2.1 km of driving), and lies this share of
# the way from the path outpost to the railway outpost.
const JUNCTION_X_PER_GAP := 1.5
const JUNCTION_X_MIN := 1200.0
const JUNCTION_X_MAX := 2100.0
const JUNCTION_PATH_SHARE := 0.35
const JUNCTION_PATH_OFFSET := 32.0 # the path passes a junction depot this far from the track
const DESERT_RAIL_LEAD := 44.0 # the Desert's track starts this far west of its first depot

# Depots with a hoard: the first this far east of a junction, then about every
# Biome.depot_spacing, none within DEPOT_BORDER_GAP of the next border.
const DEPOT_FIRST_MIN := 1100.0
const DEPOT_FIRST_MAX := 1550.0
const DEPOT_JITTER := 0.19 # of the biome's depot_spacing, either way
const DEPOT_BORDER_GAP := 450.0
const DEPOT_PATH_GAP := 90.0 # and none this close to the path
const DEPOT_SLIDE := 120.0 # the step a site is moved east by where Biome.depots_certain

# An outpost is a walled yard with its gate in the west wall. Its "spot" is
# where a round that starts there puts the car: just outside the east door.
const OUTPOST_EXIT := 26.0 # the spot is this far east of the yard's centre
const OUTPOST_HALF_LENGTH := 20.0 # the yard, along X
const OUTPOST_HALF_WIDTH := 15.0 # and along Z
const OUTPOST_GATE_HALF_WIDTH := 5.5
const OUTPOST_PARK_HALF_WIDTH := 8.0 # the car is parked once this deep inside the walls
const OUTPOST_PARK_EAST := 12.0
const OUTPOST_CLEAR_RADIUS := 34.0 # scenery keeps this far from a yard's centre
const OUTPOST_APPROACH := 70.0 # and off a strip this long in front of its gate
const OUTPOST_APPROACH_HALF_WIDTH := 10.0
const RAIL_OUTPOST_SETBACK := 30.0 # a railway outpost's yard is this far north of the track

# Behind Urban's outposts, and behind the foot of the shaft, the ground is
# solid from this far past the border.
const WORLD_EDGE_SETBACK := 80.0
const RAIL_KEPT_OPEN := 9.0 # solid ground stays this far from the track's centre line
const OPEN_EVERYWHERE := 100000.0
# The path is stored from this far west of its world's first outpost (up to
# that outpost's gate) to this far east of the world's end (under the wall).
# The Terminus: the round pit the underground world ends in, at the east end
# of Hell. The path stops at its centre and the track at its rim, to one side.
const TERMINUS_RADIUS := 95.0
const TERMINUS_RAIL_SETBACK := 70.0
const TERMINUS_RAIL_OFFSET := 65.0
const TERMINUS_RAIL_SWING_MIN := 850.0 # how far the last track swings from the path on its way there
const TERMINUS_RAIL_SWING_MAX := 1500.0
const PATH_LEAD := 120.0
const PATH_TAIL := 320.0
const FAR_FROM_PATH := 1000.0 # path_coords_grid() gives this for ground far from the path

static var round_biome := 0 # index into BIOME_ORDER of the biome that starts at the origin
static var round_kind := KIND_PATH # which of that border's two outposts the round started from
static var run_seed := DEFAULT_SEED
static var generation := 0 # invalidates lazy per-round terrain caches

static var _laid_out := false
static var _origin := Vector2.ZERO # the round's start outpost, in corridor coordinates
static var _first_biome := 0 # the biomes of the world the round is in
static var _last_biome := LAST_SURFACE_BIOME
static var _path_border_z := PackedFloat64Array() # the path's z at border 0..8
static var _rail_border_z := PackedFloat64Array() # the track's z at border 1..8
static var _junction := PackedVector2Array() # per biome: where the track passes its junction depot
static var _junction_side := PackedFloat64Array() # per biome: +1 when the path passes north of it
static var _rail_swing := Vector2.ZERO # the waypoint the last biome's track swings out to
static var _path_phase := PackedFloat64Array()
static var _rail_phase := PackedFloat64Array()
static var _path := Line.new() # the path and the track, stored in corridor coordinates
static var _rail := Line.new()
static var _rail_min_z := PackedFloat64Array()
static var _rail_max_z := PackedFloat64Array()
static var _crossings := PackedFloat64Array() # where the path crosses the track, as path distances
static var _outposts: Array[Dictionary] = []
static var _depots: Array[Vector3] = [] # (x, z, 1 when empty) in round coordinates
static var _fast_world: RefCounted = _grid_accelerator()
static var _can_nearest := _fast_world != null and _fast_world.has_method(&"nearest_path_sample")
static var _segments := PackedFloat64Array() # scratch for path_coords_grid()


# Lays the corridor out for a round starting at `outpost_id`. Call it before
# the world is reset, as Rails.generate() was.
static func generate(seed_value: int, outpost_id: String) -> void:
	run_seed = seed_value
	round_biome = outpost_biome(outpost_id)
	round_kind = KIND_RAIL if outpost_kind(outpost_id) == KIND_RAIL and round_biome > 0 else KIND_PATH
	_first_biome = 0 if round_biome <= LAST_SURFACE_BIOME else LAST_SURFACE_BIOME + 1
	_last_biome = LAST_SURFACE_BIOME if round_biome <= LAST_SURFACE_BIOME else BIOME_ORDER.size() - 1
	_lay_corridor()
	_origin = _outpost_spot(round_biome, round_kind)
	_store_lines()
	_list_outposts()
	_list_depots()
	_laid_out = true
	generation += 1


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


# --- biomes ------------------------------------------------------------------

static func biome_index_at(x: float, _z: float) -> int:
	_ensure()
	return clampi(int(floor((x + _origin.x) / BIOME_SPAN)), _first_biome, _last_biome)


static func biome_id_at(x: float, z: float) -> String:
	return BIOME_ORDER[biome_index_at(x, z)]


# The two biomes mixed at a point and how far into the second it is:
# {"from": id, "to": id, "t": 0..1}. Away from a border, from == to.
static func biome_blend_at(x: float, _z: float) -> Dictionary:
	_ensure()
	var mix := _border_mix(x + _origin.x)
	return {"from": BIOME_ORDER[int(mix.x)], "to": BIOME_ORDER[int(mix.y)], "t": mix.z}


# How much of a biome is at a point: 1 inside it, falling to 0 across the
# blend band at each of its borders. Hazards fade in and out on this.
static func biome_weight_at(biome_id: String, x: float, _z: float) -> float:
	_ensure()
	var mix := _border_mix(x + _origin.x)
	var weight := 0.0
	if BIOME_ORDER[int(mix.x)] == biome_id:
		weight += 1.0 - mix.z
	if BIOME_ORDER[int(mix.y)] == biome_id:
		weight += mix.z
	return minf(weight, 1.0)


# The x of a biome's west border.
static func biome_x(biome_index: int) -> float:
	_ensure()
	return float(biome_index) * BIOME_SPAN - _origin.x


# Metres east of the west border of the biome a point is in.
static func into_biome(x: float) -> float:
	_ensure()
	var gx := x + _origin.x
	return gx - float(clampi(int(floor(gx / BIOME_SPAN)), _first_biome, _last_biome)) * BIOME_SPAN


# The round's origin (its start outpost) in corridor coordinates, which stay
# the same from round to round of a run: add it to a position for something
# that must come out the same whichever outpost the round started from.
static func round_origin() -> Vector2:
	_ensure()
	return _origin


# The same for WorldLook, whose ids also cover the stretch a biome opens on
# (Suburban's Highway).
static func look_blend_at(x: float, _z: float) -> Dictionary:
	_ensure()
	var mix := _zone_mix(x + _origin.x)
	return {"from": (mix[0] as Biome).id, "to": (mix[1] as Biome).id, "t": mix[2]}


# The Biome a chunk of ground is laid out and dressed as: the biome there, or
# the stretch it opens on. Chunks in a blend band fall to one side or the
# other by a roll of `dice` (0..1), so the scenery of the two is mixed there.
static func zone_for_chunk(x: float, _z: float, dice: float) -> Biome:
	_ensure()
	var mix := _zone_mix(x + _origin.x)
	if (mix[0] as Biome).hard_border or (mix[1] as Biome).hard_border:
		dice = 0.5
	return mix[1] if dice < float(mix[2]) else mix[0]


# True where the ground is solid: behind the wall at the end of a world,
# underground further from the path and the railway than the biome's caves
# reach, and wherever the biome there says so (Biome.solid_at). Nothing can
# stand or spawn there. The path, the track, depots, outposts and the
# Terminus are never solid.
static func blocked_at(x: float, z: float) -> bool:
	_ensure()
	var gx := x + _origin.x
	var gz := z + _origin.y
	if _has_terminus():
		var dx := gx - _world_east()
		var dz := gz - _path_border_z[_last_biome + 1]
		if dx * dx + dz * dz < TERMINUS_RADIUS * TERMINUS_RADIUS:
			return false
		if dx > 0.0 or gx < float(_first_biome) * BIOME_SPAN - WORLD_EDGE_SETBACK:
			return true
	elif gx > _world_east() + WORLD_EDGE_SETBACK:
		return true
	var mix := _zone_mix(gx)
	var zone: Biome = mix[1] if float(mix[2]) >= 0.5 else mix[0]
	var reach := _open_half_width(gx, mix)
	if reach >= OPEN_EVERYWHERE and not zone.solid_mask:
		return false
	var off_path := _rough_distance(gx, gz, false)
	var off_rail := _rough_distance(gx, gz, true) if _has_rail(gx) else INF
	if off_path < zone.path_half_width + 3.0 or off_rail < RAIL_KEPT_OPEN or near_outpost(x, z, 12.0):
		return false
	if reach < OPEN_EVERYWHERE:
		# Caves swell and pinch along their length.
		reach *= 0.85 + 0.35 * sin(gx * 0.0071 + 1.3) * sin(gx * 0.0023 + 0.4) + 0.15 * sin((gx + z) * 0.019)
		if off_path >= reach and off_rail >= reach:
			return true
	return zone.solid_mask and zone.solid_at(x, z)


# False where no ground between x and x + span can be solid, so the world
# need not ask blocked_at() cell by cell.
static func solid_ground_near(x: float, span: float) -> bool:
	_ensure()
	var gx := x + _origin.x
	if _has_terminus():
		if gx < float(_first_biome) * BIOME_SPAN - WORLD_EDGE_SETBACK or gx + span > _world_east() - TERMINUS_RADIUS:
			return true
	elif gx + span > _world_east() + WORLD_EDGE_SETBACK:
		return true
	for at: float in [gx, gx + span]:
		var mix := _zone_mix(at)
		if _open_half_width(at, mix) < OPEN_EVERYWHERE or (mix[0] as Biome).solid_mask or (mix[1] as Biome).solid_mask:
			return true
	return false


# The nearest ground to a point that is not solid, looking up to `reach`
# metres away; the point itself when it is open or nothing open is found.
static func nearest_open(x: float, z: float, reach: float = 96.0) -> Vector2:
	if not blocked_at(x, z):
		return Vector2(x, z)
	var ring := 8.0
	while ring <= reach:
		var spokes := clampi(int(ring * 0.8), 8, 32)
		for i in spokes:
			var angle := TAU * float(i) / float(spokes)
			var at := Vector2(x + sin(angle) * ring, z + cos(angle) * ring)
			if not blocked_at(at.x, at.y):
				return at
		ring += 8.0
	return Vector2(x, z)


# True when solid ground stands between two points.
static func sight_blocked(x0: float, z0: float, x1: float, z1: float) -> bool:
	var length := Vector2(x1 - x0, z1 - z0).length()
	var steps := int(ceil(length / 6.0))
	for i in range(1, steps):
		var t := float(i) / float(steps)
		if blocked_at(lerpf(x0, x1, t), lerpf(z0, z1, t)):
			return true
	return false


# A world with no corridor in it, for the studio tools: open desert as far as
# anything can drive, with the path, the outposts and the railway a thousand
# kilometres off to the east.
static func generate_bare() -> void:
	generate(DEFAULT_SEED, outpost_id(0, KIND_PATH))
	_origin.x -= 1.0e6
	_list_outposts()
	_list_depots()


# --- outposts ----------------------------------------------------------------

# Every outpost of the world the round is in, west to east:
#   "id": String, "kind": KIND_PATH or KIND_RAIL, "border": int
#   "x", "z": float    its spot: where a round starting there puts the car
#   "open": bool       east of the round's start, so a car can park in it
static func outposts() -> Array[Dictionary]:
	_ensure()
	return _outposts


static func outpost_named(id: String) -> Dictionary:
	_ensure()
	for outpost in _outposts:
		if outpost["id"] == id:
			return outpost
	return {}


# The middle of an outpost's yard. Its gate is OUTPOST_HALF_LENGTH west of it.
static func outpost_centre(outpost: Dictionary) -> Vector2:
	return Vector2(float(outpost["x"]) - OUTPOST_EXIT, float(outpost["z"]))


# The open outpost whose gate the car is inside and slow enough to be taken
# in, as its id, or "" when there is none.
static func outpost_parked_in(x: float, z: float, speed: float) -> String:
	_ensure()
	if speed > PARK_MAX_SPEED:
		return ""
	for outpost in _outposts:
		if not outpost["open"]:
			continue
		var dx := x - (float(outpost["x"]) - OUTPOST_EXIT)
		if dx > -OUTPOST_HALF_LENGTH + 1.0 and dx < OUTPOST_PARK_EAST and absf(z - float(outpost["z"])) < OUTPOST_PARK_HALF_WIDTH:
			return outpost["id"]
	return ""


# The next open path outpost along the path from a point, as its id, or ""
# past the last one (the end of Hell).
static func next_outpost_id(x: float, z: float, at: float = -1.0) -> String:
	if at < 0.0:
		at = nearest_path_sample(x, z)
	var border := _next_border(_path.x_at(at))
	if border > _last_biome + 1 or border >= BIOME_ORDER.size():
		return ""
	return outpost_id(border, KIND_PATH)


# The underground world has no outpost at its east end: the path and the
# track both stop at the Terminus. (x, z, radius) of that pit, or ZERO on the
# surface. next_outpost_id() is "" once it is the next stop, and
# distance_to_outpost() then measures to its west gate.
static func terminus() -> Vector3:
	_ensure()
	if not _has_terminus():
		return Vector3.ZERO
	return Vector3(_world_east() - _origin.x, _path_border_z[_last_biome + 1] - _origin.y, TERMINUS_RADIUS)


# Metres still to drive along the path to the next open path outpost (to the
# end of the path, past the last one), counting the way back to the path.
static func distance_to_outpost(x: float, z: float, at: float = -1.0) -> float:
	if at < 0.0:
		at = nearest_path_sample(x, z)
	var gx := x + _origin.x
	var gz := z + _origin.y
	var path_x := _path.x_at(at)
	var goal_x := float(_next_border(path_x)) * BIOME_SPAN - OUTPOST_EXIT
	if _has_terminus() and goal_x > _world_east() - BIOME_SPAN * 0.5:
		goal_x = _world_east() - TERMINUS_RADIUS
	goal_x = minf(goal_x, _world_east())
	var goal := (goal_x - _path.x0) / STEP
	return maxf(0.0, _path.s_at(goal) - _path.s_at(at)) + Vector2(path_x - gx, _path.z_at(at) - gz).length()


# True within `pad` of an outpost's yard or the approach to its gate, and
# inside the Terminus.
static func near_outpost(x: float, z: float, pad: float) -> bool:
	_ensure()
	if _has_terminus():
		var tx := x + _origin.x - _world_east()
		var tz := z + _origin.y - _path_border_z[_last_biome + 1]
		if tx * tx + tz * tz < (TERMINUS_RADIUS + pad) * (TERMINUS_RADIUS + pad):
			return true
	for outpost in _outposts:
		var dx := x - (float(outpost["x"]) - OUTPOST_EXIT)
		if absf(dx) > OUTPOST_CLEAR_RADIUS + OUTPOST_APPROACH + pad:
			continue
		var dz := z - float(outpost["z"])
		var reach := OUTPOST_CLEAR_RADIUS + pad
		if dx * dx + dz * dz < reach * reach:
			return true
		if dx < 0.0 and dx > -OUTPOST_HALF_LENGTH - OUTPOST_APPROACH - pad and absf(dz) < OUTPOST_APPROACH_HALF_WIDTH + pad:
			return true
	return false


# --- the path ----------------------------------------------------------------

# Reuse the fractional sample for multiple queries at the same point this frame.
static func nearest_path_sample(x: float, z: float) -> float:
	_ensure()
	return _path.nearest(x + _origin.x, z + _origin.y)


# The nearest point on the dirt path, for the HUD's arrow back to it.
static func nearest_path_point(x: float, z: float, at: float = -1.0) -> Vector2:
	if at < 0.0:
		at = nearest_path_sample(x, z)
	return Vector2(_path.x_at(at) - _origin.x, _path.z_at(at) - _origin.y)


# The point `metres` further along the path (east) than the nearest point on
# it. Negative looks back west.
static func path_point_ahead(x: float, z: float, metres: float) -> Vector2:
	_ensure()
	var at := _path.nearest(x + _origin.x, z + _origin.y)
	var ahead := _path.sample_at(_path.s_at(at) + metres)
	return Vector2(_path.x_at(ahead) - _origin.x, _path.z_at(ahead) - _origin.y)


# The path as a line to walk. Distance along it is metres of path east of the
# world's west border (the Desert's start outpost, or the foot of the shaft),
# so it means the same place in every round of a run.
#
# (x, z, heading) of the path at a distance along it.
static func path_at(along: float) -> Vector3:
	_ensure()
	var found := _path.at(along)
	return Vector3(found.x - _origin.x, found.y - _origin.y, found.z)


# (distance along the path, metres to the right of it when facing east along
# it: south is positive) of the point of the path nearest a point.
static func path_locate(x: float, z: float) -> Vector2:
	_ensure()
	return _path.locate(x + _origin.x, z + _origin.y)


# Metres from a point to the path's centre line.
static func path_distance(x: float, z: float) -> float:
	_ensure()
	return absf(_path.locate(x + _origin.x, z + _origin.y).y)


# The distance along the path where it crosses a given x.
static func path_along_at_x(x: float) -> float:
	_ensure()
	return _path.s_at(_path.sample_at_x(x + _origin.x)) - _path.zero


# The distance along the path where a biome begins (its west border), so
# "4,600 m into the Plains" is path_at(biome_along(1) + 4600.0).
static func biome_along(biome_index: int) -> float:
	_ensure()
	return _path.s_at(_path.sample_at_x(float(biome_index) * BIOME_SPAN)) - _path.zero


# The distances along the path at which it crosses the track.
static func crossings() -> PackedFloat64Array:
	_ensure()
	return _crossings


# The point where the path crosses a given x.
static func path_point_at_x(x: float) -> Vector2:
	_ensure()
	return Vector2(x, _path.z_at((x + _origin.x - _path.x0) / STEP) - _origin.y)


# The heading the corridor runs in at a point: east, bent to follow the path.
# Raiders are spawned ahead of and alongside this.
static func travel_heading_at(x: float, _z: float) -> float:
	_ensure()
	return atan2(1.0, _path.slope_at(x + _origin.x))


# True within `pad` metres of the path's centre line.
static func near_path(x: float, z: float, pad: float) -> bool:
	_ensure()
	var gx := x + _origin.x
	var gz := z + _origin.y
	var at := (gx - _path.x0) / STEP
	if at < -pad / STEP or at > float(_path.z.size() - 1) + pad / STEP:
		return false
	var off := absf(gz - _path.z_at(at))
	if off < pad:
		return true
	if off >= pad * 2.4:
		# Far north or south of the line here. Where the path turns sharply
		# (Biome.shapes_path) it may still pass close by to the east or west.
		var near_by := false
		var first := maxi(0, int(floor(at - pad / STEP)))
		var last_sample := mini(_path.z.size() - 1, int(ceil(at + pad / STEP)))
		for i in range(first, last_sample):
			if minf(_path.z[i], _path.z[i + 1]) - pad < gz and maxf(_path.z[i], _path.z[i + 1]) + pad > gz:
				near_by = true
				break
		if not near_by:
			return false
	var near := _path.nearest(gx, gz)
	var dx := _path.x_at(near) - gx
	var dz := _path.z_at(near) - gz
	return dx * dx + dz * dz < pad * pad


# (half width in metres, 0 for dirt to 1 for asphalt) of the path where it
# crosses a given x.
static func path_style_at(x: float) -> Vector2:
	_ensure()
	var mix := _zone_mix(x + _origin.x)
	var from: Biome = mix[0]
	var to: Biome = mix[1]
	return Vector2(from.path_half_width, from.path_paved).lerp(Vector2(to.path_half_width, to.path_paved), smoothstep(0.0, 1.0, float(mix[2])))


# Wrecks strewn on each kilometre of path where it crosses a given x.
static func path_wrecks_per_km_at(x: float) -> float:
	_ensure()
	var mix := _zone_mix(x + _origin.x)
	var zone: Biome = mix[1] if float(mix[2]) >= 0.5 else mix[0]
	return zone.path_wrecks_per_km


static func _grid_accelerator() -> RefCounted:
	if ClassDB.class_exists("FastWorld") and ClassDB.class_has_method("FastWorld", "path_coords_grid"):
		return ClassDB.instantiate("FastWorld")
	return null


# For painting the path on a square of ground: for each corner of a grid of
# `side` x `side` corners `cell` metres apart, starting at (x0, z0) and laid
# out row by row along +Z, (metres to the right of the path's centre line when
# facing east along it, metres along the path). Empty when the path does not
# come within `reach` of the square.
static func path_coords_grid(x0: float, z0: float, cell: float, side: int, reach: float) -> PackedVector2Array:
	_ensure()
	var gx0 := x0 + _origin.x
	var gz0 := z0 + _origin.y
	if _fast_world != null:
		return _fast_world.call("path_coords_grid", _path.z, _path.s, _path.x0, STEP, gx0, gz0, cell, side, reach)
	var out := PackedVector2Array()
	var span := cell * float(side - 1)
	var first := maxi(0, int(floor((gx0 - reach - _path.x0) / STEP)))
	var last := mini(_path.z.size() - 2, int(floor((gx0 + span + reach - _path.x0) / STEP)))
	_segments.clear()
	for i in range(first, last + 1):
		var az := _path.z[i]
		var bz := _path.z[i + 1]
		if maxf(az, bz) < gz0 - reach or minf(az, bz) > gz0 + span + reach:
			continue
		_segments.append(float(i))
	if _segments.is_empty():
		return out
	out.resize(side * side)
	for row in side:
		var gz := gz0 + float(row) * cell
		for column in side:
			var gx := gx0 + float(column) * cell
			var best := INF
			var found := Vector2(FAR_FROM_PATH, 0.0)
			for index in _segments:
				var i := int(index)
				var ax := _path.x0 + float(i) * STEP
				var az := _path.z[i]
				var bz := _path.z[i + 1] - az
				var t := clampf(((gx - ax) * STEP + (gz - az) * bz) / (STEP * STEP + bz * bz), 0.0, 1.0)
				var dx := gx - ax - STEP * t
				var dz := gz - az - bz * t
				var d := dx * dx + dz * dz
				if d < best:
					best = d
					# South of an eastbound line is its right-hand side.
					var side_sign := 1.0 if dx * bz - dz * STEP > 0.0 else -1.0
					found = Vector2(side_sign * sqrt(d), lerpf(_path.s[i], _path.s[i + 1], t))
			out[row * side + column] = found
	return out


# --- the railway (read by Rails) ----------------------------------------------

# The x the track is laid between in this world.
static func rail_x_min() -> float:
	_ensure()
	return _rail_west() - _origin.x


static func rail_x_max() -> float:
	_ensure()
	return _rail_east() - _origin.x


static func rail_z_at(x: float) -> float:
	_ensure()
	return _rail_z(x + _origin.x) - _origin.y


# dz/dx of the track.
static func rail_slope_at(x: float) -> float:
	_ensure()
	var gx := x + _origin.x
	return (_rail_z(gx + 0.5) - _rail_z(gx - 0.5))


# The track as a line to walk, as the path is. Distance along it is metres of
# track from its west end in this world: where it leaves the west wall, or the
# buffer stop the Desert's line begins at. (Rails measures its own `s` from
# where the round started; use these for laying things out.)
static func rail_at(along: float) -> Vector3:
	_ensure()
	var found := _rail.at(along)
	return Vector3(found.x - _origin.x, found.y - _origin.y, found.z)


static func rail_locate(x: float, z: float) -> Vector2:
	_ensure()
	return _rail.locate(x + _origin.x, z + _origin.y)


# Include both endpoints of each segment, sharing the boundary sample between
# bins. Linear interpolation cannot escape these z bounds.
static func _store_rail_bounds() -> void:
	_rail_min_z.clear()
	_rail_max_z.clear()
	for first in range(0, _rail.z.size() - 1, RAIL_BIN_SEGMENTS):
		var low := _rail.z[first]
		var high := low
		for i in range(first + 1, mini(first + RAIL_BIN_SEGMENTS + 1, _rail.z.size())):
			low = minf(low, _rail.z[i])
			high = maxf(high, _rail.z[i])
		_rail_min_z.append(low)
		_rail_max_z.append(high)


# Conservative overlap with the sampled track. A chunk or clearance query
# spans at most three bins. A true result still needs a point test.
static func rail_near_rect(x0: float, z0: float, x1: float, z1: float, margin: float) -> bool:
	_ensure()
	var left := x0 + _origin.x - margin - _rail.x0
	var right := x1 + _origin.x + margin - _rail.x0
	if right < 0.0 or left > float(_rail.z.size() - 1) * STEP:
		return false
	var last := _rail_min_z.size() - 1
	var first_bin := clampi(floori(left / RAIL_BIN_WIDTH), 0, last)
	var last_bin := mini(last, floori(right / RAIL_BIN_WIDTH))
	var low := z0 + _origin.y - margin
	var high := z1 + _origin.y + margin
	for i in range(first_bin, last_bin + 1):
		if low <= _rail_max_z[i] and high >= _rail_min_z[i]:
			return true
	return false


# Exact within RAIL_EXACT_RANGE. Farther away the distance to a point on
# the track is a sufficient upper bound for scenery clearance checks.
static func rail_distance(x: float, z: float) -> float:
	if not rail_near_rect(x, z, x, z, RAIL_EXACT_RANGE):
		var gx := x + _origin.x
		var at := clampf(_rail.sample_at_x(gx), 0.0, _rail.last())
		var dx := gx - _rail.x_at(at)
		var dz := z + _origin.y - _rail.z_at(at)
		return sqrt(dx * dx + dz * dz)
	return absf(_rail.locate(x + _origin.x, z + _origin.y).y)


static func rail_along_at_x(x: float) -> float:
	_ensure()
	return _rail.s_at(_rail.sample_at_x(x + _origin.x))


static func rail_length() -> float:
	_ensure()
	return _rail.s[_rail.s.size() - 1]


# Which side of the path the track leaves a biome on: +1 when the railway
# outpost on its east border stands north of the path outpost there, -1 south.
# Safe to ask from Biome.path_offset_at(), while the corridor is being laid out.
static func rail_side(biome_index: int) -> float:
	if _rail_border_z.size() <= biome_index + 1:
		return 1.0
	return 1.0 if _rail_border_z[biome_index + 1] > _path_border_z[biome_index + 1] else -1.0


# How far north of the path outpost on a border the track is there (negative:
# south), for a biome that lays its own path (Biome.lays_path). As safe to
# ask while the corridor is being laid out as rail_side().
static func rail_gap(border: int) -> float:
	if _rail_border_z.size() <= border:
		return OUTPOST_GAP_MIN
	return _rail_border_z[border] - _path_border_z[border]


# Where depots stand on the track: (x, z, 1 when it is an empty junction
# depot or the Desert's first, 0 when it holds a hoard).
static func depot_sites() -> Array[Vector3]:
	_ensure()
	return _depots


# --- layout ------------------------------------------------------------------

static func _ensure() -> void:
	if not _laid_out:
		generate(DEFAULT_SEED, outpost_id(0, KIND_PATH))


static func _lay_corridor() -> void:
	var rng := SimMath.SeededRng.new(run_seed * 7919 + 104729)
	var count := BIOME_ORDER.size()
	_path_border_z.resize(count + 1)
	_rail_border_z.resize(count + 1)
	_junction.resize(count)
	_junction_side.resize(count)
	_path_border_z[0] = 0.0
	_rail_border_z[0] = 0.0
	for b in range(1, count + 1):
		_path_border_z[b] = _path_border_z[b - 1] + (rng.next() * 2.0 - 1.0) * PATH_DRIFT * Biomes.at_index(b - 1).path_drift
		var side := 1.0 if rng.next() < 0.5 else -1.0
		_rail_border_z[b] = _path_border_z[b] + side * lerpf(OUTPOST_GAP_MIN, OUTPOST_GAP_MAX, rng.next())
		if Biomes.at_index(b - 1).rail_straight:
			# The track comes out where it went in, and the path's end moves with
			# it, as far from it and on the same side as it would have been.
			_path_border_z[b] += _rail_border_z[b - 1] - _rail_border_z[b]
			_rail_border_z[b] = _rail_border_z[b - 1]
	for b in count:
		var biome := Biomes.at_index(b)
		var x0 := float(b) * BIOME_SPAN
		# The path passes the depot on the side it leaves toward.
		_junction_side[b] = 1.0 if _path_border_z[b + 1] > _rail_border_z[b + 1] else -1.0
		if b == 0:
			_junction[b] = Vector2(x0 + lerpf(JUNCTION_X_MIN, JUNCTION_X_MAX, rng.next()), _path_border_z[0] + (rng.next() * 2.0 - 1.0) * 250.0)
		else:
			var gap := _rail_border_z[b] - _path_border_z[b]
			_junction[b] = Vector2(
				x0 + clampf(absf(gap) * JUNCTION_X_PER_GAP, JUNCTION_X_MIN, JUNCTION_X_MAX),
				_path_border_z[b] + gap * biome.junction_path_share - _junction_side[b] * JUNCTION_PATH_OFFSET,
			)
		if biome.junction_metres > 0.0:
			_junction[b].x = x0 + biome.junction_metres
		if biome.rail_straight:
			_junction[b].y = _rail_border_z[b]
	_path_phase.resize(PATH_WAVES.size())
	for i in PATH_WAVES.size():
		_path_phase[i] = rng.next() * TAU
	_rail_phase.resize(RAIL_WAVES.size())
	for i in RAIL_WAVES.size():
		_rail_phase[i] = rng.next() * TAU
	# The last track swings away from the path and comes back to the Terminus,
	# stopping at its rim to one side of where the path comes in.
	var last := count - 1
	var swing_side := 1.0 if rng.next() < 0.5 else -1.0
	_rail_border_z[count] = _path_border_z[count] + swing_side * TERMINUS_RAIL_OFFSET
	_junction_side[last] = -swing_side
	_junction[last].y = _path_border_z[last] + (_rail_border_z[last] - _path_border_z[last]) * Biomes.at_index(last).junction_path_share + swing_side * JUNCTION_PATH_OFFSET
	_rail_swing = Vector2(
		lerpf(_junction[last].x, float(count) * BIOME_SPAN, 0.5),
		lerpf(_path_border_z[last], _path_border_z[count], 0.5) + swing_side * lerpf(TERMINUS_RAIL_SWING_MIN, TERMINUS_RAIL_SWING_MAX, rng.next()),
	)


static func _outpost_spot(border: int, kind: String) -> Vector2:
	var x := float(border) * BIOME_SPAN
	if kind == KIND_RAIL:
		return Vector2(x, _rail_border_z[border] + RAIL_OUTPOST_SETBACK)
	return Vector2(x, _path_border_z[border])


static func _list_outposts() -> void:
	_outposts.clear()
	# Hell has no outpost at its far end: the path ends at the final boss.
	for border in range(_first_biome, mini(_last_biome + 1, BIOME_ORDER.size() - 1) + 1):
		for kind: String in [KIND_PATH, KIND_RAIL]:
			if border == 0 and kind == KIND_RAIL:
				continue
			var spot := _outpost_spot(border, kind) - _origin
			_outposts.append({
				"id": outpost_id(border, kind),
				"kind": kind,
				"border": border,
				"x": spot.x,
				"z": spot.y,
				"open": border > round_biome,
			})


static func _list_depots() -> void:
	_depots.clear()
	var rng := SimMath.SeededRng.new(run_seed * 31337 + 7)
	for b in BIOME_ORDER.size():
		var sites: Array[Vector3] = [Vector3(_junction[b].x, 0.0, 1.0)]
		var end := float(b + 1) * BIOME_SPAN - DEPOT_BORDER_GAP
		var gx := _junction[b].x + lerpf(DEPOT_FIRST_MIN, DEPOT_FIRST_MAX, rng.next())
		var sheet := Biomes.at_index(b)
		while gx < end:
			# A site too near the path is dropped, or, where the biome wants
			# every hoard (Biome.depots_certain), moved east to open ground.
			var at := gx
			while sheet.depots_certain and at < end and absf(_path_z(at) - _rail_z(at)) <= DEPOT_PATH_GAP * 2.0:
				at += DEPOT_SLIDE
			if at < end and absf(_path_z(at) - _rail_z(at)) > DEPOT_PATH_GAP * 2.0:
				sites.append(Vector3(at, 0.0, 0.0))
			gx = at + sheet.depot_spacing * (1.0 + (rng.next() * 2.0 - 1.0) * DEPOT_JITTER)
		if b < _first_biome or b > _last_biome:
			continue
		for site in sites:
			_depots.append(Vector3(site.x - _origin.x, _rail_z(site.x) - _origin.y, site.z))


static func _store_lines() -> void:
	var west := float(_first_biome) * BIOME_SPAN
	_path.store(west - PATH_LEAD, _world_east() + (0.0 if _has_terminus() else PATH_TAIL), false)
	_path.zero = _path.s_at(_path.sample_at_x(west))
	_rail.store(_rail_west(), _rail_east(), true)
	_rail.zero = 0.0
	_store_rail_bounds()
	# Where the two cross: a change of side from one path sample to the next.
	_crossings.clear()
	var side_before := 0.0
	for i in _path.z.size():
		var gx := _path.x_at(float(i))
		if gx < _rail_west() or gx > _rail_east():
			continue
		var side := signf(_path.z[i] - _rail_z(gx))
		if side_before != 0.0 and side != 0.0 and side != side_before:
			_crossings.append(_path.s[i] - _path.zero)
		if side != 0.0:
			side_before = side


static func _world_east() -> float:
	return float(_last_biome + 1) * BIOME_SPAN


# The underground world ends at the Terminus, where the path stops.
static func _has_terminus() -> bool:
	return _first_biome > 0


static func _rail_west() -> float:
	if _first_biome == 0:
		return _junction[0].x - DESERT_RAIL_LEAD
	return float(_first_biome) * BIOME_SPAN - OUTPOST_EXIT - OUTPOST_HALF_LENGTH


static func _rail_east() -> float:
	return _world_east() - TERMINUS_RAIL_SETBACK if _has_terminus() else _world_east() + 20.0


# A smooth line from waypoint a to waypoint c with the waves added.
static func _wandering(gx: float, a: Vector2, c: Vector2, waves: Array[Vector2], phases: PackedFloat64Array, gain: float, sweep: float = 1.0) -> float:
	var z := lerpf(a.y, c.y, smoothstep(a.x, c.x, gx))
	var from_a := gx - a.x - STRAIGHT_NEAR_WAYPOINT
	var from_c := c.x - gx - STRAIGHT_NEAR_WAYPOINT
	if from_a <= 0.0 or from_c <= 0.0 or gain <= 0.0:
		return z
	for i in waves.size():
		var wave := waves[i]
		# Eased in from each end separately, so a stretch too short for the
		# wave to reach full swing still has no kink in the middle.
		var ramp := maxf(wave.x * RAMP_PER_SWING, wave.y * RAMP_PER_WAVE) * sweep
		z += gain * sweep * wave.x * sin(gx / (wave.y * sweep) + phases[i]) * smoothstep(0.0, ramp, from_a) * smoothstep(0.0, ramp, from_c)
	return z


# The path's corridor z at corridor x.
static func _path_z(gx: float) -> float:
	var b := clampi(int(floor(gx / BIOME_SPAN)), 0, BIOME_ORDER.size() - 1)
	var x0 := float(b) * BIOME_SPAN
	var gain := Biomes.at_index(b).path_wander
	var sweep := Biomes.at_index(b).path_sweep
	var beside := Vector2(_junction[b].x, _junction[b].y + _junction_side[b] * JUNCTION_PATH_OFFSET)
	# The biome's own bends, on top of the wander (Biome.path_offset_at).
	var own := Biomes.at_index(b).path_offset_at(clampf(gx - x0, 0.0, BIOME_SPAN))
	if Biomes.at_index(b).lays_path:
		return _path_border_z[b] + own
	if gx < beside.x:
		return own + _wandering(maxf(gx, x0), Vector2(x0, _path_border_z[b]), beside, PATH_WAVES, _path_phase, gain, sweep)
	return own + _wandering(minf(gx, x0 + BIOME_SPAN), beside, Vector2(x0 + BIOME_SPAN, _path_border_z[b + 1]), PATH_WAVES, _path_phase, gain, sweep)


# The track's corridor z at corridor x. The Desert has none west of its first
# depot; there this runs straight on.
static func _rail_z(gx: float) -> float:
	var last := BIOME_ORDER.size() - 1
	var b := clampi(int(floor(gx / BIOME_SPAN)), 0, last)
	var x0 := float(b) * BIOME_SPAN
	var gain := Biomes.at_index(b).rail_wander
	var at := _junction[b]
	if gx < at.x:
		if b == 0:
			return at.y
		return _wandering(maxf(gx, x0), Vector2(x0, _rail_border_z[b]), at, RAIL_WAVES, _rail_phase, gain)
	if b == last:
		if gx < _rail_swing.x:
			return _wandering(gx, at, _rail_swing, RAIL_WAVES, _rail_phase, gain)
		var end := Vector2(x0 + BIOME_SPAN - TERMINUS_RAIL_SETBACK, _rail_border_z[b + 1])
		return _wandering(minf(gx, end.x), _rail_swing, end, RAIL_WAVES, _rail_phase, gain)
	return _wandering(minf(gx, x0 + BIOME_SPAN), at, Vector2(x0 + BIOME_SPAN, _rail_border_z[b + 1]), RAIL_WAVES, _rail_phase, gain)


static func _has_rail(gx: float) -> bool:
	return _first_biome > 0 or gx > _junction[0].x - DESERT_RAIL_LEAD


# (biome index before, biome index after, how far into the second) at corridor x.
static func _border_mix(gx: float) -> Vector3:
	var index := clampi(int(floor(gx / BIOME_SPAN)), _first_biome, _last_biome)
	var into := gx - float(index) * BIOME_SPAN
	var half := BORDER_BLEND * 0.5
	if into < half and index > _first_biome:
		return Vector3(float(index - 1), float(index), into / BORDER_BLEND + 0.5)
	if into > BIOME_SPAN - half and index < _last_biome:
		return Vector3(float(index), float(index + 1), (into - BIOME_SPAN) / BORDER_BLEND + 0.5)
	return Vector3(float(index), float(index), 0.0)


# The Biome laid out at corridor x inside biome `index`: the biome itself, or
# the stretch it opens on.
static func _zone_of(index: int, gx: float) -> Biome:
	var biome := Biomes.at_index(index)
	if biome.opening != null and gx - float(index) * BIOME_SPAN < biome.opening_metres:
		return biome.opening
	return biome


# [Biome before, Biome after, how far into the second] at corridor x, across
# borders and across the end of an opening stretch.
static func _zone_mix(gx: float) -> Array:
	var mix := _border_mix(gx)
	var from := _zone_of(int(mix.x), gx)
	if mix.z > 0.0:
		return [from, _zone_of(int(mix.y), gx), mix.z]
	var biome := Biomes.at_index(int(mix.x))
	if biome.opening != null:
		var past := gx - float(int(mix.x)) * BIOME_SPAN - biome.opening_metres
		if absf(past) < BORDER_BLEND * 0.5:
			return [biome.opening, biome, past / BORDER_BLEND + 0.5]
	return [from, from, 0.0]


static func _open_half_width(gx: float, mix: Array) -> float:
	var into := gx - floorf(gx / BIOME_SPAN) * BIOME_SPAN
	var blending := float(mix[2]) > 0.0
	# In a blend band the biome on the far side is asked about its own edge.
	var from: float = (mix[0] as Biome).open_half_width_at(BIOME_SPAN if blending and into < BIOME_SPAN * 0.5 else into)
	var to: float = (mix[1] as Biome).open_half_width_at(0.0 if blending and into > BIOME_SPAN * 0.5 else into)
	from = OPEN_EVERYWHERE if from <= 0.0 else from
	to = OPEN_EVERYWHERE if to <= 0.0 else to
	if from >= OPEN_EVERYWHERE and to >= OPEN_EVERYWHERE:
		return OPEN_EVERYWHERE
	# A cave mouth opens out over the blend band.
	return lerpf(minf(from, 700.0), minf(to, 700.0), float(mix[2])) if blending else from


# The border the next open path outpost stands on, for a point of the path.
static func _next_border(path_gx: float) -> int:
	return maxi(int(floor((path_gx + OUTPOST_EXIT) / BIOME_SPAN)), round_biome) + 1


# Distance from a point to the path or the track, taking the line as straight
# near the point. Good to a few metres within a hundred or so.
static func _rough_distance(gx: float, gz: float, to_rail: bool) -> float:
	var slope := (_rail_z(gx + 0.5) - _rail_z(gx - 0.5)) if to_rail else _path.slope_at(gx)
	var off := gz - (_rail_z(gx) if to_rail else _path.z_at((gx - _path.x0) / STEP))
	return absf(off) / sqrt(1.0 + slope * slope)


# A line that runs east across the world as a z for every x: the path, or the
# track. Stored as samples STEP metres of x apart, in corridor coordinates.
class Line:
	var x0 := 0.0 # corridor x of the first sample
	var z := PackedFloat64Array() # corridor z at each sample
	var s := PackedFloat64Array() # metres of line from the first sample
	var zero := 0.0 # the s that counts as distance 0 along the line

	func store(from_x: float, to_x: float, of_rail: bool) -> void:
		x0 = from_x
		var count := maxi(2, int(ceil((to_x - from_x) / STEP)) + 1)
		z.resize(count)
		s.resize(count)
		var length := 0.0
		var before := 0.0
		for i in count:
			var here := Route._rail_z(x0 + float(i) * STEP) if of_rail else Route._path_z(x0 + float(i) * STEP)
			if i > 0:
				length += sqrt(STEP * STEP + (here - before) * (here - before))
			z[i] = here
			s[i] = length
			before = here

	func last() -> float:
		return float(z.size() - 1)

	func x_at(sample: float) -> float:
		return x0 + sample * STEP

	func sample_at_x(gx: float) -> float:
		return (gx - x0) / STEP

	func z_at(sample: float) -> float:
		return _lerp(z, sample)

	func s_at(sample: float) -> float:
		return _lerp(s, sample)

	func slope_at(gx: float) -> float:
		var i := clampi(int(floor((gx - x0) / STEP)), 0, z.size() - 2)
		return (z[i + 1] - z[i]) / STEP

	func _lerp(tab: PackedFloat64Array, sample: float) -> float:
		var f := clampf(sample, 0.0, float(tab.size() - 1) - 0.0001)
		var i := int(f)
		return lerpf(tab[i], tab[i + 1], f - float(i))

	# The sample (fractional) nearest a corridor point.
	func nearest(gx: float, gz: float) -> float:
		if Route._can_nearest:
			return Route._fast_world.call(&"nearest_path_sample", z, x0, STEP, gx, gz)
		var end := last()
		var here := clampf((gx - x0) / STEP, 0.0, end)
		# The line is a z over x, so its nearest point is no further along x
		# than the point is from the line straight north or south.
		var off := absf(gz - z_at(here)) + absf(x_at(here) - gx)
		if off < 0.05:
			return here
		var low := maxf(0.0, here - off / STEP)
		var high := minf(end, here + off / STEP)
		var best := here
		var best_sq := INF
		var steps := clampi(int(ceil(high - low)), 2, 48)
		var stride := (high - low) / float(steps)
		for _pass in 4:
			for i in steps + 1:
				var at := clampf(low + stride * float(i), 0.0, end)
				var dx := x_at(at) - gx
				var dz := z_at(at) - gz
				var d := dx * dx + dz * dz
				if d < best_sq:
					best_sq = d
					best = at
			if stride <= 0.02:
				break
			low = best - stride
			steps = 8
			stride = stride * 2.0 / float(steps)
		return best

	# The sample (fractional) a given s along the line.
	func sample_at(length: float) -> float:
		var low := 0
		var high := s.size() - 1
		if length <= 0.0:
			return 0.0
		if length >= s[high]:
			return float(high)
		while high - low > 1:
			var mid := (low + high) >> 1
			if s[mid] <= length:
				low = mid
			else:
				high = mid
		return float(low) + (length - s[low]) / (s[high] - s[low])

	# (x, z, heading) in corridor coordinates at a distance along the line.
	func at(along: float) -> Vector3:
		var sample := sample_at(along + zero)
		var gx := x_at(sample)
		return Vector3(gx, z_at(sample), atan2(1.0, slope_at(gx)))

	# (distance along, metres to the right of the line facing east along it)
	# of a corridor point.
	func locate(gx: float, gz: float) -> Vector2:
		var sample := nearest(gx, gz)
		var on_x := x_at(sample)
		var dx := gx - on_x
		var dz := gz - z_at(sample)
		# North of an eastbound line is its left.
		var left := dz - slope_at(on_x) * dx
		return Vector2(s_at(sample) - zero, (-1.0 if left > 0.0 else 1.0) * sqrt(dx * dx + dz * dz))
