class_name MinePlan
extends RefCounted

# The plan of Pit Nine: where the floor is and where the rock is, for the
# whole Subterranean zone. Everything else in the biome reads it: the rock
# meshes and wall colliders (MineRock), spawning, falling rock, the lamps and
# the Knocker.
#
# The mine is laid out along the path. A point is first put in the path's own
# frame: `u`, metres of path east of the biome's west border, and `d`, metres
# to the right of it (south is positive, north negative). In that frame the
# workings are an outer wall either side, wn(u) to the north and ws(u) to the
# south, with pillars standing between them. A chain of segments along u says
# what each stretch is:
#
#   SINGLE   the path alone, 26 m wide
#   TWIN     the path (24 m) with a side gallery (16 m) either side behind a
#            row of stadium pillars 22 m thick; the gaps are cross-cuts
#   HALL     one wide room with a grid of round pillars: a slalom
#   CAVERN   a natural void with an uneven edge and a few columns
#   FORK     the path splits round one long barrier pillar
#   TUBE     the last 1.5 km: no pillars, walls that swell and pinch
#
# The railway has a tunnel of its own, laid out the same way in the track's
# frame, with a service gallery behind long pillars. Rooms are cut round the
# outposts, the depots and the junction (the Landing). Everything else is
# rock.
#
# depth(x, z) is the one question: metres to the nearest wall, positive on
# open floor and negative inside rock. It is exact near a wall, which is what
# the wall colliders are sized from, and a pure function of the position and
# the run's seed. Positions are the round's; the tables are kept in corridor
# coordinates, so the mine is the same in every round of a run.

const BIOME_ID := "subterranean"
const STEP := 8.0 # metres of x between samples of the path and the track
const USTEP := 4.0 # metres of path between samples of the walls
const ROCK := -400.0 # what depth() gives for rock far from any floor
const TABLE_LEAD := 160.0 # the tables reach this far past each border

const SINGLE := 0
const TWIN := 1
const HALL := 2
const CAVERN := 3
const FORK := 4
const TUBE := 5
const TYPE_NAMES: Array[String] = ["single", "twin", "hall", "cavern", "fork", "tube"]

const ROAD_HALF := 13.0 # a single road is 26 m wide
const PATH_HALF := 12.0 # the path's gallery in a twin district
const PILLAR_HALF := 11.0 # stadium pillars are 22 m thick
const PILLAR_MID := PATH_HALF + PILLAR_HALF
const SIDE_GALLERY := 16.0
const TWIN_HALF := PATH_HALF + PILLAR_HALF * 2.0 + SIDE_GALLERY
const CROSS_CUT := 14.0
const FUNNEL := 44.0 # a twin district's pillars start this far inside it
const BLEND := 32.0 # walls slide from one segment's width to the next over twice this
const HALL_HALF := 44.0
const HALL_GRID := 28.0
const HALL_PILLAR := 4.5
const HALL_ROWS: Array[float] = [14.0, 34.0]
const FORK_ROAD := 11.0
const FORK_PILLAR_HALF := 20.0
const FORK_BRANCH := 20.0
const COLUMN_RADIUS := 5.0
const EAST_TUBES := 1500.0
const WEST_END := -34.0 # the workings end in an old fall this far west of the border

const RAIL_NORTH := 9.5 # the track runs this far from its tunnel's north wall
const RAIL_SOUTH := 20.5 # and the roadway beside it reaches this far south
const RAIL_PILLAR_MID := RAIL_SOUTH + PILLAR_HALF
const RAIL_SERVICE := RAIL_SOUTH + PILLAR_HALF * 2.0 + 14.0
const RAIL_PILLAR_LENGTH := 150.0
const RAIL_REACH := 150.0 # the tunnel is not asked about further than this from the track
const NEAR_RAIL := 116.0 # where path and track are closer than this the path runs plain
const RAIL_PLAIN := 170.0 # and the tunnel has no service gallery where they are closer than this
const DEPOT_BAY := 40.0
const OUTPOST_ROOM := 60.0

static var valid := false
static var epoch := 0 # counts the plans built: what was noted under an earlier one is stale
static var segments := 0

static var _seed := -1
static var _world := -1
static var _ox := 0.0
static var _oz := 0.0
static var _gx0 := 0.0
static var _n := 0
static var _pz := PackedFloat64Array()
static var _pm := PackedFloat64Array()
static var _pc := PackedFloat64Array()
static var _pu := PackedFloat64Array()
static var _rz := PackedFloat64Array()
static var _rm := PackedFloat64Array()
static var _rc := PackedFloat64Array()
static var _rs := PackedFloat64Array()
static var _rail_ok := PackedByteArray() # 1 where the track exists at that x
static var _room_mask := PackedInt32Array() # per x sample: which rooms reach it

