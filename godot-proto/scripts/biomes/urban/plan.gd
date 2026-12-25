class_name UrbanPlan
extends RefCounted

# Where everything in the Urban zone stands: the street grid, the marked
# path's staircase through it, what each block is, which streets are closed,
# and what lies wrecked on each stretch of street. All of it is a pure function
# of a position and the run's seed. Brief: design/biomes/urban.md, section 2.
#
# Coordinates here are the zone's own: `bx` is metres east of its west border
# and `bz` metres north of the Tramway. local() turns a round position into
# them and world() back.
#
# The grid. Cross streets run north-south every PITCH_X from GRID_FROM and are
# counted by column `c`; avenues run east-west every PITCH_Z and are counted by
# row `r`, row 0 being the Tramway. Block (c, r) lies east of cross street c
# and north of avenue r. Along a street `u` is metres from the centre of the
# junction it starts at (its west or south end) and `v` metres across it, to
# the north of an avenue or the east of a cross street.

const BIOME := 4

const PITCH_X := 128.0
const PITCH_Z := 96.0
const AVE_HALF := 15.0 # wall to centre line: 10 of carriageway, 5 of pavement
const AVE_ROAD := 10.0
const WIDE_HALF := 22.0 # the Tramway, and the last stretch before the Institute
const WIDE_ROAD := 17.0
const RESERVE_HALF := 5.0 # the strip the track runs in
const CROSS_HALF := 10.5
const CROSS_ROAD := 7.5
const ALLEY_HALF := 4.0
const CHAMFER := 6.0
const CHAMFER_WIDE := 18.0
const ISLAND := 6.0 # the island in the middle of a circus
const SWERVE := 10.8 # how far off the centre line the clear lane passes one

const GRID_FROM := 100.0 # cross street 0; the ring road is the open ground west of it
const COLUMNS := 171 # the last cross street, along the foot of the blast wall
const WALL_AT := 22000.0 # the blast wall's west face
const YARD_TO := 22266.0 # the walled yard behind its gate runs to here
const GATE_HALF := 11.0
const STATION := 41 # the junction depot stands half way along this column's blocks
const NO_ROW := 9999
const STATION_LINE := 32.0 # how far from the track the path crosses the station square
const LEG_STEP := 4.0
const APPROACH_COLUMNS := 5 # of the path's avenue widened and swept clean before the gate

const LANE := 6.5 # the clear way every stretch of street has
const CIRCUS_CHANCE := 0.125
const CIRCUS_EVERY := 7
const OPEN_EVERY := 5 # stretches of path between open blocks, at most

const WALL_HIGH := 5.0

# Districts.
const FRINGE := 0
const MIDTOWN := 1
const JAM_TOWN := 2
const INSTITUTE := 3
const DISTRICT_FROM: Array[float] = [0.0, 4000.0, 12000.0, 18000.0]

# What a block is.
const SOLID := 0
const SPLIT := 1
const SQUARE := 2
const CAR_PARK := 3
const COLLAPSED := 4
const PLAZA := 5 # beside a depot: open, and kept clear

const BLOCK_SHARES := [
	[0.45, 0.12, 0.10, 0.25, 0.08],
	[0.58, 0.14, 0.08, 0.10, 0.10],
	[0.55, 0.12, 0.08, 0.10, 0.15],
	[0.70, 0.13, 0.08, 0.07, 0.02],
]
const CLOSED_SHARE: Array[float] = [0.05, 0.08, 0.12, 0.06]

# What lies on a stretch of street.
const CLEAR := 0
const SCATTER := 1
const SLALOM := 2
const JAM := 3
const PILE_UP := 4
const CHICANE := 5
const BUMPER := 1.45 # half the width of a row of cars in a jam

const PROGRAMS_ON_PATH := [
	[0.24, 0.40, 0.20, 0.00, 0.08, 0.08],
	[0.12, 0.30, 0.22, 0.14, 0.11, 0.11],
	[0.06, 0.20, 0.20, 0.30, 0.12, 0.12],
	[0.30, 0.24, 0.22, 0.00, 0.10, 0.14],
]
const PROGRAMS_OFF_PATH := [
	[0.15, 0.40, 0.17, 0.05, 0.13, 0.10],
	[0.05, 0.25, 0.15, 0.30, 0.15, 0.10],
	[0.00, 0.12, 0.10, 0.53, 0.15, 0.10],
	[0.35, 0.28, 0.15, 0.00, 0.10, 0.12],
]

# A thing lying in the road.
const HUSK := 0
const WRECK := 1
const BUS := 2
const TRAILER := 3
const BARRIER := 4

static var _seed := -1
static var _built := false
static var _level := PackedFloat64Array() # bz of the path east of each cross street
static var _turns := {} # column -> Vector2(bz it leaves, bz it joins)
static var _start_bz := 0.0 # where the path comes in at the border
static var _end_bz := 0.0 # and goes out
static var _end_row := 0
static var _forced_blocks := {} # block key -> what it is
static var _forced_circus := {}
static var _no_circus := {}
static var _blocks := {}
static var _streets := {}
static var _stations: PackedFloat64Array = [] # bx of every depot
static var _station_seed := -1
static var _origin := Vector2.INF
static var _base := Vector2.ZERO


