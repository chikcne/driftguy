class_name SuburbPlan
extends RefCounted

# Where everything in the Suburban zone stands: the Highway's line, the exit
# ramp, the Parkway's staircase through the street grid, and what is on every
# lot. All of it is a pure function of a position and the run's seed, so a
# place is the same each time its ground streams in and the same in every
# round of a run. Brief: design/biomes/suburban.md.
#
# Coordinates here are the biome's own: `bx` is metres east of its west
# border and `bz` metres north of the street its outposts stand on. local()
# turns a round position into them and world() back.
#
# The grid. Avenues run north-south every 112 m from GRID_FROM; streets run
# east-west every 84 m. Block (i, j) lies east of avenue i and north of street
# j. Each block has two rows of six lots: row 0 faces the street to its
# south, row 1 the street to its north, with an alley between their yards.

const BIOME := 3

const HIGHWAY_FROM := 400.0
const TOLL_AT := 2600.0
const EXIT_AT := 5050.0
const SPAN_AT := 5200.0 # the Fallen Span, on the highway's old line
const RAMP_TO := 5290.0
const STRIP_TO := 6400.0
const GRID_FROM := 6404.0 # the first avenue's centre line
const GRID_TO := 21600.0
const OUTER_TO := 11000.0
const TRACT_TO := 17000.0
const HIGHWAY_HALF := 12.6
const WAVE_FROM := 110.0
const WAVE_FULL := 800.0
const WAVE_FADE := 3700.0
const WAVE_END := 4400.0

const BLOCK_X := 112.0
const BLOCK_Z := 84.0
const EDGE := 6.8 # a block's edge from a road's centre line: 4.6 of asphalt and 2.2 of pavement
const ROAD_HALF := 4.6
const PARKWAY_HALF := 7.2
const PARKWAY_EDGE := 9.6
const BLOCK_WIDE := 98.4
const BLOCK_DEEP := 70.4
const LOT := 16.4
const LOTS := 6
const LAWN := 6.0
const HOUSE_WIDE := 10.0
const HOUSE_DEEP := 8.4
const PARKWAY_SETBACK := 2.8 # houses on the Parkway stand this much further back
const ALLEY_HALF := 4.0
const ALLEY_V := 35.2 # the alley's centre line, north of the block's south edge
const AVENUES := 135 # the last avenue the Parkway may turn at
const LAST_BLOCK := 139
const LEG_STEP := 4.0 # a leg of the Parkway crosses its avenue's centre line over this much either side
const STREETS_OUT := 5 # the Parkway stays within this many streets of the outposts' own
const NEAR_TRACK_AVENUES := 44 # west of this avenue it keeps to the side away from the railway

# Districts.
const HIGHWAY := 0
const OUTER := 1
const TRACT := 2
const INNER := 3

# What a lot holds.
const LOT_EMPTY := 0 # a burnt slab
const LOT_HOUSE := 1
const LOT_SHELL := 2
const LOT_RUIN := 3
const LOT_OPEN := 4 # kept clear: beside a leg of the Parkway or outside one of its corners

# What stands in the gap between two lots.
const GAP_OPEN := 0
const GAP_SOFT := 1 # a wreck on the drive
const GAP_HARD := 2 # rubble, a shed, a garage

# By district: [houses, shells, ruins] as shares (the rest are empty lots),
# open gaps of a row's five, the chance of one more, garages per house, the
# chance a block's alley is blocked, and street pinches per block.
const MIX := {
	OUTER: {"lots": [0.5, 0.15, 0.17], "open": 2, "open_chance": 0.0, "garage": 0.0, "alley_blocked": 0.15, "pinch": 0.33},
	TRACT: {"lots": [0.48, 0.17, 0.25], "open": 1, "open_chance": 0.0, "garage": 1.0 / 14.0, "alley_blocked": 0.25, "pinch": 0.5},
	INNER: {"lots": [0.42, 0.16, 0.36], "open": 0, "open_chance": 0.6, "garage": 0.1, "alley_blocked": 0.4, "pinch": 1.0},
}

const CHECKPOINT_BLOCKS := Vector2i(6, 8) # blocks of Parkway between checkpoints
const CHECKPOINT_LOT := 3 # the lot a checkpoint stands in front of
const STRIP_CHECKPOINT := 6300.0
const GARAGE_DOOR := Vector2(3.1, 4.3) # the doorway of SuburbProps.house_garage(), to the right of and out from its middle

