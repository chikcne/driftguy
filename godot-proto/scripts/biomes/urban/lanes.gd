class_name UrbanLanes
extends RefCounted

# Street questions the Tollmen ask: which street a point is on, how far it
# runs open, which way to turn for somewhere else, and where to put a raider
# so that it arrives by one of the car's own streets. In a city with no way
# round, that is the whole of their tactics (design/biomes/urban.md, 3.1).
#
# A line is a whole avenue or a whole cross street: Vector2i(1, row) or
# Vector2i(0, column), and u is how far along it a point is, in metres east or
# north. Points are in UrbanPlan's own coordinates unless a name says otherwise.

const NOWHERE := Vector2i(-1, 0)
const VIEW_PAD := 7.0
const SLOW := 8.0

const AHEAD := 0
const SIDE := 1
const BEHIND := 2

# A lane is kept for this many arrivals or seconds, so that a wave comes as
# files down one or two streets and not as a shower.
const FILE_OF := 6
const FILE_SECONDS := 1.6
const SHARES := [0.42, 0.38, 0.20]

static var _file_lane := AHEAD
static var _file_side := 1.0
static var _file_left := 0
static var _file_until := 0.0
static var _last := Vector2i(1, 0) # the street the car was last on
static var _last_dir := 1.0


static func forget() -> void:
	_file_left = 0
	_file_until = 0.0
	_last = NOWHERE
	_last_dir = 1.0


# --- where a point is ---------------------------------------------------------

# How far a point is outside the avenue (x) and the cross street (y) nearest
# to it, wall to wall; negative inside.
static func off_streets(bx: float, bz: float) -> Vector2:
	var r := UrbanPlan.row_near(bz)
	var c := UrbanPlan.column_near(bx)
	var west := c if bx >= UrbanPlan.column_bx(c) else c - 1
	return Vector2(
		absf(bz - UrbanPlan.row_bz(r)) - UrbanPlan.half_of(west, r),
		absf(bx - UrbanPlan.column_bx(c)) - UrbanPlan.CROSS_HALF,
	)


# The street a point is on, or NOWHERE in among the blocks. In a junction the
# one that runs the way (vx, vz) does.
static func line_at(bx: float, bz: float, vx: float = 1.0, vz: float = 0.0) -> Vector2i:
	if bx < UrbanPlan.GRID_FROM - UrbanPlan.CROSS_HALF:
		return Vector2i(1, UrbanPlan.row_near(bz)) if absf(vx) >= absf(vz) else Vector2i(0, 0)
	var off := off_streets(bx, bz)
	var on_avenue := off.x <= 1.0
	var on_cross := off.y <= 1.0
	if on_avenue and on_cross:
		on_avenue = absf(vx) >= absf(vz)
	if on_avenue:
		return Vector2i(1, UrbanPlan.row_near(bz))
	if on_cross:
		return Vector2i(0, UrbanPlan.column_near(bx))
	return NOWHERE


static func along(line: Vector2i, bx: float, bz: float) -> float:
	return bx if line.x == 1 else bz


static func point(line: Vector2i, u: float, v: float = 0.0) -> Vector2:
	if line.x == 1:
		return Vector2(u, UrbanPlan.row_bz(line.y) + v)
	return Vector2(UrbanPlan.column_bx(line.y) + v, u)


static func heading_of(line: Vector2i, dir: float) -> float:
	if line.x == 1:
		return PI * 0.5 if dir > 0.0 else -PI * 0.5
	return 0.0 if dir > 0.0 else PI


# Which stretch of a line u is on, and the stretch itself.
static func stretch(line: Vector2i, u: float) -> int:
	if line.x == 1:
		return int(floor((u - UrbanPlan.GRID_FROM) / UrbanPlan.PITCH_X))
	return int(floor(u / UrbanPlan.PITCH_Z))


static func street_of(line: Vector2i, n: int) -> UrbanPlan.Street:
	return UrbanPlan.street(true, n, line.y) if line.x == 1 else UrbanPlan.street(false, line.y, n)


static func junction_u(line: Vector2i, n: int) -> float:
	return UrbanPlan.column_bx(n) if line.x == 1 else UrbanPlan.row_bz(n)