static var _u0 := 0.0 # the u of the first wall sample
static var _un := 0
static var _wn := PackedFloat32Array()
static var _ws := PackedFloat32Array()
static var _seg_at := PackedInt32Array()
static var _s_type := PackedInt32Array()
static var _s_from := PackedFloat32Array()
static var _s_to := PackedFloat32Array()
static var _s_a := PackedFloat32Array() # twin: where its south row begins; hall: its first pillar; fork: the pillar's middle
static var _s_b := PackedFloat32Array() # twin: the pillar period; fork: half the pillar's straight length
static var _s_c := PackedFloat32Array() # twin: pillars in the south row; hall: pillars a row; fork: side (+1 south)
static var _s_d := PackedFloat32Array() # twin: pillars in the north row
static var _s_cols: Array[PackedVector3Array] = [] # cavern: its columns as (u, d, radius)

static var _r_ws := PackedFloat32Array() # the tunnel's south wall, by metres of track
static var _r_zone := PackedInt32Array() # which service zone a sample is in, or -1
static var _r_from := PackedFloat32Array() # per zone: where its first pillar begins
static var _r_count := PackedInt32Array()
static var _rs0 := 0.0

static var _rooms: Array[Vector4] = [] # (corridor x, corridor z, half length along x, radius): stadiums of open floor
static var _room_kind: Array[String] = []

# Set by depth_rock() for whoever asked: the path frame of the point.
static var last_u := 0.0
static var last_d := 0.0
static var last_seg := -1


# Makes sure the plan is the one for the current run and round. Cheap when
# nothing has changed; call it before asking anything.
static func ensure() -> void:
	var origin := Route.round_origin()
	_ox = origin.x
	_oz = origin.y
	var world := 1 if Route.round_biome > Route.LAST_SURFACE_BIOME else 0
	if Route.run_seed == _seed and world == _world:
		return
	_seed = Route.run_seed
	_world = world
	epoch += 1
	valid = world == 1
	if valid:
		_build()


static func biome_index() -> int:
	return Route.BIOME_ORDER.find(BIOME_ID)


# --- the question ------------------------------------------------------------

# Metres from a point to the nearest wall: positive on open floor, negative
# inside rock. Counts every pillar and column.
static func depth(x: float, z: float) -> float:
	var best := depth_rock(x, z)
	if best <= 0.0 or last_seg < 0:
		return best
	var kind := _s_type[last_seg]
	if kind == HALL:
		return minf(best, _hall_pillars(last_seg, last_u, last_d))
	if kind == CAVERN:
		for column in _s_cols[last_seg]:
			var du := last_u - column.x
			var dd := last_d - column.y
			best = minf(best, sqrt(du * du + dd * dd) - column.z)
	return best


static func is_floor(x: float, z: float, margin: float = 0.0) -> bool:
	return depth(x, z) > margin


# The same, leaving out the round pillars of a hall and the columns of a
# cavern, which stand as single colliders of their own: the rock that walls
# are built from.
static func depth_rock(x: float, z: float) -> float:
	last_seg = -1
	if not valid:
		return 1.0
	var gx := x + _ox
	var gz := z + _oz
	var f := (gx - _gx0) / STEP
	if f < 0.0 or f >= float(_n - 1):
		return ROCK
	var i := int(f)
	var t := f - float(i)
	var c := _pc[i] + (_pc[i + 1] - _pc[i]) * t
	var off := gz - (_pz[i] + (_pz[i + 1] - _pz[i]) * t)
	var d := -off * c
	var u := _pu[i] + (_pu[i + 1] - _pu[i]) * t + off * (_pm[i] + (_pm[i + 1] - _pm[i]) * t) * c
	last_u = u
	last_d = d
	var best := _workings(u, d)
	if _rail_ok[i] != 0:
		var rail_c := _rc[i] + (_rc[i + 1] - _rc[i]) * t
		var rail_off := gz - (_rz[i] + (_rz[i + 1] - _rz[i]) * t)
		if absf(rail_off) * rail_c < RAIL_REACH:
			var tunnel := _tunnel(
				_rs[i] + (_rs[i + 1] - _rs[i]) * t + rail_off * (_rm[i] + (_rm[i + 1] - _rm[i]) * t) * rail_c,
				-rail_off * rail_c,
			)
			if tunnel > best:
				best = tunnel
	var mask := _room_mask[i]
	return _room_depth(gx, gz, mask, best) if mask != 0 else best