static var _seed := -1
static var _built := false
static var _away := -1.0 # the side of the highway the exit drops to: away from the railway
static var _phase_a := 0.0
static var _phase_b := 0.0
static var _east_of := PackedInt32Array() # the street the Parkway follows east of each avenue
static var _jogs: Array[Vector3i] = [] # (avenue, street it leaves, street it joins)
static var _open_lots := {} # lot key -> true
static var _forced_lots := {} # lot key -> true: a house, whatever the dice say
static var _checkpoints: Array[Dictionary] = []
static var _rows := {}
static var _origin := Vector2.INF # the round's origin when _base was worked out
static var _base := Vector2.ZERO # (bx, bz) = (0, 0) in round coordinates


class Row:
	extends RefCounted
	var i := 0
	var j := 0
	var row := 0
	var district := OUTER
	var kinds := PackedByteArray()
	var gaps := PackedByteArray()
	var garage := -1 # the lot whose house has a garage the Watch use, or -1
	var setback := 0.0
	var house_bz := 0.0 # the houses' centre line
	var facing := 1.0 # +1 when the row's street is north of it, -1 south
	var street := 0 # the street it faces
	var west := 0.0 # bx of lot 0's west edge

	func lot_bx(k: int) -> float:
		return west + (float(k) + 0.5) * LOT

	func gap_bx(g: int) -> float:
		return west + float(g + 1) * LOT

	# bz of the kerb-side face of its houses.
	func front_bz() -> float:
		return house_bz + facing * HOUSE_DEEP * 0.5

	func solid(k: int) -> bool:
		var kind := kinds[k]
		return kind == LOT_HOUSE or kind == LOT_SHELL or kind == LOT_RUIN

	# Whether a car can get from the street to the yards between lots g and
	# g + 1: nothing stands in the gap, or one of the two lots is bare.
	func gap_is_door(g: int) -> bool:
		return gaps[g] == GAP_OPEN and kinds[g] != LOT_RUIN and kinds[g + 1] != LOT_RUIN


# --- the plan itself ---------------------------------------------------------

static func ensure() -> void:
	if _built and _seed == Route.run_seed:
		return
	_built = true
	_seed = Route.run_seed
	_rows.clear()
	_open_lots.clear()
	_forced_lots.clear()
	_checkpoints.clear()
	_jogs.clear()
	_origin = Vector2.INF
	_away = -Route.rail_side(BIOME)
	var rng := SimMath.SeededRng.new(_seed * 40503 + 977)
	_phase_a = rng.next() * TAU
	_phase_b = rng.next() * TAU

	# The staircase. The Parkway runs east for five to nine blocks, turns up
	# or down an avenue for one or two, and runs east again; it ends on the
	# outposts' own street.
	_east_of.resize(LAST_BLOCK + 2)
	var street := int(_away)
	var at := 0
	var last_dir := int(_away)
	var endgame := AVENUES - 30
	while true:
		var run := 5 + int(floor(rng.next() * 5.0))
		if at + run >= endgame - 4:
			run = 5
		var turn_at := at + run
		if turn_at > AVENUES - 4:
			break
		var dir := -last_dir if rng.next() < 0.65 else last_dir
		var step := 2 if rng.next() < 0.35 else 1
		if turn_at >= endgame:
			if street == 0:
				break
			dir = -signi(street)
			step = mini(2, absi(street))
		else:
			var low := -STREETS_OUT
			var high := STREETS_OUT
			if turn_at < NEAR_TRACK_AVENUES:
				low = 1 if _away > 0.0 else -STREETS_OUT
				high = STREETS_OUT if _away > 0.0 else -1
			if street + dir * step < low or street + dir * step > high:
				dir = -dir
			if street + dir * step < low or street + dir * step > high:
				step = 1
			if street + dir * step < low or street + dir * step > high:
				dir = -dir
		for a in range(at, turn_at):
			_east_of[a] = street
		_jogs.append(Vector3i(turn_at, street, street + dir * step))
		street += dir * step
		last_dir = dir
		at = turn_at
	for a in range(at, _east_of.size()):
		_east_of[a] = street
	# A staircase that has not come home by the end jogs there in one go.
	if street != 0:
		_jogs.append(Vector3i(AVENUES - 3, street, 0))
		for a in range(AVENUES - 3, _east_of.size()):
			_east_of[a] = 0

	for jog in _jogs:
		_clear_round_jog(jog)
	_site_checkpoints(rng)