static func exists(line: Vector2i, n: int) -> bool:
	return n >= 0 and n < UrbanPlan.COLUMNS if line.x == 1 else line.y >= 0 and line.y < UrbanPlan.COLUMNS


# Where the clear lane runs across the line at u.
static func lane_v(line: Vector2i, u: float) -> float:
	var n := stretch(line, u)
	if not exists(line, n):
		return 0.0
	var s := street_of(line, n)
	if line.x == 1 and line.y == 0:
		return UrbanPlan.along(s.lane if randf() < 0.5 else s.lane_south, u - junction_u(line, n))
	return s.lane_at(u - junction_u(line, n))


# How far along the line one can go from u toward u + dir * most before the
# street is closed or runs out.
static func open_run(line: Vector2i, u: float, dir: float, most: float) -> float:
	var n := stretch(line, u)
	var step := 1 if dir > 0.0 else -1
	var gone := 0.0
	for _i in 8:
		if not exists(line, n):
			if line.x == 1 and n < 0:
				return minf(most, maxf(0.0, u - 20.0) if dir < 0.0 else most)
			return gone
		if street_of(line, n).closed:
			return gone
		var edge := junction_u(line, n + 1) if dir > 0.0 else junction_u(line, n)
		gone = absf(edge - u)
		if gone >= most:
			return most
		n += step
	return gone


static func open_between(line: Vector2i, a: float, b: float) -> bool:
	return open_run(line, a, signf(b - a), absf(b - a)) >= absf(b - a) - 0.5


# A point `ahead` metres down the clear lane, for a car at `from` that makes for
# `target` further down the same street (round coordinates); `target` itself
# at a junction, off the streets and in a circus.
static func lane_ahead(from: Vector2, target: Vector2, ahead: float) -> Vector2:
	var a := UrbanPlan.local(from.x, from.y)
	var b := UrbanPlan.local(target.x, target.y)
	var line := line_at(a.x, a.y, b.x - a.x, b.y - a.y)
	if line == NOWHERE:
		return target
	var u := along(line, a.x, a.y)
	var dir := signf(along(line, b.x, b.y) - u)
	ahead = minf(ahead, absf(along(line, b.x, b.y) - u))
	if ahead < 4.0 or not same_street(a, b):
		return target
	var s := street_of(line, stretch(line, u + dir * ahead))
	var on := u + dir * ahead - junction_u(line, stretch(line, u + dir * ahead))
	if s.closed or s.lane.is_empty() or on < s.from_u() or on > s.to_u():
		return target
	var v := lane_v(line, u + dir * ahead)
	var here := a.y - UrbanPlan.row_bz(line.y) if line.x == 1 else a.x - UrbanPlan.column_bx(line.y)
	var done := on - dir * ahead if dir > 0.0 else s.length - on - ahead
	var off := absf(here - lane_v(line, u))
	if s.program == UrbanPlan.JAM and off > 4.5 and done > 29.0 - 1.4 * off and done < s.length - 27.0:
		v = signf(here) * (s.half - 3.0) # the wrong side of the jam: on down the pavement
	return UrbanPlan.world_of(point(line, u + dir * ahead, v))


# Whether one can drive straight from a to b down one street.
static func same_street(a: Vector2, b: Vector2) -> bool:
	for line: Vector2i in [Vector2i(1, UrbanPlan.row_near(a.y)), Vector2i(0, UrbanPlan.column_near(a.x))]:
		var side := 1.5 + (UrbanPlan.AVE_HALF if line.x == 1 else UrbanPlan.CROSS_HALF)
		if line == Vector2i(1, 0):
			side = UrbanPlan.WIDE_HALF + 1.5
		var va := a.y - UrbanPlan.row_bz(line.y) if line.x == 1 else a.x - UrbanPlan.column_bx(line.y)
		var vb := b.y - UrbanPlan.row_bz(line.y) if line.x == 1 else b.x - UrbanPlan.column_bx(line.y)
		if absf(va) <= side and absf(vb) <= side and open_between(line, along(line, a.x, a.y), along(line, b.x, b.y)):
			return true
	return false