# One flat-sided, chamfered lump of building.
class Slab:
	extends RefCounted
	var bx := 0.0 # its middle
	var bz := 0.0
	var hx := 0.0 # half its size
	var hz := 0.0
	var cut := Vector4.ZERO # corners cut at 45 degrees: south-west, south-east, north-east, north-west
	var high := WALL_HIGH
	var number := 0 # painted on its roof, 0 for none
	var tower := 0 # which tower stands on it, 0 for none
	var rubble := false # a street closed for good, not a building

	func _init(west: float, south: float, east: float, north: float, p_cut := Vector4.ZERO) -> void:
		bx = (west + east) * 0.5
		bz = (south + north) * 0.5
		hx = (east - west) * 0.5
		hz = (north - south) * 0.5
		cut = p_cut

	func corner_cut(east: bool, north: bool) -> float:
		if north:
			return cut.z if east else cut.w
		return cut.y if east else cut.x

	# How far outside the slab a point is (negative inside), and which way
	# out: (distance, normal bx, normal bz).
	func outside(x: float, z: float) -> Vector3:
		var dx := x - bx
		var dz := z - bz
		var sx := 1.0 if dx >= 0.0 else -1.0
		var sz := 1.0 if dz >= 0.0 else -1.0
		var ax := absf(dx) - hx
		var az := absf(dz) - hz
		var best := Vector3(ax, sx, 0.0) if ax > az else Vector3(az, 0.0, sz)
		var chop := corner_cut(sx > 0.0, sz > 0.0)
		if chop > 0.0:
			var diagonal := (ax + az + chop) * 0.70710678
			if diagonal > best.x:
				best = Vector3(diagonal, sx * 0.70710678, sz * 0.70710678)
		return best


class Block:
	extends RefCounted
	var c := 0
	var r := 0
	var kind := SOLID
	var district := MIDTOWN
	var west := 0.0
	var east := 0.0
	var south := 0.0
	var north := 0.0
	var slabs: Array[Slab] = []

	func open() -> bool:
		return kind == SQUARE or kind == CAR_PARK or kind == PLAZA


class Piece:
	extends RefCounted
	var kind := HUSK
	var u := 0.0
	var v := 0.0
	var yaw := 0.0 # from the way the street runs (toward greater u)
	var gate := false # one side of a drift gate
	var look := 0.0

	func _init(p_kind: int, p_u: float, p_v: float, p_yaw: float, p_gate: bool, p_look: float) -> void:
		kind = p_kind
		u = p_u
		v = p_v
		yaw = p_yaw
		gate = p_gate
		look = p_look


# A stretch of street from one junction to the next.
class Street:
	extends RefCounted
	var avenue := true # runs east-west
	var c := 0
	var r := 0
	var on_path := false
	var closed := false
	var filled: Slab = null # the lump that fills it, when it is
	var program := CLEAR
	var half := AVE_HALF # to its walls
	var length := PITCH_X
	var lane := PackedVector2Array() # (u, v) along the clear way
	var lane_south := PackedVector2Array() # the Tramway's other carriageway
	var pieces: Array[Piece] = []
	var bumpers := PackedVector4Array() # (u, v, u, v) from car to car down the rows of a jam

	func lane_at(u: float) -> float:
		return UrbanPlan.along(lane, u)

	# The zone's own coordinates of a point on it.
	func at(u: float, v: float) -> Vector2:
		if avenue:
			return Vector2(UrbanPlan.column_bx(c) + u, UrbanPlan.row_bz(r) + v)
		return Vector2(UrbanPlan.column_bx(c) + v, UrbanPlan.row_bz(r) + u)

	# The heading it runs in, toward greater u.
	func heading() -> float:
		return PI * 0.5 if avenue else 0.0

	func from_u() -> float:
		return CROSS_HALF if avenue else UrbanPlan.half_of(c, r, true)

	func to_u() -> float:
		return PITCH_X - CROSS_HALF if avenue else PITCH_Z - UrbanPlan.half_of(c, r + 1, true)


static func along(line: PackedVector2Array, u: float) -> float:
	if line.is_empty():
		return 0.0
	if u <= line[0].x:
		return line[0].y
	for i in range(1, line.size()):
		if u < line[i].x:
			var a := line[i - 1]
			var b := line[i]
			return lerpf(a.y, b.y, (u - a.x) / maxf(0.001, b.x - a.x))
	return line[line.size() - 1].y


# --- the staircase -----------------------------------------------------------

static func ensure() -> void:
	if _built and _seed == Route.run_seed:
		return
	_built = true
	_seed = Route.run_seed
	_blocks.clear()
	_streets.clear()
	_forced_blocks.clear()
	_forced_circus.clear()
	_no_circus.clear()
	_turns.clear()
	_station_seed = -1
	_origin = Vector2.INF
	var rng := SimMath.SeededRng.new(_seed * 52361 + 431)
	_start_bz = -Route.rail_gap(BIOME)
	_end_bz = -Route.rail_gap(BIOME + 1)
	var row := int(round(_start_bz / PITCH_Z))
	_end_row = int(round(_end_bz / PITCH_Z))
	_level.resize(COLUMNS + 1)

	# Down to the Tramway: runs of two to six blocks, then a leg of one to
	# three along a cross street, always toward the station.
	var side := signi(row)
	var here := row
	var c := 0
	var legs := _legs(rng, absi(row), STATION, clampi(int(round(float(absi(row)) / 2.1)), 1, 14), 2)
	for leg in legs:
		for n in range(c, leg.x):
			_level[n] = float(here) * PITCH_Z
		here -= side * leg.y
		c = leg.x
		var to := float(here) * PITCH_Z if here != 0 else float(side) * STATION_LINE
		_turns[c] = Vector2(_level[c - 1], to)
		_level[c] = to
	# Through the station square, and away from the Tramway to the Institute.
	side = signi(_end_row)
	c = STATION + 1
	here = 0
	legs = _legs(rng, absi(_end_row) - 1, COLUMNS - APPROACH_COLUMNS - 3 - c, clampi(int(round(float(absi(_end_row)) / 1.9)), 9, 16), 4)
	here = side
	_turns[c] = Vector2(_level[STATION], float(here) * PITCH_Z)
	for leg in legs:
		for n in range(c, STATION + 1 + leg.x):
			_level[n] = float(here) * PITCH_Z
		c = STATION + 1 + leg.x
		_turns[c] = Vector2(float(here) * PITCH_Z, float(here + side * leg.y) * PITCH_Z)
		here += side * leg.y
	for n in range(c, _level.size()):
		_level[n] = float(here) * PITCH_Z

	_open_beside_path()