# Lots beside a leg and outside each of its two corners are kept clear, so the
# road is wide where it turns and an overshoot ends on grass.
static func _clear_round_jog(jog: Vector3i) -> void:
	var a := jog.x
	var dir := signi(jog.z - jog.y)
	var low := mini(jog.y, jog.z)
	var high := maxi(jog.y, jog.z)
	for j in range(low, high):
		for row in 2:
			_open_lots[lot_key(a - 1, j, row, LOTS - 1)] = true
			_open_lots[lot_key(a, j, row, 0)] = true
	# The corner it turns off its street at: the far side of that street.
	_clear_outside(a, jog.y, -dir)
	# The corner it turns onto the next street at: the side beyond it.
	_clear_outside(a, jog.z, dir)


static func _clear_outside(a: int, street: int, side: int) -> void:
	var j := street if side > 0 else street - 1
	var row := 0 if side > 0 else 1
	_open_lots[lot_key(a - 1, j, row, LOTS - 1)] = true
	_open_lots[lot_key(a, j, row, 0)] = true
	_open_lots[lot_key(a, j, row, 1)] = true


static func _site_checkpoints(rng: SimMath.SeededRng) -> void:
	# The first is on the Strip, in the open, to be learned from.
	_checkpoints.append({
		"key": "strip", "bx": STRIP_CHECKPOINT, "bz": _away * BLOCK_Z, "gate_side": -1.0,
		"half_road": PARKWAY_HALF, "front": PARKWAY_EDGE + 4.0, "first": true, "district": HIGHWAY,
	})
	var a := 3
	while a < AVENUES - 2:
		# Never in the block after a corner or the one before the next.
		if not _turns_at(a) and not _turns_at(a + 1):
			var street := _east_of[a]
			var bx := avenue_bx(a) + EDGE + (float(CHECKPOINT_LOT) + 0.5) * LOT
			_checkpoints.append({
				"key": "cp%d" % a, "bx": bx, "bz": float(street) * BLOCK_Z,
				"gate_side": 1.0 if rng.next() < 0.5 else -1.0,
				"half_road": PARKWAY_HALF, "front": PARKWAY_EDGE + LAWN, "first": false,
				"district": district_at(bx),
			})
			_forced_lots[lot_key(a, street, 0, CHECKPOINT_LOT)] = true
			_forced_lots[lot_key(a, street - 1, 1, CHECKPOINT_LOT)] = true
			a += CHECKPOINT_BLOCKS.x + int(floor(rng.next() * float(CHECKPOINT_BLOCKS.y - CHECKPOINT_BLOCKS.x + 1)))
		else:
			a += 1


static func _turns_at(a: int) -> bool:
	for jog in _jogs:
		if jog.x == a:
			return true
	return false


# --- the path ---------------------------------------------------------------

# bz of the path's centre line at bx: Biome.path_offset_at().
static func path_bz(bx: float) -> float:
	ensure()
	if bx <= WAVE_FROM:
		return 0.0
	if bx < WAVE_END:
		# The highway bends gently: never more than 12 degrees off east.
		var swing := smoothstep(WAVE_FROM, WAVE_FULL, bx) * (1.0 - smoothstep(WAVE_FADE, WAVE_END, bx))
		return swing * (50.0 * sin(bx / 420.0 + _phase_a) + 14.0 * sin(bx / 170.0 + _phase_b))
	if bx <= EXIT_AT:
		return 0.0
	if bx < RAMP_TO:
		return _away * BLOCK_Z * smoothstep(EXIT_AT, RAMP_TO, bx)
	var a := clampi(int(round((bx - GRID_FROM) / BLOCK_X)), 0, _east_of.size() - 1)
	var off := bx - avenue_bx(a)
	var west := float(_east_of[a - 1]) if a > 0 else _away
	var east := float(_east_of[a])
	return BLOCK_Z * lerpf(west, east, clampf((off + LEG_STEP) / (LEG_STEP * 2.0), 0.0, 1.0))


static func avenue_bx(a: int) -> float:
	return GRID_FROM + float(a) * BLOCK_X


# The street the Parkway follows east of avenue `a`.
static func parkway_street(a: int) -> int:
	ensure()
	if a < 0:
		return int(_away)
	return _east_of[mini(a, _east_of.size() - 1)]


# The jogs of the staircase: (avenue, street it leaves, street it joins).
static func jogs() -> Array[Vector3i]:
	ensure()
	return _jogs


# The side of the highway its exit drops to: +1 north, -1 south.
static func exit_side() -> float:
	ensure()
	return _away


static func checkpoints() -> Array[Dictionary]:
	ensure()
	return _checkpoints