# Whether a building stands between two points.
static func sight_blocked(a: Vector2, b: Vector2) -> bool:
	var length := a.distance_to(b)
	if length < 3.0:
		return false
	var mid := (a + b) * 0.5
	var slabs := UrbanPlan.slabs_near(mid.x, mid.y, length * 0.5 + 1.0)
	var steps := int(ceil(length / 3.0))
	for n in range(1, steps):
		var p := a.lerp(b, float(n) / float(steps))
		for slab in slabs:
			if absf(p.x - slab.bx) < slab.hx and absf(p.y - slab.bz) < slab.hz and slab.outside(p.x, p.y).x < -0.6:
				return true
	return false


# The nearest point to (bx, bz) that is in the open, `radius` clear of a wall.
static func in_the_street(bx: float, bz: float, radius: float = 2.0) -> Vector2:
	var at := Vector2(bx, bz)
	for _i in 3:
		var push := UrbanPlan.push_out(at.x, at.y, radius)
		if push.length_squared() < 0.0001:
			break
		at += push
	return at


# --- finding the way ------------------------------------------------------------

# Where to make for now to get from one point to another by street: straight
# there when they are on one, and otherwise the junction to turn at. The way
# is the shorter L that is not closed.
static func steer_point(from: Vector2, to: Vector2) -> Vector2:
	if from.x < UrbanPlan.GRID_FROM - 12.0 or same_street(from, to):
		return to
	if off_streets(from.x, from.y).x > 1.0 and off_streets(from.x, from.y).y > 1.0:
		# In a square or a car park: across it, or out to the nearest street.
		if absf(from.x - to.x) < 90.0 and absf(from.y - to.y) < 70.0 and not sight_blocked(from, to):
			return to
	var starts := _junctions_by(from)
	var ends := _junctions_by(to)
	var best := INF
	var via := to
	for a in starts:
		var at_a := _corner(a)
		var short := from.distance_to(at_a)
		for b in ends:
			var last := _corner(b).distance_to(to)
			for avenue_first: bool in [true, false]:
				if not _leg_open(a, b, avenue_first):
					continue
				var length := short + last + absf(at_a.x - _corner(b).x) + absf(at_a.y - _corner(b).y)
				if length >= best:
					continue
				best = length
				via = at_a
				if short < 9.0:
					# At this junction already: on to the next corner of the way.
					if a == b:
						via = to
					elif avenue_first and a.x != b.x:
						via = _corner(Vector2i(b.x, a.y))
					elif a.y != b.y:
						via = _corner(Vector2i(a.x, b.y))
					else:
						via = _corner(b)
	return via


static func _corner(j: Vector2i) -> Vector2:
	return Vector2(UrbanPlan.column_bx(j.x), UrbanPlan.row_bz(j.y))