static func _room_depth(gx: float, gz: float, mask: int, best: float) -> float:
	for r in _rooms.size():
		if mask & (1 << r) == 0:
			continue
		var room := _rooms[r]
		var ax := maxf(absf(gx - room.x) - room.z, 0.0)
		var az := gz - room.y
		var inside := room.w - sqrt(ax * ax + az * az)
		if inside > best:
			best = inside
	return best


# depth_rock for a chunk's lattice. Interpolate both frames once per x,
# keeping the order of operations in the projection onto each frame.
static func rock_grid(x0: float, z0: float, cell: float, side: int) -> PackedFloat32Array:
	var grid := PackedFloat32Array()
	grid.resize(side * side)
	for col in side:
		var gx := x0 + col * cell + _ox
		var f := (gx - _gx0) / STEP
		if not valid or f < 0.0 or f >= float(_n - 1):
			for row in side:
				grid[row * side + col] = ROCK if valid else 1.0
			continue
		var i := int(f)
		var t := f - float(i)
		var c := _pc[i] + (_pc[i + 1] - _pc[i]) * t
		var pz := _pz[i] + (_pz[i + 1] - _pz[i]) * t
		var pu := _pu[i] + (_pu[i + 1] - _pu[i]) * t
		var pm := _pm[i] + (_pm[i + 1] - _pm[i]) * t
		var rail_c := _rc[i] + (_rc[i + 1] - _rc[i]) * t
		var rz := _rz[i] + (_rz[i + 1] - _rz[i]) * t
		var rs := _rs[i] + (_rs[i + 1] - _rs[i]) * t
		var rm := _rm[i] + (_rm[i + 1] - _rm[i]) * t
		var rail_ok := _rail_ok[i] != 0
		var mask := _room_mask[i]
		for row in side:
			var gz := z0 + row * cell + _oz
			var off := gz - pz
			var best := _workings(pu + off * pm * c, -off * c)
			var rail_off := gz - rz
			if rail_ok and absf(rail_off) * rail_c < RAIL_REACH:
				best = maxf(best, _tunnel(rs + rail_off * rm * rail_c, -rail_off * rail_c))
			grid[row * side + col] = _room_depth(gx, gz, mask, best) if mask != 0 else best
	return grid


# The path's own workings, in the path's frame.
static func _workings(u: float, d: float) -> float:
	var k := (u - _u0) / USTEP
	if k < 0.0 or k >= float(_un - 1):
		return ROCK
	var ki := int(k)
	var kt := k - float(ki)
	var north_step := _wn[ki + 1] - _wn[ki]
	var south_step := _ws[ki + 1] - _ws[ki]
	var north := (_wn[ki] + north_step * kt + d) / sqrt(1.0 + north_step * north_step / (USTEP * USTEP))
	var south := (_ws[ki] + south_step * kt - d) / sqrt(1.0 + south_step * south_step / (USTEP * USTEP))
	var best := minf(minf(north, south), u - WEST_END)
	var seg := _seg_at[ki]
	last_seg = seg
	if best <= -PILLAR_HALF:
		return best
	var kind := _s_type[seg]
	if kind == TWIN:
		var period := _s_b[seg]
		var count := _s_c[seg]
		var first := _s_a[seg]
		var mid := PILLAR_MID
		if d < 0.0:
			mid = -PILLAR_MID
			count = _s_d[seg]
			first += period * 0.5
		if count >= 1.0:
			var half := (period - CROSS_CUT) * 0.5
			var index := clampf(floorf((u - first) / period), 0.0, count - 1.0)
			var along := maxf(absf(u - (first + index * period + half)) - (half - PILLAR_HALF), 0.0)
			var across := d - mid
			best = minf(best, sqrt(along * along + across * across) - PILLAR_HALF)
	elif kind == FORK:
		var along := maxf(absf(u - _s_a[seg]) - _s_b[seg], 0.0)
		var across := d - _s_c[seg] * (FORK_ROAD + FORK_PILLAR_HALF)
		best = minf(best, sqrt(along * along + across * across) - FORK_PILLAR_HALF)
	return best


# The round pillars of a hall: metres from the nearest one's face.
static func _hall_pillars(seg: int, u: float, d: float) -> float:
	var best := 1000.0
	var count := _s_c[seg]
	var side := 1.0 if d >= 0.0 else -1.0
	for row in HALL_ROWS.size():
		var first := _s_a[seg] + (HALL_GRID * 0.5 if row == 1 else 0.0)
		var most := count - (1.0 if row == 1 else 0.0)
		if most < 1.0:
			continue
		var index := clampf(roundf((u - first) / HALL_GRID), 0.0, most - 1.0)
		var du := u - (first + index * HALL_GRID)
		var dd := d - side * HALL_ROWS[row]
		best = minf(best, sqrt(du * du + dd * dd) - HALL_PILLAR)
	return best