# The checkpoints within `reach` of a point: the Parkway's own, and those on
# other streets, one stretch between avenues in 8 in the Outer Estates, one
# in 5 in the Tract and one in 3 in the Inner Ring.
static func checkpoints_near(bx: float, bz: float, reach: float) -> Array[Dictionary]:
	ensure()
	var out: Array[Dictionary] = []
	for site in _checkpoints:
		if absf(float(site["bx"]) - bx) < reach and absf(float(site["bz"]) - bz) < reach:
			out.append(site)
	for i in range(int(floor((bx - reach - GRID_FROM) / BLOCK_X)), int(floor((bx + reach - GRID_FROM) / BLOCK_X)) + 1):
		if i < 2 or i > AVENUES - 2:
			continue
		var at := avenue_bx(i) + EDGE + (float(CHECKPOINT_LOT) + 0.5) * LOT
		var district := district_at(at)
		var chance := 1.0 / 8.0 if district == OUTER else (0.2 if district == TRACT else 1.0 / 3.0)
		for s in range(int(ceil((bz - reach) / BLOCK_Z)), int(floor((bz + reach) / BLOCK_Z)) + 1):
			if s == parkway_street(i) or _dice(i, s, 0, 0, 51) >= chance:
				continue
			out.append({
				"key": "side%d:%d" % [i, s], "bx": at, "bz": float(s) * BLOCK_Z,
				"gate_side": 1.0 if _dice(i, s, 0, 0, 52) < 0.5 else -1.0,
				"half_road": ROAD_HALF, "front": EDGE + LAWN, "first": false, "district": district,
			})
	return out