# The junctions a point can be driven to directly.
static func _junctions_by(at: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c := UrbanPlan.column_near(at.x)
	var r := UrbanPlan.row_near(at.y)
	var off := off_streets(at.x, at.y)
	if off.x <= 1.0 and off.y <= 1.0:
		out.append(Vector2i(c, r))
		return out
	if off.x <= 1.0:
		var west := clampi(stretch(Vector2i(1, r), at.x), 0, UrbanPlan.COLUMNS - 1)
		out.append(Vector2i(west, r))
		out.append(Vector2i(west + 1, r))
	elif off.y <= 1.0:
		var south := stretch(Vector2i(0, c), at.y)
		out.append(Vector2i(c, south))
		out.append(Vector2i(c, south + 1))
	else:
		out.append(Vector2i(c, r))
	return out


static func _leg_open(a: Vector2i, b: Vector2i, avenue_first: bool) -> bool:
	if absi(a.x - b.x) > 4 or absi(a.y - b.y) > 4:
		return true # too far off to matter yet
	var row := a.y if avenue_first else b.y
	var column := b.x if avenue_first else a.x
	for c in range(mini(a.x, b.x), maxi(a.x, b.x)):
		if UrbanPlan.street(true, c, row).closed:
			return false
	for r in range(mini(a.y, b.y), maxi(a.y, b.y)):
		if UrbanPlan.street(false, column, r).closed:
			return false
	return true


# --- the car's street --------------------------------------------------------------

# The street the car is on, or was last on, and which way it is going down it
# (+1 or -1): (kind, index, direction).
static func car_street(ctx: BiomeContext) -> Vector3i:
	var car := ctx.car
	var at := UrbanPlan.local(car.x, car.z)
	var line := line_at(at.x, at.y, car.vx, car.vz)
	var v := car.vx if line.x == 1 else car.vz
	if line == NOWHERE or line.x == 0 and not (line.y >= 0 and line.y < UrbanPlan.COLUMNS):
		line = _last if _last != NOWHERE else Vector2i(1, UrbanPlan.row_near(at.y))
		v = car.vx if line.x == 1 else car.vz
	else:
		if line != _last:
			_last_dir = 1.0
			if line.x == 0:
				_last_dir = signf(car.vz) if absf(car.vz) > 0.5 else 1.0
		_last = line
	if absf(v) > 4.0:
		_last_dir = signf(v)
	return Vector3i(line.x, line.y, int(_last_dir))


# --- where raiders are put -------------------------------------------------------------

# Biome.place_spawn() for the whole zone: (x, z, heading), or null when that
# lane is no use just now.
static func place(role: String, kind: String, ctx: BiomeContext) -> Variant:
	var lane := AHEAD
	var speed := sqrt(ctx.car.vx * ctx.car.vx + ctx.car.vz * ctx.car.vz)
	var quick: bool = (ctx.enemies.specs[kind] as EnemySystem.EnemySpec).speed > maxf(speed - 3.0, 14.0)
	match role:
		"ahead", "path":
			lane = AHEAD
		"side":
			lane = SIDE
		"behind":
			lane = BEHIND
		_:
			if _file_left <= 0 or ctx.time > _file_until or ctx.time < _file_until - 60.0:
				_file_left = FILE_OF
				_file_until = ctx.time + FILE_SECONDS
				_file_side = 1.0 if randf() < 0.5 else -1.0
				_file_lane = AHEAD if ctx.time < 40.0 else _roll(speed)
			_file_left -= 1
			lane = _file_lane
			if kind == "urban_courier" and randf() < 0.3:
				lane = SIDE
			if kind == "urban_cruiser":
				lane = BEHIND if randf() < 0.6 else SIDE
	if lane == BEHIND and not quick and speed > SLOW:
		lane = SIDE
	for attempt in 3:
		var spot := _on_lane((lane + attempt) % 3, ctx)
		if spot != Vector3.INF:
			return spot
	return null


static func _roll(speed: float) -> int:
	if speed < SLOW:
		var slow := randf()
		return AHEAD if slow < 0.35 else (BEHIND if slow < 0.7 else SIDE)
	var roll := randf()
	return AHEAD if roll < SHARES[0] else (SIDE if roll < SHARES[0] + SHARES[1] else BEHIND)


static func _on_lane(lane: int, ctx: BiomeContext) -> Vector3:
	match lane:
		SIDE:
			return side_arm(ctx, _file_side if randf() < 0.85 else -_file_side)
		BEHIND:
			return down_street(ctx, -1.0, randf_range(100.0, 125.0))
	return down_street(ctx, 1.0, randf_range(115.0, 140.0))


# On the car's own street, `off` metres in front of it (way 1) or behind it
# (way -1), or further if the camera sees there. INF when the street is closed
# before that.
static func down_street(ctx: BiomeContext, way: float, off: float, spread: float = 2.2) -> Vector3:
	var street := car_street(ctx)
	var line := Vector2i(street.x, street.y)
	var dir := way * float(street.z)
	var car := UrbanPlan.local(ctx.car.x, ctx.car.z)
	var from := along(line, car.x, car.y)
	return _out_of_sight(line, from, dir, off, 215.0, spread, ctx)


# Down a cross street that meets the car's at a junction it is about to
# reach, so that one leaving now gets there about when the car does. `side`
# is which arm: +1 for north or east.
static func side_arm(ctx: BiomeContext, side: float, spread: float = 2.2) -> Vector3:
	var street := car_street(ctx)
	var line := Vector2i(street.x, street.y)
	var dir := float(street.z)
	var car := UrbanPlan.local(ctx.car.x, ctx.car.z)
	var u := along(line, car.x, car.y)
	var speed := maxf(6.0, sqrt(ctx.car.vx * ctx.car.vx + ctx.car.vz * ctx.car.vz))
	var n := next_junction(line, u + dir * 34.0, dir)
	var short := absf(junction_u(line, n) - u)
	if not is_junction(line, n) or not open_between(line, u, junction_u(line, n)):
		n = next_junction(line, u, -dir)
		short = absf(junction_u(line, n) - u)
		if not is_junction(line, n):
			return Vector3.INF
	var cross := crossing(line, n)
	var back := clampf(short / speed * 22.0, 48.0, 92.0)
	for arm: float in [side, -side]:
		var spot := _out_of_sight(cross, crossing_u(line), arm, back, 150.0, spread * 0.8, ctx)
		if spot != Vector3.INF:
			return spot
	return Vector3.INF


# The first junction at or past u, going `dir`.
static func next_junction(line: Vector2i, u: float, dir: float) -> int:
	var n := (u - UrbanPlan.GRID_FROM) / UrbanPlan.PITCH_X if line.x == 1 else u / UrbanPlan.PITCH_Z
	return int(ceil(n)) if dir > 0.0 else int(floor(n))


static func is_junction(line: Vector2i, n: int) -> bool:
	return n >= 0 and n < UrbanPlan.COLUMNS if line.x == 1 else line.y >= 0 and line.y < UrbanPlan.COLUMNS


# The street that crosses `line` at its junction n, and where on it that is.
static func crossing(line: Vector2i, n: int) -> Vector2i:
	return Vector2i(0, n) if line.x == 1 else Vector2i(1, n)


static func crossing_u(line: Vector2i) -> float:
	return UrbanPlan.row_bz(line.y) if line.x == 1 else UrbanPlan.column_bx(line.y)


static func _out_of_sight(line: Vector2i, from: float, dir: float, off: float, most: float, spread: float, ctx: BiomeContext) -> Vector3:
	var open := open_run(line, from, dir, most)
	while off <= open - 4.0:
		var u := from + dir * off
		var at := point(line, u, lane_v(line, u) + SimMath.rand_signed(spread))
		var spot := UrbanPlan.world_of(at)
		if not (SimMath.view_active and ctx.in_view(spot.x, spot.y, VIEW_PAD)):
			return Vector3(spot.x, spot.y, heading_of(line, -dir))
		off += 9.0
	return Vector3.INF


# --- those who have lost the car -------------------------------------------------------------

# Whether a raider can still get at the car as raiders do, by driving straight
# at it and round one corner: it is on the car's street, or on one that meets
# it at either end of the stretch the car is on or the next.
static func in_touch(at: Vector2, car: Vector2, street: Vector3i) -> bool:
	if at.distance_squared_to(car) < 40.0 * 40.0:
		return true
	var line := Vector2i(street.x, street.y)
	var u := along(line, car.x, car.y)
	var mine := along(line, at.x, at.y)
	var v := (at.y - UrbanPlan.row_bz(line.y)) if line.x == 1 else (at.x - UrbanPlan.column_bx(line.y))
	var half := UrbanPlan.half_of(stretch(line, at.x), line.y) if line.x == 1 else UrbanPlan.CROSS_HALF
	if absf(v) <= half + 1.0:
		return open_between(line, u, mine)
	var here := next_junction(line, u, 1.0)
	for n in range(here - 2, here + 2):
		if absf(mine - junction_u(line, n)) > (UrbanPlan.CROSS_HALF if line.x == 1 else UrbanPlan.AVE_HALF) + 1.0:
			continue
		var cross := crossing(line, n)
		return open_between(cross, crossing_u(line), along(cross, at.x, at.y))
	return false


# Stands raiders in file down a street from (at), `abreast` across it, and
# sets them going along `run`.
static func stand_in_file(members: Array[EnemySystem.Enemy], at: Vector2, run: float, abreast: int, gap_along: float, gap_across: float, ctx: BiomeContext) -> void:
	var fx := sin(run)
	var fz := cos(run)
	for n in members.size():
		var e := members[n]
		if e.life != EnemySystem.LIFE_ACTIVE:
			continue
		@warning_ignore("integer_division")
		var back := float(n / abreast) * gap_along
		var across := (float(n % abreast) - float(abreast - 1) * 0.5) * gap_across
		e.x = at.x - fx * back + fz * across
		e.z = at.y - fz * back - fx * across
		e.heading = run
		e.vx = fx * e.spec.speed * 0.8
		e.vz = fz * e.spec.speed * 0.8
	ctx.enemies._grid_valid = false