# The railway's tunnel, in the track's frame: `s` metres of track, `d` to its
# right (south).
static func _tunnel(s: float, d: float) -> float:
	var k := (s - _rs0) / USTEP
	if k < 0.0 or k >= float(_r_ws.size() - 1):
		return ROCK
	var ki := int(k)
	var kt := k - float(ki)
	var step := _r_ws[ki + 1] - _r_ws[ki]
	var south := (_r_ws[ki] + step * kt - d) / sqrt(1.0 + step * step / (USTEP * USTEP))
	var best := minf(d + RAIL_NORTH, south)
	var zone := _r_zone[ki]
	if zone >= 0 and best > -PILLAR_HALF:
		var period := RAIL_PILLAR_LENGTH + CROSS_CUT
		var half := RAIL_PILLAR_LENGTH * 0.5
		var index := clampf(floorf((s - _r_from[zone]) / period), 0.0, float(_r_count[zone] - 1))
		var along := maxf(absf(s - (_r_from[zone] + index * period + half)) - (half - PILLAR_HALF), 0.0)
		var across := d - RAIL_PILLAR_MID
		best = minf(best, sqrt(along * along + across * across) - PILLAR_HALF)
	return best


# --- frames ------------------------------------------------------------------

# (u, d) of a point: metres of path east of the biome's west border, and
# metres to the right of the path. The same approximation depth() uses.
static func locate(x: float, z: float) -> Vector2:
	if not valid:
		return Vector2.ZERO
	var gx := x + _ox
	var f := clampf((gx - _gx0) / STEP, 0.0, float(_n) - 1.001)
	var i := int(f)
	var t := f - float(i)
	var c := lerpf(_pc[i], _pc[i + 1], t)
	var off := z + _oz - lerpf(_pz[i], _pz[i + 1], t)
	return Vector2(lerpf(_pu[i], _pu[i + 1], t) + off * lerpf(_pm[i], _pm[i + 1], t) * c, -off * c)


# The point `d` metres to the right of the path at `u`, as (x, z, heading).
static func point(u: float, d: float = 0.0) -> Vector3:
	var on_path := Route.path_at(Route.biome_along(biome_index()) + u)
	return Vector3(on_path.x + cos(on_path.z) * d, on_path.y - sin(on_path.z) * d, on_path.z)


# The u at which the path crosses a given x.
static func u_at_x(x: float) -> float:
	var f := clampf((x + _ox - _gx0) / STEP, 0.0, float(_n) - 1.001)
	var i := int(f)
	return lerpf(_pu[i], _pu[i + 1], f - float(i))


# The walls at u: (metres north of the path, metres south of it).
static func walls_at(u: float) -> Vector2:
	var k := clampf((u - _u0) / USTEP, 0.0, float(_un) - 1.001)
	var ki := int(k)
	return Vector2(lerpf(_wn[ki], _wn[ki + 1], k - float(ki)), lerpf(_ws[ki], _ws[ki + 1], k - float(ki)))


static func segment_at(u: float) -> int:
	return _seg_at[clampi(int((u - _u0) / USTEP), 0, _un - 1)]


static func segment_type(seg: int) -> int:
	return _s_type[seg]


static func segment_span(seg: int) -> Vector2:
	return Vector2(_s_from[seg], _s_to[seg])


static func type_at(x: float, z: float) -> int:
	return _s_type[segment_at(locate(x, z).x)]


# The offsets from the path, in metres to its right, of the lanes a vehicle
# can run along at u: the path first, then any side gallery or open floor.
static func lanes_at(u: float) -> PackedFloat32Array:
	var seg := segment_at(u)
	var lanes := PackedFloat32Array([0.0])
	match _s_type[seg]:
		TWIN:
			if u > _s_from[seg] + FUNNEL and u < _s_to[seg] - FUNNEL:
				var off := PILLAR_MID + PILLAR_HALF + SIDE_GALLERY * 0.5
				lanes.append(off)
				lanes.append(-off)
		HALL:
			if u > _s_from[seg] + BLEND and u < _s_to[seg] - BLEND:
				lanes.append(24.0)
				lanes.append(-24.0)
		CAVERN:
			if u > _s_from[seg] + BLEND and u < _s_to[seg] - BLEND:
				lanes.append(20.0)
				lanes.append(-20.0)
		FORK:
			if absf(u - _s_a[seg]) < _s_b[seg]:
				lanes.append(_s_c[seg] * (FORK_ROAD + FORK_PILLAR_HALF * 2.0 + FORK_BRANCH * 0.5))
	return lanes