# Splits `rows` of north-south into `count` legs of one to three, and says
# after how many columns each comes: [(columns from the start, rows)]. The last
# comes at `columns` exactly, and no two are nearer than `least`.
static func _legs(rng: SimMath.SeededRng, rows: int, columns: int, count: int, least: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	count = clampi(count, int(ceil(float(rows) / 3.0)), maxi(1, rows))
	var steps := PackedInt32Array()
	steps.resize(count)
	steps.fill(1)
	var left := rows - count
	while left > 0:
		var n := int(rng.next() * float(count))
		if steps[n] < 3:
			steps[n] += 1
			left -= 1
	var runs := PackedInt32Array()
	runs.resize(count)
	least = mini(least, columns / count)
	runs.fill(least)
	left = columns - least * count
	var most := maxi(least + 4, int(ceil(float(columns) / float(count))) + 2)
	while left > 0:
		var n := int(rng.next() * float(count))
		if runs[n] < most:
			runs[n] += 1
			left -= 1
	var c := 0
	for n in count:
		c += runs[n]
		out.append(Vector2i(c, steps[n]))
	return out


# Open blocks and circuses the dice did not put beside the path often enough.
static func _open_beside_path() -> void:
	var since_open := 0
	var since_circus := 0
	for c in COLUMNS:
		var row := path_row(c)
		if row == NO_ROW:
			since_open = 0
			continue
		if c > 0 and not _turns.has(c):
			since_circus += 1
			if is_circus(c, row):
				since_circus = 0
			elif since_circus >= CIRCUS_EVERY and c < COLUMNS - APPROACH_COLUMNS:
				_forced_circus[Vector2i(c, row)] = true
				since_circus = 0
		if _kind_by_dice(c, row) in [SQUARE, CAR_PARK] or _kind_by_dice(c, row - 1) in [SQUARE, CAR_PARK]:
			since_open = 0
			continue
		since_open += 1
		if since_open >= OPEN_EVERY and c < COLUMNS - APPROACH_COLUMNS - 1:
			since_open = 0
			var beside := Vector2i(c, row if dice(c, row, 71) < 0.5 else row - 1)
			_forced_blocks[beside] = SQUARE if dice(c, row, 72) < 0.55 else CAR_PARK


static func dice(a: int, b: int, salt: int) -> float:
	return SimMath.hash2(a * 73 + salt * 131 + _seed, b * 91 + salt * 29 + 7)


# The avenue the path follows east of cross street `c`, or NO_ROW where it
# crosses the station square.
static func path_row(c: int) -> int:
	ensure()
	var at := _level[clampi(c, 0, _level.size() - 1)]
	var row := int(round(at / PITCH_Z))
	return row if absf(at - float(row) * PITCH_Z) < 1.0 else NO_ROW


# (bz it leaves, bz it joins) where the path turns up or down cross street
# `c`, or INF where it does not.
static func path_turn(c: int) -> Vector2:
	ensure()
	return _turns.get(c, Vector2.INF)


static func turns() -> Dictionary:
	ensure()
	return _turns


static func end_row() -> int:
	ensure()
	return _end_row


static func end_bz() -> float:
	ensure()
	return _end_bz


static func start_bz() -> float:
	ensure()
	return _start_bz


# bz of the path's centre line.
static func path_bz(bx: float) -> float:
	ensure()
	if bx <= 14.0:
		return _start_bz
	if bx < GRID_FROM - 20.0:
		return lerpf(_start_bz, _level[0], smoothstep(14.0, GRID_FROM - 20.0, bx))
	if bx >= WALL_AT:
		return lerpf(_level[COLUMNS], _end_bz, smoothstep(WALL_AT + 14.0, WALL_AT + 84.0, bx))
	var c := clampi(int(round((bx - GRID_FROM) / PITCH_X)), 0, COLUMNS)
	var off := bx - column_bx(c)
	if _turns.has(c) and absf(off) <= LEG_STEP:
		var turn: Vector2 = _turns[c]
		return lerpf(turn.x, turn.y, (off + LEG_STEP) / (LEG_STEP * 2.0))
	var start := c if off >= 0.0 else c - 1
	if start < 0 or start >= COLUMNS:
		return _level[clampi(start, 0, COLUMNS)]
	var row := path_row(start)
	if row == NO_ROW:
		return _level[start]
	return _level[start] + street(true, start, row).lane_at(bx - column_bx(start))


# Metres added to the path outposts' own line: Biome.path_offset_at().
static func path_offset(bx: float) -> float:
	return path_bz(bx) - _start_bz


# --- the grid ----------------------------------------------------------------

static func column_bx(c: int) -> float:
	return GRID_FROM + float(c) * PITCH_X


static func row_bz(r: int) -> float:
	return float(r) * PITCH_Z


static func column_near(bx: float) -> int:
	return clampi(int(round((bx - GRID_FROM) / PITCH_X)), 0, COLUMNS)


static func row_near(bz: float) -> int:
	return int(round(bz / PITCH_Z))


static func has_block(c: int) -> bool:
	return c >= 0 and c < COLUMNS


static func district_at(bx: float) -> int:
	for n in range(DISTRICT_FROM.size() - 1, 0, -1):
		if bx >= DISTRICT_FROM[n]:
			return n
	return FRINGE


# How wide avenue `r` is from its centre line to its walls east of column `c`.
# `at_junction` asks for the junction at column c instead.
static func half_of(c: int, r: int, at_junction: bool = false) -> float:
	if r == 0:
		return WIDE_HALF
	if r == _end_row and c >= COLUMNS - APPROACH_COLUMNS + (1 if at_junction else 0):
		return WIDE_HALF
	return AVE_HALF


static func is_approach(c: int, r: int) -> bool:
	return r == _end_row and c >= COLUMNS - APPROACH_COLUMNS


# A junction with an island in the middle of it.
static func is_circus(c: int, r: int) -> bool:
	if c < 1 or c >= COLUMNS - APPROACH_COLUMNS or r == 0 or _turns.has(c) and _turn_touches(c, r):
		return false
	if _forced_circus.has(Vector2i(c, r)):
		return true
	return dice(c, r, 21) < CIRCUS_CHANCE


static func _turn_touches(c: int, r: int) -> bool:
	var turn: Vector2 = _turns[c]
	var bz := float(r) * PITCH_Z
	return bz >= minf(turn.x, turn.y) - 40.0 and bz <= maxf(turn.x, turn.y) + 40.0


# Which side of a circus's island the clear lane of its avenue passes.
static func swerve(c: int, r: int) -> float:
	return SWERVE if dice(c, r, 22) < 0.5 else -SWERVE


# How much is cut off the corner of a block that faces junction (c, r) from
# the east or west and the north or south of it.
static func cut_at(c: int, r: int, east: bool, north: bool) -> float:
	if c < 1 or c >= COLUMNS:
		return CHAMFER
	if is_circus(c, r):
		return CHAMFER_WIDE
	if _turns.has(c):
		# The inside of a turn of the path, as seen from either of its corners.
		var turn: Vector2 = _turns[c]
		var up := turn.y > turn.x
		if not east and north == up and absf(turn.x - row_bz(r)) < 1.0:
			return CHAMFER_WIDE
		if east and north != up and absf(turn.y - row_bz(r)) < 1.0:
			return CHAMFER_WIDE
	return CHAMFER


# --- blocks --------------------------------------------------------------------

static func _kind_by_dice(c: int, r: int) -> int:
	var shares: Array = BLOCK_SHARES[district_at(column_bx(c) + 64.0)]
	var roll := dice(c, r, 11)
	for kind in shares.size():
		roll -= float(shares[kind])
		if roll < 0.0:
			return kind
	return SOLID


# The depots along the Tramway, which the blocks around are kept open for.
static func _list_stations() -> void:
	if _station_seed == _seed:
		return
	_station_seed = _seed
	_stations.clear()
	for site in Route.depot_sites():
		var at := local(site.x, site.y)
		if at.x > 0.0 and at.x < WALL_AT:
			_stations.append(at.x)


static func block(c: int, r: int) -> Block:
	ensure()
	_list_stations()
	var key := (c + 8) * 65536 + r + 32768
	if _blocks.has(key):
		return _blocks[key]
	if _blocks.size() > 900:
		_blocks.clear()
	var b := Block.new()
	b.c = c
	b.r = r
	b.west = column_bx(c) + CROSS_HALF
	b.east = column_bx(c + 1) - CROSS_HALF
	b.south = row_bz(r) + half_of(c, r)
	b.north = row_bz(r + 1) - half_of(c, r + 1)
	b.district = district_at((b.west + b.east) * 0.5)
	b.kind = _forced_blocks.get(Vector2i(c, r), _kind_by_dice(c, r))
	if is_approach(c, r) or is_approach(c, r + 1) or c >= COLUMNS - 1:
		b.kind = SOLID
	if r == 0 or r == -1:
		for bx in _stations:
			if bx > b.west - 34.0 and bx < b.east + 34.0:
				b.kind = PLAZA
	_raise(b)
	_blocks[key] = b
	return b


static func _raise(b: Block) -> void:
	var c := b.c
	var r := b.r
	var cut := Vector4(
		cut_at(c, r, true, true), cut_at(c + 1, r, false, true),
		cut_at(c + 1, r + 1, false, false), cut_at(c, r + 1, true, false),
	)
	var high := WALL_HIGH
	if b.west < 520.0:
		high = lerpf(3.0, WALL_HIGH, clampf(b.west / 500.0, 0.0, 1.0))
	var number := posmod(r * 37 + 500, 90) * 10 + posmod(c, 10) + 100
	match b.kind:
		SOLID:
			var slab := Slab.new(b.west, b.south, b.east, b.north, cut)
			slab.number = number
			if dice(c, r, 12) < 0.55 and not is_approach(c, r) and not is_approach(c, r + 1):
				slab.tower = 1 + int(dice(c, r, 13) * 5.0)
			b.slabs.append(slab)
		SPLIT:
			var mid := (b.west + b.east) * 0.5
			var left := Slab.new(b.west, b.south, mid - ALLEY_HALF, b.north, Vector4(cut.x, 2.0, 2.0, cut.w))
			var right := Slab.new(mid + ALLEY_HALF, b.south, b.east, b.north, Vector4(2.0, cut.y, cut.z, 2.0))
			(left if dice(c, r, 14) < 0.5 else right).number = number
			b.slabs.append(left)
			b.slabs.append(right)
		COLLAPSED:
			# What still stands: the walls on two or three sides, one bay deep.
			var deep := 11.0
			var which := int(dice(c, r, 15) * 4.0)
			if which != 0:
				b.slabs.append(Slab.new(b.west, b.north - deep, b.east, b.north, Vector4(2.0, 2.0, cut.z, cut.w)))
			if which != 1:
				b.slabs.append(Slab.new(b.west, b.south, b.west + deep, b.north - (deep if which != 0 else 0.0), Vector4(cut.x, 2.0, 0.0, 0.0 if which != 0 else cut.w)))
			if which != 2:
				b.slabs.append(Slab.new(b.east - deep, b.south, b.east, b.north - (deep if which != 0 else 0.0), Vector4(2.0, cut.y, 0.0 if which != 0 else cut.z, 0.0)))
	for slab in b.slabs:
		slab.high = high


# --- streets -------------------------------------------------------------------

static func _street_key(avenue: bool, c: int, r: int) -> int:
	return ((c + 8) * 65536 + r + 32768) * 2 + (1 if avenue else 0)


static func path_uses(avenue: bool, c: int, r: int) -> bool:
	ensure()
	if avenue:
		return c >= 0 and c < COLUMNS and path_row(c) == r
	var turn: Vector2 = _turns.get(c, Vector2.INF)
	if not turn.is_finite():
		return false
	var low := row_bz(r)
	return minf(turn.x, turn.y) < low + PITCH_Z - 1.0 and maxf(turn.x, turn.y) > low + 1.0


static func _closure_dice(avenue: bool, c: int, r: int) -> float:
	if c < 1 or c >= COLUMNS - 1 or path_uses(avenue, c, r):
		return 1.0
	if avenue and (r == 0 or is_circus(c, r) or is_circus(c + 1, r)):
		return 1.0
	if not avenue and (r == 0 or r == -1 or is_circus(c, r) or is_circus(c, r + 1)):
		return 1.0
	var roll := dice(c, r, 31 if avenue else 32)
	if roll >= CLOSED_SHARE[district_at(column_bx(c))]:
		return 1.0
	# Never beside a block somebody could want to get into.
	var blocks: Array[Vector2i] = [Vector2i(c, r), Vector2i(c, r - 1) if avenue else Vector2i(c - 1, r)]
	for at in blocks:
		var kind: int = _forced_blocks.get(at, _kind_by_dice(at.x, at.y))
		if kind != SOLID:
			return 1.0
	return roll


# Whether a stretch of street is filled in from end to end. No two closures
# share a junction, so there is always a way on and a way round.
static func is_closed(avenue: bool, c: int, r: int) -> bool:
	ensure()
	var mine := _closure_dice(avenue, c, r)
	if mine >= 1.0:
		return false
	var ends: Array[Vector2i] = [Vector2i(c, r), Vector2i(c + 1, r) if avenue else Vector2i(c, r + 1)]
	for end in ends:
		for other: Array in [[true, end.x, end.y], [true, end.x - 1, end.y], [false, end.x, end.y], [false, end.x, end.y - 1]]:
			if other[0] == avenue and other[1] == c and other[2] == r:
				continue
			if _closure_dice(other[0], other[1], other[2]) < mine:
				return false
	return true


# The lump that fills a closed street, or null.
static func closure(avenue: bool, c: int, r: int) -> Slab:
	return street(avenue, c, r).filled


static func street(avenue: bool, c: int, r: int) -> Street:
	ensure()
	var key := _street_key(avenue, c, r)
	if _streets.has(key):
		return _streets[key]
	if _streets.size() > 1500:
		_streets.clear()
	var s := Street.new()
	s.avenue = avenue
	s.c = c
	s.r = r
	s.length = PITCH_X if avenue else PITCH_Z
	s.half = half_of(c, r) if avenue else CROSS_HALF
	s.on_path = path_uses(avenue, c, r)
	_streets[key] = s
	s.closed = is_closed(avenue, c, r)
	if s.closed:
		var a := s.at(s.from_u(), -s.half)
		var b := s.at(s.to_u(), s.half)
		s.filled = Slab.new(a.x, a.y, b.x, b.y)
		s.filled.rubble = true
		s.filled.high = 3.4
		return s
	if avenue:
		_wreck_avenue(s)
	else:
		_wreck_cross_street(s)
	return s


# Where the clear lane of an avenue passes a junction.
static func _lane_through(c: int, r: int) -> float:
	if c < COLUMNS and is_circus(c, r):
		return swerve(c, r)
	if path_uses(true, c, r) or path_uses(true, c - 1, r) or is_approach(c, r):
		return 0.0
	return dice(c, r, 23) * 8.0 - 4.0


static func _pick(shares: Array, roll: float) -> int:
	for n in shares.size():
		roll -= float(shares[n])
		if roll < 0.0:
			return n
	return CLEAR


static func _wreck_avenue(s: Street) -> void:
	var c := s.c
	var r := s.r
	var district := district_at(column_bx(c) + 64.0)
	var rng := SimMath.SeededRng.new(int(dice(c, r, 41) * 1073741823.0) + 1)
	var from := _lane_through(c, r)
	var to := _lane_through(c + 1, r)
	var clear_from := 26.0 if not is_circus(c, r) else 40.0
	var clear_to := PITCH_X - (26.0 if not is_circus(c + 1, r) else 40.0)
	if r == 0:
		_wreck_tramway(s, rng, district)
		return
	s.lane = [Vector2(clear_from - 8.0, from), Vector2(clear_to + 8.0, to)]
	if is_approach(c, r):
		s.program = CLEAR
		return
	var shares: Array = (PROGRAMS_ON_PATH if s.on_path else PROGRAMS_OFF_PATH)[district]
	s.program = _pick(shares, rng.next())
	if c == 0:
		s.program = CLEAR
	var side := 1.0 if rng.next() < 0.5 else -1.0
	# Out of a circus the way keeps to the side of the island it passed on.
	if s.program in [JAM, PILE_UP, CHICANE]:
		if absf(from) > SWERVE * 0.5:
			side = signf(from)
		elif absf(to) > SWERVE * 0.5:
			side = signf(to) * (-1.0 if s.program == CHICANE else 1.0)
	var room := clear_to - clear_from
	match s.program:
		CLEAR:
			for n in int(rng.next() * 3.0):
				_lay(s, HUSK, lerpf(clear_from, clear_to, rng.next()), (1.0 if rng.next() < 0.5 else -1.0) * 8.9, (rng.next() - 0.5) * 0.3, false, rng)
		SCATTER:
			var middle := (clear_from + clear_to) * 0.5
			s.lane = [Vector2(clear_from - 8.0, from), Vector2(middle, clampf((from + to) * 0.5 + (rng.next() * 2.0 - 1.0) * 5.0, -5.0, 5.0)), Vector2(clear_to + 8.0, to)]
			var count := 4 + int(rng.next() * 4.0)
			var step := room / float(count)
			for n in count:
				var u := clear_from + (float(n) + 0.2 + rng.next() * 0.6) * step
				var v := lerpf(-9.6, 12.0, rng.next())
				var yaw := (rng.next() - 0.5) * 1.5 if rng.next() < 0.7 else 1.57 + (rng.next() - 0.5) * 0.6
				var loose := rng.next() < 0.34 and _count(s, WRECK) < 2
				_lay(s, WRECK if loose else HUSK, u, v, yaw, false, rng)
		SLALOM:
			# Husks left and right of a lane that swings from one to the next.
			var count := 5 if room > 70.0 else 4
			var step := minf(14.4, room / float(count - 1))
			var first := (clear_from + clear_to) * 0.5 - step * float(count - 1) * 0.5
			var lane := PackedVector2Array([Vector2(first - 16.0, from)])
			for n in count:
				var way := side if n % 2 == 0 else -side
				lane.append(Vector2(first + float(n) * step, way * 2.5))
			lane.append(Vector2(first + float(count - 1) * step + 16.0, to))
			s.lane = lane
			for n in count:
				var way := side if n % 2 == 0 else -side
				_lay(s, HUSK, first + float(n) * step, -way * (LANE * 0.5 + 1.5 - 2.5), (rng.next() - 0.5) * 0.5, true, rng)
				if rng.next() < 0.55:
					_lay(s, HUSK, first + float(n) * step + rng.next(), -way * (LANE * 0.5 + 1.0 + 1.9), (rng.next() - 0.5) * 0.3, false, rng)
		JAM:
			var swaps := rng.next() < 0.3
			if absf(to) > SWERVE * 0.5:
				swaps = signf(to) != side
			var way := side * 4.6
			var middle := (clear_from + clear_to) * 0.5
			var lane := PackedVector2Array([Vector2(clear_from - 14.0, from), Vector2(clear_from + 1.0, way)])
			if swaps:
				lane.append(Vector2(middle - 12.0, way))
				lane.append(Vector2(middle + 12.0, -way))
				way = -way
			lane.append(Vector2(clear_to - 1.0, way))
			lane.append(Vector2(clear_to + 14.0, to))
			s.lane = lane
			var u := clear_from + 3.0
			var bus_at := int(rng.next() * 6.0) if rng.next() < (0.9 if district == JAM_TOWN else 0.4) else -1
			var n := 0
			while u < clear_to - 2.0:
				for lane_v: float in [-9.4, -6.0, -2.6, 0.8, 4.2, 7.6]:
					var v := lane_v + (rng.next() - 0.5) * 0.5
					var off := absf(v - s.lane_at(u))
					# No holes: a car nosed into one has to be backed out of it.
					if off < LANE * 0.5 + 1.1:
						continue
					if n == bus_at and absf(lane_v) < 9.0 and off > LANE * 0.5 + 1.6:
						_lay(s, BUS, u + 3.0, v, (rng.next() - 0.5) * 0.12, false, rng)
						bus_at = -1
						continue
					if _crowded(s, u, v, 4.3):
						continue
					_lay(s, WRECK if rng.next() < 0.1 and _count(s, WRECK) < 2 else HUSK, u + rng.next() * 0.3, v, (rng.next() - 0.5) * 0.22, swaps and absf(u - middle) < 7.0 and off < 7.0, rng)
				u += 4.9 # nose to tail
				n += 1
			_couple(s)
		PILE_UP:
			var middle := lerpf(clear_from + 18.0, clear_to - 18.0, rng.next())
			var way := side * 6.3
			s.lane = [Vector2(maxf(clear_from - 8.0, middle - 28.0), from), Vector2(middle - 7.0, way), Vector2(middle + 7.0, way), Vector2(minf(clear_to + 8.0, middle + 28.0), to)]
			var slew := side * lerpf(0.95, 1.2, rng.next())
			_lay(s, BUS if rng.next() < 0.5 else TRAILER, middle, -side * 4.4, slew, true, rng)
			for n in 4:
				var v := -side * lerpf(-0.6, 9.5, (float(n) + rng.next() * 0.7) / 4.0)
				_lay(s, WRECK if n == 2 else HUSK, middle + (4.4 if n % 2 == 0 else -4.4) + (rng.next() - 0.5) * 2.0, v, rng.next() * 3.0, false, rng)
			# The far side of the gap, for a gate.
			_lay(s, HUSK, middle, side * 11.4, (rng.next() - 0.5) * 0.3, true, rng)
		CHICANE:
			var middle := (clear_from + clear_to) * 0.5
			var apart := 13.0
			s.lane = [Vector2(clear_from - 8.0, from), Vector2(middle - apart - 1.0, side * 4.3), Vector2(middle - apart + 3.0, side * 4.3), Vector2(middle + apart - 3.0, -side * 4.3), Vector2(middle + apart + 1.0, -side * 4.3), Vector2(clear_to + 8.0, to)]
			var kind := BUS if rng.next() < 0.5 else TRAILER
			_lay(s, kind, middle - apart, -side * 5.2, 1.57 + (rng.next() - 0.5) * 0.3, true, rng)
			_lay(s, BUS if kind == TRAILER else TRAILER, middle + apart, side * 5.2, 1.57 + (rng.next() - 0.5) * 0.3, true, rng)
			_lay(s, WRECK, middle, 0.0 + side * 9.0, rng.next(), false, rng)
			_lay(s, HUSK, middle + side * 2.0, -side * 9.4, rng.next(), false, rng)
	if district == INSTITUTE and s.program in [CLEAR, SCATTER]:
		# Somebody has tidied: what was in the road stands in rows at the kerb.
		var tidy: Array[Piece] = []
		for piece in s.pieces:
			piece.v = 9.6 if piece.v >= 0.0 else -9.6
			piece.yaw = 0.0
			var near := false
			for other in tidy:
				near = near or (absf(other.u - piece.u) < 5.0 and other.v == piece.v)
			if not near:
				tidy.append(piece)
		s.pieces = tidy


# Two carriageways either side of a reserve nothing stands on.
static func _wreck_tramway(s: Street, rng: SimMath.SeededRng, district: int) -> void:
	s.lane = [Vector2(0.0, 11.0), Vector2(PITCH_X, 11.0)]
	s.lane_south = [Vector2(0.0, -11.0), Vector2(PITCH_X, -11.0)]
	_list_stations()
	for bx in _stations:
		if absf(bx - column_bx(s.c) - 64.0) < 110.0:
			return
	for side: float in [1.0, -1.0]:
		var count := int(rng.next() * (5.0 if district != FRINGE else 3.0))
		var lane := PackedVector2Array([Vector2(16.0, side * 11.0)])
		for n in count:
			var u := 28.0 + (float(n) + 0.5) * 72.0 / float(count)
			var outer := rng.next() < 0.6
			lane.append(Vector2(u, side * (9.6 if outer else 14.4)))
			_lay(s, WRECK if rng.next() < 0.25 and _count(s, WRECK) < 2 else HUSK, u, side * (14.9 if outer else 8.6), (rng.next() - 0.5) * 0.4, false, rng, false)
		lane.append(Vector2(PITCH_X - 16.0, side * 11.0))
		if side > 0.0:
			s.lane = lane
		else:
			s.lane_south = lane
	s.program = SCATTER


static func _wreck_cross_street(s: Street) -> void:
	var rng := SimMath.SeededRng.new(int(dice(s.c, s.r, 42) * 1073741823.0) + 1)
	var clear_from := s.from_u() + 15.0
	var clear_to := s.to_u() - 15.0
	s.lane = [Vector2(0.0, 0.0), Vector2(s.length, 0.0)]
	if s.c == 0 or s.c >= COLUMNS or clear_to - clear_from < 16.0:
		return
	if is_approach(s.c, s.r) or is_approach(s.c, s.r + 1):
		return
	var roll := rng.next()
	s.program = CLEAR if roll < 0.4 else (SCATTER if roll < 0.8 else PILE_UP)
	if s.on_path and s.program == PILE_UP:
		s.program = SCATTER
	match s.program:
		SCATTER:
			var side := 1.0 if rng.next() < 0.5 else -1.0
			for n in 2 + int(rng.next() * 2.0):
				var u := lerpf(clear_from, clear_to, (float(n) + rng.next() * 0.8) / 3.0)
				_lay(s, WRECK if n == 1 and rng.next() < 0.5 else HUSK, u, side * 5.4, (rng.next() - 0.5) * 0.5, false, rng)
				side = -side
		PILE_UP:
			var side := 1.0 if rng.next() < 0.5 else -1.0
			var middle := (clear_from + clear_to) * 0.5
			s.lane = [Vector2(clear_from - 8.0, 0.0), Vector2(middle - 5.0, side * 5.2), Vector2(middle + 5.0, side * 5.2), Vector2(clear_to + 8.0, 0.0)]
			_lay(s, HUSK, middle, -side * 0.9, 1.4 + rng.next() * 0.3, true, rng)
			_lay(s, HUSK, middle + 2.2, -side * 5.0, rng.next() * 0.8, false, rng)
			_lay(s, HUSK, middle - 2.6, -side * 4.4, rng.next() * 0.8, false, rng)


static func _count(s: Street, kind: int) -> int:
	var n := 0
	for piece in s.pieces:
		if piece.kind == kind:
			n += 1
	return n


# Closes the gaps between the bumpers of a jam. The cars are a circle each to
# the raiders, and a fast car could squeeze in between two and be held there by
# the four round it.
static func _couple(s: Street) -> void:
	for a in s.pieces:
		for b in s.pieces:
			var reach := 5.6 + (4.3 if a.kind == BUS else 0.0) + (4.3 if b.kind == BUS else 0.0)
			if b.u > a.u + 1.0 and b.u - a.u < reach and absf(b.v - a.v) < 1.3:
				s.bumpers.append(Vector4(a.u, a.v, b.u, b.v))


static func _crowded(s: Street, u: float, v: float, apart: float) -> bool:
	for piece in s.pieces:
		var reach := apart if piece.kind != BUS and piece.kind != TRAILER else 8.6
		if absf(piece.u - u) < reach and absf(piece.v - v) < (2.2 if piece.kind != BUS else 2.8):
			return true
	return false


# Half a thing's width across the street at the angle it lies at.
static func _spread(kind: int, yaw: float) -> float:
	var long := 2.1
	var wide := 0.95
	if kind == BUS or kind == TRAILER:
		long = 5.8
		wide = 1.35
	return absf(sin(yaw)) * long + absf(cos(yaw)) * wide


# Lays something down unless it would stand in the clear lane, up against a
# wall the camera cannot see past, or on something else.
static func _lay(s: Street, kind: int, u: float, v: float, yaw: float, gate: bool, rng: SimMath.SeededRng, keep_lane: bool = true) -> void:
	var spread := _spread(kind, yaw)
	var look := rng.next()
	var south := -(s.half - 4.0) + spread if s.avenue else -(s.half - 2.2) + spread
	var north := s.half - (1.6 if s.avenue else 2.2) - spread
	v = clampf(v, minf(south, north), maxf(south, north))
	if keep_lane:
		# How near the lane comes over the length of the thing.
		var long := (absf(cos(yaw)) * 2.1 + 0.6) if kind != BUS and kind != TRAILER else absf(cos(yaw)) * 5.8 + 1.4
		for step: float in [-1.0, 0.0, 1.0]:
			var lane := s.lane_at(u + step * long)
			var need := LANE * 0.5 + spread * (0.55 if step != 0.0 and absf(sin(yaw)) > 0.5 else 1.0)
			if absf(v - lane) < need:
				var out := lane + (need if v >= lane else -need)
				if out < south or out > north:
					return
				v = out
	if kind == HUSK or kind == WRECK:
		if _crowded(s, u, v, 3.4):
			return
	s.pieces.append(Piece.new(kind, u, v, yaw, gate, look))


# --- round coordinates -----------------------------------------------------------

static func _sync() -> void:
	ensure()
	var origin := Route.round_origin()
	if origin == _origin:
		return
	_origin = origin
	var outpost := Route.outpost_named(Route.outpost_id(BIOME, Route.KIND_PATH))
	_base = Vector2(Route.biome_x(BIOME), float(outpost.get("z", 0.0)) - _start_bz)


static func local(x: float, z: float) -> Vector2:
	_sync()
	return Vector2(x - _base.x, z - _base.y)


static func world(bx: float, bz: float) -> Vector2:
	_sync()
	return Vector2(bx + _base.x, bz + _base.y)


static func world_of(at: Vector2) -> Vector2:
	return world(at.x, at.y)


# --- what is solid -----------------------------------------------------------------

# Every lump within `pad` of a point.
static func slabs_near(bx: float, bz: float, pad: float) -> Array[Slab]:
	var out: Array[Slab] = []
	if bx > WALL_AT - pad - 1.0:
		_end_slabs(bx, bz, pad, out)
	if bx < GRID_FROM - pad or bx > WALL_AT + pad:
		return out
	var c0 := maxi(0, int(floor((bx - pad - GRID_FROM) / PITCH_X)))
	var c1 := mini(COLUMNS - 1, int(floor((bx + pad - GRID_FROM) / PITCH_X)))
	var r0 := int(floor((bz - pad) / PITCH_Z))
	var r1 := int(floor((bz + pad) / PITCH_Z))
	for c in range(c0, c1 + 1):
		for r in range(r0, r1 + 1):
			for slab in block(c, r).slabs:
				out.append(slab)
	# Streets filled in: those along the nearest avenue and cross street.
	for r in range(int(round((bz - pad) / PITCH_Z)), int(round((bz + pad) / PITCH_Z)) + 1):
		if absf(bz - row_bz(r)) < WIDE_HALF + pad:
			for c in range(c0, c1 + 1):
				var filled := closure(true, c, r)
				if filled != null:
					out.append(filled)
	for c in range(int(round((bx - pad - GRID_FROM) / PITCH_X)), int(round((bx + pad - GRID_FROM) / PITCH_X)) + 1):
		if c >= 0 and c < COLUMNS and absf(bx - column_bx(c)) < CROSS_HALF + pad:
			for r in range(r0, r1 + 1):
				var filled := closure(false, c, r)
				if filled != null:
					out.append(filled)
	return out


# The walled yards behind the blast wall's two gates: (south bz, north bz,
# bz of the gate).
static func yards() -> Array[Vector3]:
	ensure()
	var gate := row_bz(_end_row)
	var tall := Vector3(minf(gate, _end_bz) - 46.0, maxf(gate, _end_bz) + 46.0, gate)
	return [tall, Vector3(-34.0, 76.0, 0.0)]


# Everything east of the grid but the two yards.
static func _end_slabs(bx: float, bz: float, pad: float, out: Array[Slab]) -> void:
	for yard in yards():
		if bz < yard.x - 200.0 or bz > yard.y + 200.0:
			continue
		out.append(Slab.new(WALL_AT, yard.x, WALL_AT + 3.0, yard.z - GATE_HALF))
		out.append(Slab.new(WALL_AT, yard.z + GATE_HALF, WALL_AT + 3.0, yard.y))
		out.append(Slab.new(WALL_AT, yard.x - 400.0, YARD_TO + 200.0, yard.x))
		out.append(Slab.new(WALL_AT, yard.y, YARD_TO + 200.0, yard.y + 400.0))
		out.append(Slab.new(YARD_TO, yard.x - 1.0, YARD_TO + 200.0, yard.y + 1.0))
		return
	out.append(Slab.new(WALL_AT, bz - 200.0, YARD_TO + 200.0, bz + 200.0))


static func solid(bx: float, bz: float, pad: float = 0.0) -> bool:
	for slab in slabs_near(bx, bz, pad + 0.1):
		if slab.outside(bx, bz).x < pad:
			return true
	return false


# How far to move a circle to bring it clear of every wall: Biome.push_out().
static func push_out(bx: float, bz: float, radius: float) -> Vector2:
	var from := Vector2(bx, bz)
	var at := from
	for slab in slabs_near(bx, bz, radius + 0.1):
		var gap := slab.outside(at.x, at.y)
		if gap.x < radius:
			at += Vector2(gap.y, gap.z) * (radius - gap.x)
	# An inside corner: a second look, in case the first wall's push went
	# into another.
	if at != from:
		for slab in slabs_near(at.x, at.y, radius + 0.1):
			var gap := slab.outside(at.x, at.y)
			if gap.x < radius - 0.001:
				at += Vector2(gap.y, gap.z) * (radius - gap.x)
	return at + _off_bumpers(at, radius) - from


static func _off_bumpers(at: Vector2, radius: float) -> Vector2:
	var c := int(floor((at.x - GRID_FROM) / PITCH_X))
	if c < 0 or c >= COLUMNS:
		return Vector2.ZERO
	var r := row_near(at.y)
	var here := Vector2(at.x - column_bx(c), at.y - row_bz(r))
	if absf(here.y) > AVE_HALF:
		return Vector2.ZERO
	var reach := radius + BUMPER
	var spot := here
	var s := street(true, c, r)
	for line in s.bumpers:
		if spot.x < line.x - reach or spot.x > line.z + reach or absf(spot.y - line.y) > reach + 1.3:
			continue
		var out := spot - Geometry2D.get_closest_point_to_segment(spot, Vector2(line.x, line.y), Vector2(line.z, line.w))
		var gap := out.length()
		if gap < BUMPER * 0.6:
			# Come through somehow: out by the clear lane, not further in.
			spot.y = line.y + (reach if s.lane_at(spot.x) > line.y else -reach)
		elif gap < reach:
			spot += out * ((reach - gap) / gap)
	return spot - here