# The garages the Watch use within `reach` of a point: (bx, bz) of the middle
# of the doorway and the way out, +1 north or -1 south.
static func garages_near(bx: float, bz: float, reach: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in range(int(floor((bx - reach - GRID_FROM) / BLOCK_X)), int(floor((bx + reach - GRID_FROM) / BLOCK_X)) + 1):
		if not has_block(i):
			continue
		for j in range(int(floor((bz - reach) / BLOCK_Z)), int(floor((bz + reach) / BLOCK_Z)) + 1):
			for row in 2:
				var plan := row_of(i, j, row)
				if plan.garage < 0:
					continue
				var at := Vector3(plan.lot_bx(plan.garage) + plan.facing * GARAGE_DOOR.x, plan.house_bz + plan.facing * GARAGE_DOOR.y, plan.facing)
				if absf(at.x - bx) < reach and absf(at.y - bz) < reach:
					out.append(at)
	return out


static func district_at(bx: float) -> int:
	if bx < STRIP_TO:
		return HIGHWAY
	if bx < OUTER_TO:
		return OUTER
	return TRACT if bx < TRACT_TO else INNER


# --- round coordinates ---------------------------------------------------------

static func _sync() -> void:
	ensure()
	var origin := Route.round_origin()
	if origin == _origin:
		return
	_origin = origin
	var outpost := Route.outpost_named(Route.outpost_id(BIOME, Route.KIND_PATH))
	_base = Vector2(Route.biome_x(BIOME), float(outpost.get("z", 0.0)))


# (bx, bz) of a round position.
static func local(x: float, z: float) -> Vector2:
	_sync()
	return Vector2(x - _base.x, z - _base.y)


# The round position of (bx, bz).
static func world(bx: float, bz: float) -> Vector2:
	_sync()
	return Vector2(bx + _base.x, bz + _base.y)


# A point two roads of the grid cross at, in round coordinates.
static func grid_origin() -> Vector2:
	return world(GRID_FROM, 0.0)


# --- lots --------------------------------------------------------------------

static func lot_key(i: int, j: int, row: int, k: int) -> int:
	return (((i + 64) * 4096 + (j + 2048)) * 2 + row) * 8 + k


static func _dice(i: int, j: int, row: int, k: int, salt: int) -> float:
	return SimMath.hash2(i * 73 + k * 7 + salt * 131 + _seed, j * 91 + row * 17 + salt * 29)


# Whether the grid has a block (i, .).
static func has_block(i: int) -> bool:
	return i >= 0 and i <= LAST_BLOCK


# Where a fallen house blocks the alley of block (i, j), or INF: open end to end.
static func alley_ruin_bx(i: int, j: int) -> float:
	var plan := row_of(i, j, 0)
	if _dice(i, j, 0, 0, 41) >= float((MIX[plan.district] as Dictionary)["alley_blocked"]):
		return INF
	return plan.west + BLOCK_WIDE * lerpf(0.35, 0.65, _dice(i, j, 0, 0, 42))


# One row of six lots: row 0 or 1 of block (i, j).
static func row_of(i: int, j: int, row: int) -> Row:
	ensure()
	var key := lot_key(i, j, row, 0)
	if _rows.has(key):
		return _rows[key]
	if _rows.size() > 4000:
		_rows.clear()
	var plan := Row.new()
	plan.i = i
	plan.j = j
	plan.row = row
	plan.west = avenue_bx(i) + EDGE
	plan.district = maxi(OUTER, district_at(plan.west + BLOCK_WIDE * 0.5))
	plan.street = j if row == 0 else j + 1
	plan.facing = -1.0 if row == 0 else 1.0
	plan.setback = PARKWAY_SETBACK if parkway_street(i) == plan.street else 0.0
	var street_bz := float(plan.street) * BLOCK_Z
	plan.house_bz = street_bz - plan.facing * (EDGE + LAWN + plan.setback + HOUSE_DEEP * 0.5)
	var mix: Dictionary = MIX[plan.district]
	var shares: Array = mix["lots"]
	# The suburb thins out where it gives way to the city.
	var thin := smoothstep(GRID_TO - 100.0, GRID_TO + 300.0, plan.west)
	plan.kinds.resize(LOTS)
	plan.gaps.resize(LOTS - 1)
	for k in LOTS:
		var key_k := lot_key(i, j, row, k)
		var roll := _dice(i, j, row, k, 1)
		var kind := LOT_EMPTY
		if roll < float(shares[0]):
			kind = LOT_HOUSE
		elif roll < float(shares[0]) + float(shares[1]):
			kind = LOT_SHELL
		elif roll < float(shares[0]) + float(shares[1]) + float(shares[2]):
			kind = LOT_RUIN
		if thin > 0.0 and _dice(i, j, row, k, 9) < thin:
			kind = LOT_EMPTY if kind == LOT_HOUSE else LOT_RUIN
		if _forced_lots.has(key_k):
			kind = LOT_HOUSE
		elif _open_lots.has(key_k):
			kind = LOT_OPEN
		plan.kinds[k] = kind
		if kind == LOT_HOUSE and plan.garage < 0 and not _forced_lots.has(key_k) and _dice(i, j, row, k, 5) < float(mix["garage"]):
			plan.garage = k
	# Which of the five gaps are open, blocked by a wreck, or blocked for good.
	var open := int(mix["open"]) + (1 if _dice(i, j, row, 0, 3) < float(mix["open_chance"]) else 0)
	var order: Array[int] = [0, 1, 2, 3, 4]
	order.sort_custom(func(a: int, b: int) -> bool: return _dice(i, j, row, a, 2) < _dice(i, j, row, b, 2))
	for n in order.size():
		plan.gaps[order[n]] = GAP_OPEN if n < open else (GAP_SOFT if n == open else GAP_HARD)
	_rows[key] = plan
	return plan


# The block a point is in and where in it: (i, j, u, v) with u metres east of
# the block's west edge and v metres north of its south edge. u or v is
# negative, or past the block's size, on a road.
static func block_at(bx: float, bz: float) -> Vector4:
	var i := floorf((bx - GRID_FROM) / BLOCK_X)
	var j := floorf(bz / BLOCK_Z)
	return Vector4(i, j, bx - GRID_FROM - i * BLOCK_X - EDGE, bz - j * BLOCK_Z - EDGE)


static func in_grid(bx: float) -> bool:
	return bx >= GRID_FROM - EDGE and bx < avenue_bx(LAST_BLOCK + 1)


# The row a point inside a block belongs to, or null on a road, in the alley
# or off the grid.
static func row_at(bx: float, bz: float) -> Row:
	if not in_grid(bx):
		return null
	var at := block_at(bx, bz)
	if at.z < 0.0 or at.z >= BLOCK_WIDE or at.w < 0.0 or at.w >= BLOCK_DEEP or not has_block(int(at.x)):
		return null
	if absf(at.w - ALLEY_V) < ALLEY_HALF:
		return null
	return row_of(int(at.x), int(at.y), 0 if at.w < ALLEY_V else 1)


# Whether the Parkway runs along the road nearest a point.
static func on_parkway(bx: float, bz: float, pad: float = PARKWAY_EDGE) -> bool:
	ensure()
	if absf(bz - path_bz(bx)) < pad:
		return true
	# A leg: the path's z is steep there, so look along the avenue instead.
	var a := int(round((bx - GRID_FROM) / BLOCK_X))
	if a < 1 or a >= _east_of.size() or absf(bx - avenue_bx(a)) > pad + LEG_STEP:
		return false
	var low := float(mini(_east_of[a - 1], _east_of[a])) * BLOCK_Z
	var high := float(maxi(_east_of[a - 1], _east_of[a])) * BLOCK_Z
	return low != high and bz > low - pad and bz < high + pad


# --- shelter -------------------------------------------------------------------

# How well the place holds smoke, 0 to 1: nothing in the open, a quarter on
# the Parkway, half in a street between house rows, and all of it in a
# pocket (an alley, a gap between two houses, a garage drive, a checkpoint).
static func shelter(bx: float, bz: float) -> float:
	ensure()
	for site in checkpoints_near(bx, bz, 14.0):
		if absf(bx - float(site["bx"])) < 12.0 and absf(bz - float(site["bz"])) < float(site["front"]):
			return 1.0
	if not in_grid(bx):
		return 0.0
	var at := block_at(bx, bz)
	if at.z < 0.0 or at.z >= BLOCK_WIDE or at.w < 0.0 or at.w >= BLOCK_DEEP:
		return 0.25 if on_parkway(bx, bz) else 0.5
	if not has_block(int(at.x)):
		return 0.0
	if absf(at.w - ALLEY_V) < ALLEY_HALF:
		return 1.0
	var plan := row_of(int(at.x), int(at.y), 0 if at.w < ALLEY_V else 1)
	var depth := at.w if plan.row == 0 else BLOCK_DEEP - at.w # from the block's street edge
	var k := clampi(int(floor(at.z / LOT)), 0, LOTS - 1)
	var within := at.z - float(k) * LOT
	var house_from := LAWN + plan.setback
	if depth < house_from:
		# A front lawn is part of the street; a garage's drive is a pocket.
		if plan.garage == k:
			return 1.0
		return 0.25 if plan.setback > 0.0 else 0.5
	if depth > house_from + HOUSE_DEEP:
		return 0.0
	var side := (LOT - HOUSE_WIDE) * 0.5
	if within < side or within > LOT - side:
		# In the gap between this lot and its neighbour.
		var other := k - 1 if within < side else k + 1
		if other < 0 or other >= LOTS:
			return 0.5 if plan.solid(k) else 0.0
		return 1.0 if plan.solid(k) and plan.solid(other) else 0.0
	return 1.0 if plan.solid(k) else 0.0


# --- roads -------------------------------------------------------------------

# The nearest point on a road's centre line to a point on the grid, with the
# heading along that road which leads toward (to_bx, to_bz): (bx, bz, heading).
static func to_road(bx: float, bz: float, to_bx: float, to_bz: float) -> Vector3:
	var off_x := (fposmod((bx - GRID_FROM) / BLOCK_X + 0.5, 1.0) - 0.5) * BLOCK_X
	var off_z := (fposmod(bz / BLOCK_Z + 0.5, 1.0) - 0.5) * BLOCK_Z
	if absf(off_x) <= absf(off_z):
		return Vector3(bx - off_x, bz, 0.0 if to_bz >= bz else PI)
	return Vector3(bx, bz - off_z, PI * 0.5 if to_bx >= bx else -PI * 0.5)


# The openings in the house row on one side of a street between two bx: the
# gaps and bare lots a car, or a Hedgehopper, can get through. `side` is +1
# for the row north of the street. Each is (bx of its middle, bz of the row).
static func doors(street: int, side: int, from_bx: float, to_bx: float) -> PackedVector2Array:
	ensure()
	var out := PackedVector2Array()
	var j := street if side > 0 else street - 1
	var row := 0 if side > 0 else 1
	var first := int(floor((from_bx - GRID_FROM) / BLOCK_X))
	var last := int(floor((to_bx - GRID_FROM) / BLOCK_X))
	for i in range(first, last + 1):
		if not has_block(i):
			continue
		var plan := row_of(i, j, row)
		for k in LOTS:
			var x := plan.lot_bx(k)
			if not plan.solid(k) and x >= from_bx and x <= to_bx:
				out.append(Vector2(x, plan.house_bz))
		for g in LOTS - 1:
			var x := plan.gap_bx(g)
			if plan.gap_is_door(g) and plan.solid(g) and plan.solid(g + 1) and x >= from_bx and x <= to_bx:
				out.append(Vector2(x, plan.house_bz))
		# The avenues at each end of the block are doors too.
	return out