# Open floor near (u, d) with `margin` metres clear of every wall, as (x, z,
# heading along the path); Vector3.INF when there is none on that line.
static func open_point(u: float, d: float, margin: float = 2.5) -> Vector3:
	for attempt in 3:
		var at := point(u, d if attempt == 0 else (d * 0.5 if attempt == 1 else 0.0))
		if depth(at.x, at.y) > margin:
			return at
	return Vector3.INF


# Every round pillar and column of the segments between two u, as (x, z,
# radius) in the round's coordinates.
static func pillars_between(from_u: float, to_u: float) -> PackedVector3Array:
	var found := PackedVector3Array()
	var seg := segment_at(from_u)
	while seg < segments and _s_from[seg] <= to_u:
		if _s_type[seg] == HALL:
			for row in HALL_ROWS.size():
				var first := _s_a[seg] + (HALL_GRID * 0.5 if row == 1 else 0.0)
				for n in int(_s_c[seg]) - (1 if row == 1 else 0):
					var u := first + float(n) * HALL_GRID
					if u < from_u or u > to_u:
						continue
					for side: float in [-1.0, 1.0]:
						var at := point(u, side * HALL_ROWS[row])
						found.append(Vector3(at.x, at.y, HALL_PILLAR))
		elif _s_type[seg] == CAVERN:
			for column in _s_cols[seg]:
				if column.x >= from_u and column.x <= to_u:
					var at := point(column.x, column.y)
					found.append(Vector3(at.x, at.y, column.z))
		seg += 1
	return found


# The stadium pillars a point is near, for something that eats one: the
# pillar of a twin district nearest (u, d), as (u of its middle, d of its
# middle, half its straight length), or Vector3.INF.
static func twin_pillar_near(u: float, d: float) -> Vector3:
	var seg := segment_at(u)
	if _s_type[seg] != TWIN:
		return Vector3.INF
	var period := _s_b[seg]
	var first := _s_a[seg] + (period * 0.5 if d < 0.0 else 0.0)
	var count := _s_d[seg] if d < 0.0 else _s_c[seg]
	if count < 1.0:
		return Vector3.INF
	var half := (period - CROSS_CUT) * 0.5
	var index := clampf(floorf((u - first) / period), 0.0, count - 1.0)
	return Vector3(first + index * period + half, PILLAR_MID * (-1.0 if d < 0.0 else 1.0), half - PILLAR_HALF)


# Which side of the path the cart track runs on at u: +1 south, -1 north. It
# swaps about every 200 m.
static func cart_side(u: float) -> float:
	return 1.0 if SimMath.hash2(int(floor(u / 208.0)), _seed & 0xFFFF) < 0.5 else -1.0


static func rooms() -> Array[Vector4]:
	return _rooms


# "outpost", "depot" or "landing".
static func room_kind(index: int) -> String:
	return _room_kind[index]


# True on the floor of the path's own workings, as against the railway's
# tunnel or a room. Leaves last_u and last_d set.
static func in_workings(x: float, z: float) -> bool:
	if not valid:
		return false
	depth_rock(x, z)
	return _workings(last_u, last_d) > 0.0


# The patches of bad roof between two u, as (u of the first prop, d, how many
# props, 7 m apart along the path). About one every 180 m, on the side of the
# path the cart track is not, and never in the running lane.
static func bad_roof_between(from_u: float, to_u: float) -> PackedVector3Array:
	var found := PackedVector3Array()
	if not valid:
		return found
	for k in range(int(floor(from_u / 180.0)) - 1, int(floor(to_u / 180.0)) + 1):
		if k < 1:
			continue
		var u := float(k) * 180.0 + 30.0 + SimMath.hash2(k, (_seed & 0xFFFF) + 71) * 110.0
		var count := 1 + int(SimMath.hash2(k, (_seed & 0xFFFF) + 72) * 2.99)
		if u < from_u - 14.0 or u >= to_u or u > _s_to[segments - 1] - 60.0:
			continue
		var side := -cart_side(u)
		var walls := walls_at(u + 7.0)
		var half := minf(13.0, walls.y if side > 0.0 else walls.x)
		match _s_type[segment_at(u)]:
			TWIN:
				half = minf(half, PATH_HALF)
			FORK:
				half = minf(half, FORK_ROAD)
		found.append(Vector3(u, side * maxf(6.8, half - 4.0), float(count)))
	return found


# True inside a depot's bay or the Landing, which have a steel roof: no rock
# falls there.
static func under_steel(x: float, z: float) -> bool:
	var gx := x + _ox
	var gz := z + _oz
	for r in _rooms.size():
		if _room_kind[r] == "outpost":
			continue
		var room := _rooms[r]
		var ax := maxf(absf(gx - room.x) - room.z, 0.0)
		if ax * ax + (gz - room.y) * (gz - room.y) < room.w * room.w:
			return true
	return false


# --- building ----------------------------------------------------------------

static func _build() -> void:
	var index := biome_index()
	var border := Route.biome_x(index) # the round's x of the west border
	var span := Route.BIOME_SPAN
	_gx0 = border + _ox - TABLE_LEAD
	_n = int(ceil((span + TABLE_LEAD * 2.0) / STEP)) + 1
	_pz.resize(_n)
	_pm.resize(_n)
	_pc.resize(_n)
	_pu.resize(_n)
	_rz.resize(_n)
	_rm.resize(_n)
	_rc.resize(_n)
	_rs.resize(_n)
	_rail_ok.resize(_n)
	_room_mask.resize(_n)
	_room_mask.fill(0)
	var along0 := Route.biome_along(index)
	var rail_west := Route.rail_x_min()
	var rail_east := Route.rail_x_max()
	for i in _n:
		var x := _gx0 + float(i) * STEP - _ox
		_pz[i] = Route.path_point_at_x(x).y + _oz
		_pu[i] = Route.path_along_at_x(x) - along0
		_rail_ok[i] = 1 if x >= rail_west and x <= rail_east else 0
		_rz[i] = Route.rail_z_at(clampf(x, rail_west, rail_east)) + _oz
	var track := 0.0
	for i in _n:
		var before := maxi(i - 1, 0)
		var after := mini(i + 1, _n - 1)
		var reach := float(after - before) * STEP
		_pm[i] = (_pz[after] - _pz[before]) / reach
		_pc[i] = 1.0 / sqrt(1.0 + _pm[i] * _pm[i])
		_rm[i] = (_rz[after] - _rz[before]) / reach
		_rc[i] = 1.0 / sqrt(1.0 + _rm[i] * _rm[i])
		if i > 0:
			track += sqrt(STEP * STEP + (_rz[i] - _rz[i - 1]) * (_rz[i] - _rz[i - 1]))
		_rs[i] = track

	_build_rooms(border + _ox, span)
	_build_segments()
	_build_tunnel()


# The rooms: round the four outposts, the depots and the Landing.
static func _build_rooms(gx_border: float, span: float) -> void:
	_rooms.clear()
	_room_kind.clear()
	for outpost in Route.outposts():
		var gx := float(outpost["x"]) + _ox
		if absf(gx - gx_border) > 1.0 and absf(gx - gx_border - span) > 1.0:
			continue
		# The room reaches further west of the yard than east, for the approach.
		_add_room(gx - Route.OUTPOST_EXIT - 22.0, float(outpost["z"]) + _oz, 42.0, OUTPOST_ROOM, "outpost")
	var junction := true
	for depot in Route.depot_sites():
		var gx := depot.x + _ox
		if gx < gx_border or gx > gx_border + span:
			continue
		if depot.z > 0.5 and junction:
			# The Landing: the hall the path and the track cross in.
			junction = false
			var path_z := Route.path_point_at_x(depot.x).y + _oz
			_add_room(gx, (depot.y + _oz + path_z) * 0.5, 62.0, 30.0 + absf(depot.y + _oz - path_z) * 0.5, "landing")
		_add_room(gx, depot.y + _oz, 0.0, DEPOT_BAY, "depot")


static func _add_room(gx: float, gz: float, half: float, radius: float, kind: String) -> void:
	if _rooms.size() >= 30:
		return
	var bit := 1 << _rooms.size()
	_rooms.append(Vector4(gx, gz, half, radius))
	_room_kind.append(kind)
	var reach := half + radius + STEP * 2.0 + 16.0
	for i in range(maxi(0, int((gx - reach - _gx0) / STEP)), mini(_n, int((gx + reach - _gx0) / STEP) + 2)):
		_room_mask[i] |= bit


static func _build_segments() -> void:
	var rng := SimMath.SeededRng.new(_seed * 40503 + 977)
	_u0 = floorf(_pu[0] / USTEP) * USTEP
	var u_end := _pu[_n - 1]
	_un = int(ceil((u_end - _u0) / USTEP)) + 2
	_wn.resize(_un)
	_ws.resize(_un)
	_seg_at.resize(_un)
	_s_from.clear()
	_s_to.clear()
	_s_a.clear()
	_s_b.clear()
	_s_c.clear()
	_s_d.clear()
	_s_type.clear()
	_s_cols.clear()

	# Where the path runs close to the track it is kept plain, so that the two
	# sets of workings never cut into each other: [from, to] stretches of u.
	var near: Array[Vector2] = []
	for i in _n:
		if _rail_ok[i] == 0 or absf(_pz[i] - _rz[i]) * _pc[i] >= NEAR_RAIL or _pu[i] < 200.0:
			continue
		if not near.is_empty() and _pu[i] - near[near.size() - 1].y < 300.0:
			near[near.size() - 1].y = _pu[i]
		else:
			near.append(Vector2(_pu[i], _pu[i]))
	var tubes_from := _pu[int((Route.BIOME_SPAN + TABLE_LEAD) / STEP)] - EAST_TUBES

	var u := _u0
	var last := -1
	_add_segment(SINGLE, u, 60.0)
	u = 60.0
	u = _add_segment(TWIN, u, 1200.0)
	last = TWIN
	while u < tubes_from:
		# The next stretch beside the track, if any is left.
		var near_from := INF
		var near_to := INF
		for stretch in near:
			if stretch.y + 60.0 > u:
				near_from = stretch.x - 120.0
				near_to = stretch.y + 60.0
				break
		if u >= near_from:
			u = _add_segment(SINGLE, u, minf(near_to, tubes_from))
			last = SINGLE
			continue
		var kind := last
		while kind == last:
			var roll := rng.next() * 4.25
			kind = TWIN if roll < 1.0 else (HALL if roll < 2.0 else (CAVERN if roll < 3.3 else (SINGLE if roll < 3.9 else FORK)))
		var length := 0.0
		match kind:
			TWIN:
				length = lerpf(300.0, 700.0, rng.next())
			HALL:
				length = BLEND * 2.0 + HALL_GRID * float(3 + int(rng.next() * 3.0))
			CAVERN:
				length = lerpf(170.0, 260.0, rng.next())
			SINGLE:
				length = lerpf(120.0, 280.0, rng.next())
			FORK:
				length = lerpf(100.0, 160.0, rng.next()) + 110.0
		var to := minf(minf(u + length, near_from), tubes_from)
		if to - u < 140.0:
			kind = SINGLE
			to = maxf(to, u + BLEND * 2.0)
		u = _add_segment(kind, u, to, rng)
		last = kind
	_add_segment(TUBE, u, _u0 + float(_un) * USTEP)
	segments = _s_type.size()

	# The walls, sample by sample: each segment's own width, slid into its
	# neighbours' across the boundary, then roughened where the rock is natural.
	for k in _un:
		var at := _u0 + float(k) * USTEP
		var seg := 0
		while seg < segments - 1 and at >= _s_to[seg]:
			seg += 1
		_seg_at[k] = seg
	for k in _un:
		var at := _u0 + float(k) * USTEP
		var seg := _seg_at[k]
		var here := _width(seg, at)
		if seg > 0 and at - _s_from[seg] < BLEND:
			here = _width(seg - 1, at).lerp(here, smoothstep(-BLEND, BLEND, at - _s_from[seg]))
		elif seg < segments - 1 and _s_to[seg] - at < BLEND:
			here = here.lerp(_width(seg + 1, at), smoothstep(-BLEND, BLEND, at - _s_to[seg]))
		_wn[k] = here.x
		_ws[k] = here.y


# One segment's own (north, south) wall at u, before blending.
static func _width(seg: int, u: float) -> Vector2:
	match _s_type[seg]:
		TWIN:
			return Vector2(TWIN_HALF, TWIN_HALF)
		HALL:
			return Vector2(HALL_HALF, HALL_HALF)
		CAVERN:
			var phase := float(seg) * 1.7
			var ease := smoothstep(0.0, 50.0, u - _s_from[seg]) * smoothstep(0.0, 50.0, _s_to[seg] - u)
			return Vector2(
				40.0 + ease * (7.0 * sin(u / 27.0 + phase) + 3.0 * sin(u / 9.7 + phase * 2.0)),
				38.0 + ease * (7.0 * sin(u / 23.0 + phase * 3.0) + 3.0 * sin(u / 11.3 + phase)),
			)
		FORK:
			var wide := FORK_ROAD + FORK_PILLAR_HALF * 2.0 + FORK_BRANCH
			return Vector2(FORK_ROAD + 1.0, wide) if _s_c[seg] > 0.0 else Vector2(wide, FORK_ROAD + 1.0)
		TUBE:
			return Vector2(21.0 + 7.0 * sin(u / 41.0) + 2.5 * sin(u / 13.0), 20.0 + 7.0 * sin(u / 33.0 + 2.0) + 2.5 * sin(u / 11.0))
	return Vector2(ROAD_HALF, ROAD_HALF)


static func _add_segment(kind: int, from: float, to: float, rng: SimMath.SeededRng = null) -> float:
	var a := 0.0
	var b := 0.0
	var c := 0.0
	var d := 0.0
	var cols := PackedVector3Array()
	match kind:
		TWIN:
			var roll := rng.next() if rng != null else 0.5
			b = lerpf(40.0, 72.0, roll) + CROSS_CUT
			var room := to - from - FUNNEL * 2.0
			c = floorf((room + CROSS_CUT) / b)
			a = from + FUNNEL + (room - (c * b - CROSS_CUT)) * 0.5
			d = maxf(c - 1.0, 0.0)
			if c < 1.0:
				kind = SINGLE
		HALL:
			c = roundf((to - from - BLEND * 2.0) / HALL_GRID) + 1.0
			a = (from + to) * 0.5 - (c - 1.0) * HALL_GRID * 0.5
		CAVERN:
			var count := 3 + int(rng.next() * 4.0)
			for n in count:
				var at := lerpf(from + 50.0, to - 50.0, (float(n) + 0.2 + rng.next() * 0.6) / float(count))
				# Never in the running lane: the middle 12 m of the path.
				var off := lerpf(13.0, 27.0, rng.next()) * (1.0 if (n + int(from)) % 2 == 0 else -1.0)
				cols.append(Vector3(at, off, COLUMN_RADIUS))
		FORK:
			a = (from + to) * 0.5
			b = (to - from - 110.0) * 0.5 - FORK_PILLAR_HALF
			c = 1.0 if rng.next() < 0.5 else -1.0
	_s_type.append(kind)
	_s_from.append(from)
	_s_to.append(to)
	_s_a.append(a)
	_s_b.append(b)
	_s_c.append(c)
	_s_d.append(d)
	_s_cols.append(cols)
	return to


# The railway's tunnel: plain where it is near the path, an outpost or a
# depot, and with a service gallery behind long pillars everywhere else.
static func _build_tunnel() -> void:
	_rs0 = 0.0
	var count := int(ceil(_rs[_n - 1] / USTEP)) + 2
	_r_ws.resize(count)
	_r_zone.resize(count)
	_r_zone.fill(-1)
	_r_from.clear()
	_r_count.clear()
	var plain := PackedByteArray()
	plain.resize(count)
	plain.fill(0)
	for i in _n:
		var close := _rail_ok[i] == 0 or absf(_pz[i] - _rz[i]) * _pc[i] < RAIL_PLAIN or _room_mask[i] != 0
		if close:
			for k in range(maxi(0, int((_rs[i] - 60.0) / USTEP)), mini(count, int((_rs[i] + 60.0) / USTEP))):
				plain[k] = 1
	var k := 0
	var period := RAIL_PILLAR_LENGTH + CROSS_CUT
	while k < count:
		if plain[k] != 0:
			k += 1
			continue
		var from := k
		while k < count and plain[k] == 0:
			k += 1
		var room := float(k - from) * USTEP - FUNNEL * 2.0
		var pillars := int(floor((room + CROSS_CUT) / period))
		if pillars < 1:
			continue
		for n in range(from, k):
			_r_zone[n] = _r_count.size()
		_r_from.append(float(from) * USTEP + FUNNEL + (room - (float(pillars) * period - CROSS_CUT)) * 0.5)
		_r_count.append(pillars)
	for n in count:
		var wide := 0.0
		if _r_zone[n] >= 0:
			var first := n
			var last := n
			while first > 0 and _r_zone[first - 1] == _r_zone[n] and n - first < 16:
				first -= 1
			while last < count - 1 and _r_zone[last + 1] == _r_zone[n] and last - n < 16:
				last += 1
			wide = smoothstep(0.0, BLEND * 2.0, float(mini(n - first, last - n)) * USTEP)
		_r_ws[n] = lerpf(RAIL_SOUTH, RAIL_SERVICE, wide)


# One line for each segment, for tools and the README.
static func describe() -> String:
	var lengths := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for seg in segments:
		lengths[_s_type[seg]] += _s_to[seg] - maxf(_s_from[seg], 0.0)
	var total := 0.0
	for length: float in lengths:
		total += length
	var parts := PackedStringArray()
	for kind in TYPE_NAMES.size():
		parts.append("%s %.0f%%" % [TYPE_NAMES[kind], 100.0 * float(lengths[kind]) / maxf(1.0, total)])
	return "%d segments over %.1f km: %s; %d rooms" % [segments, total / 1000.0, ", ".join(parts), _rooms.size()]
