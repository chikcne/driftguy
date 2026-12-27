class_name Lava
extends RefCounted

# The lava: where it is, how high it stands, and what the ground near it is.
# Everything in the Magma that asks about lava asks here, and so does the
# ground shader, so the picture and the game cannot disagree.
#
# How the lava meets the ground. Terrain height is one formula shared with the
# native code, so the lava does not change it. The lava has a floor of its
# own: the terrain's height plus a "dry lift" under everything it may never
# cover (the Cold Road, the railway's bank, pump pads, depots, outposts). Lava
# is wherever that floor is lower than the level:
#
#   depth(x, z) = floor_at(x, z) - level_at(x)        under 0: open lava
#
# The field is distances: how far a point is outside the nearest thing kept dry
# and how far off the nearest line of crust. They are worked out at the
# terrain's own 4 m vertices and blended across its own triangles, here and in
# the shader (World hands them to the ground mesh as a vertex attribute), so
# both read the same piecewise-linear field, and the lift and the crust are
# made from them in the same way in both. The shader compares the result with
# the same level, which it is given as uniforms.
#
# Bands, by depth `d` (design/biomes/magma.md, 3.1):
#
#   OPEN  d < 0             burns
#   SKIN  0 <= d < 0.35     holds what is light and moving at SKIN_HOLD_SPEED
#   HOT   0.35 <= d < 0.95  cooks tyres
#   COOL  above that
#
# A third thing shares the field: crust. Along the ridge lines of the terrain's
# large hills a floating crust never sinks below the skin band, whatever the
# level, so every island is joined to its neighbours and to the road by ground
# that holds a car at speed. Nothing is ever stranded without a way back.
#
# The level is set once a frame by whoever runs the tide (LavaTide), from the
# round clock. Another biome can have lava of its own: see `set_pool()`.

const COOL := 0
const HOT := 1
const SKIN := 2
const OPEN := 3

const SKIN_DEPTH := 0.35
const HOT_DEPTH := 0.95
const SKIN_HOLD_SPEED := 12.0

# The level by round clock: [seconds, metres]. Pinned to the same times as
# WorldLook.MOODS_BY_RUN_SECONDS.
const KEYS: Array[Vector2] = [
	Vector2(0.0, -3.0), Vector2(540.0, -2.2), Vector2(720.0, -1.6), Vector2(840.0, -1.2),
	Vector2(1020.0, -0.7), Vector2(1620.0, -0.1), Vector2(1800.0, 0.5),
]
const COPY_RISE := 0.125 # each nemesis copy past the first
const CAP := 1.0
const BREATH := 0.12
const BREATH_SECONDS := 40.0
const NO_LAVA := -100.0

# The west of the Magma is kept dry: the level is lower by WEST_DROP at the
# border, easing to nothing by WEST_REACH, and lower again by BORDER_DROP
# over the border itself so that no lava reaches the mines. The east ends the
# same way at Hell's border.
const WEST_DROP := 2.0
const WEST_REACH := 1500.0
const BORDER_DROP := 5.0
const BORDER_FROM := -150.0
const BORDER_TO := 250.0
const EAST_DROP := 7.0
const EAST_FROM := -300.0
const EAST_TO := 100.0
const POOL_DROP := 8.0

# The dry lift. Full within FULL_PAD of anything kept dry, falling to nothing
# over RAMP: a steep bank. The pad covers what blending a curved distance
# across a 4 m cell can lose.
const LIFT := 6.5
const FULL_PAD := 1.2
const RAMP := 6.0
const FAR := 40.0 # distances are not told apart beyond this
const ROAD_DRY := 9.0 # either side of the path's centre line: 7 m of deck and a 2 m shoulder
const DECK := 7.0
const RAIL_DRY := 9.0
const BETWEEN_DRY := 72.0 # road and track closer than this keep the ground between them dry
const PAD_RADIUS := 20.0
const PAD_OFFSET := 18.0
const PAD_EVERY := 600.0
const PAD_JITTER := 80.0
const DEAD_PUMP_FROM_END := 600.0 # the last pump before Hell is dead: no cold east of it
const OUTPOST_APRON := 70.0
const JUNCTION_APRON := 40.0
const DEPOT_APRON := 30.0

# Crust: 0 to 1 by the distance off its line, and the depth it holds the
# ground at: 1 is the middle of the skin band.
const CRUST_RISE := 1.17
const CRUST_SINK := 1.0
const CRUST_FULL := 5.4
const CRUST_FADE := 9.0

const CELL := DesertTerrain.CELL_SIZE
const CACHE_BITS := 7
const CACHE_MASK := (1 << CACHE_BITS) - 1
const STRIDE := 4 # key, metres outside what is kept dry, metres off a crust line, cold
const KEY_SCALE := 131072.0
const BUCKET := 128.0

const MAX_SLAG := 64
const MAX_FROST := 64

# --- the level, set once a frame ---

static var level := NO_LAVA # the Magma's, with the breath and any ebb in it
static var west_x := 0.0 # the Magma's borders, in the round's coordinates
static var east_x := 0.0
static var present := false # the round's world has a Magma in it
# A second stretch with a level of its own, for another biome: (from x, to x,
# level, metres it fades in and out over).
static var pool := Vector4(0.0, 0.0, NO_LAVA, 1.0)

static var pads: Array[Vector4] = [] # (x, z, 1 when its pump is dead, distance along the path)
static var gauges: Array[Vector3] = [] # where gauge towers stand: (x, z, heading)
static var dead_from_x := INF # east of this the road is no longer cold

static var slag: Array[Patch] = []
static var frost: Array[Patch] = []

static var material: ShaderMaterial # the ground's, once a LavaTide has been built

static var _generation := -1
static var _empty_field := PackedFloat32Array()
static var _circles := {} # bucket -> Array[Vector4]: (x, z, radius kept dry, cold)
static var _cells := PackedFloat64Array()
static var _fast := FastWorld.new()
static var _can_depth := _fast.has_method(&"cached_lava_depth")
static var _can_patch := _fast.has_method(&"patch_at")
static var _can_raiders := _fast.has_method(&"lava_raiders")
static var _can_drops := _fast.has_method(&"lava_drops")
static var _shape := PackedFloat64Array([LIFT, FULL_PAD, RAMP, CRUST_FULL, CRUST_FADE, CRUST_RISE, CRUST_SINK])
static var _slag_circles := PackedFloat64Array()
static var _rail_from := 0.0
static var _rail_to := 0.0
static var _field_from := 0.0 # the masks are laid out between these x: the Magma and Hell
static var _field_to := 0.0


class Patch:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var radius := 2.0
	var life := 0.0
	var span := 1.0
	var tag := "slag"


# --- setting up ---

# Lays the masks out for the round's corridor. Cheap to call: it does nothing
# until the round, the seed or the start outpost changes.
static func ensure() -> void:
	if _generation == Route.generation:
		return
	var index := Route.BIOME_ORDER.find("magma")
	west_x = Route.biome_x(index) # also initializes a default route if needed
	_generation = Route.generation
	if _cells.is_empty():
		_cells.resize((1 << (CACHE_BITS * 2)) * STRIDE)
	_cells.fill(NAN)
	_circles.clear()
	pads.clear()
	gauges.clear()
	slag.clear()
	frost.clear()
	east_x = Route.biome_x(index + 1)
	present = Route.biome_index_at(west_x + 10.0, 0.0) == index
	dead_from_x = INF
	_rail_from = Route.rail_x_min()
	_rail_to = Route.rail_x_max()
	_field_from = west_x - 400.0
	_field_to = Route.biome_x(index + 2) + 400.0
	push_constants()
	if not present:
		return
	for outpost in Route.outposts():
		var centre := Route.outpost_centre(outpost)
		if centre.x > _field_from and centre.x < _field_to:
			_add_circle(centre.x, centre.y, OUTPOST_APRON, 0.0)
	for depot in Route.depot_sites():
		if depot.x > _field_from and depot.x < _field_to:
			_add_circle(depot.x, depot.y, JUNCTION_APRON if depot.z > 0.5 else DEPOT_APRON, 1.0 if depot.x < east_x else 0.0)
	var pit := Route.terminus()
	if pit.z > 0.0:
		_add_circle(pit.x, pit.y, pit.z + 20.0, 0.0)
	# Gauge towers at the outposts' gates, the junction and the depots.
	for outpost in Route.outposts():
		var centre := Route.outpost_centre(outpost)
		if centre.x > west_x + 100.0 and centre.x < east_x + 100.0:
			gauges.append(Vector3(centre.x - Route.OUTPOST_HALF_LENGTH - 5.0, centre.y - 10.0, 0.0))
	for depot in Route.depot_sites():
		if depot.x > west_x and depot.x < east_x:
			gauges.append(Vector3(depot.x + 4.0, depot.y - 15.0, 0.0))
	# Pump pads beside the path, on alternate sides, and gauge towers between.
	var base := Route.biome_along(index)
	var length := Route.biome_along(index + 1) - base
	var count := int(floor((length - 500.0) / PAD_EVERY))
	for k in range(1, count + 1):
		var along := base + PAD_EVERY * float(k) + (SimMath.hash2(k * 7 + 1, 91) * 2.0 - 1.0) * PAD_JITTER
		var on := Route.path_at(along)
		var side := 1.0 if k % 2 == 0 else -1.0
		var px := on.x + cos(on.z) * PAD_OFFSET * side
		var pz := on.y - sin(on.z) * PAD_OFFSET * side
		var dead := k == count
		pads.append(Vector4(px, pz, 1.0 if dead else 0.0, along))
		_add_circle(px, pz, PAD_RADIUS, 0.0 if dead else 1.0)
		if dead:
			dead_from_x = on.x
		# A tower on the pad's far edge, and two more along the road to the next.
		gauges.append(Vector3(on.x + cos(on.z) * (PAD_OFFSET + 13.0) * side, on.y - sin(on.z) * (PAD_OFFSET + 13.0) * side, on.z))
		for n in [1, 2]:
			var mid := Route.path_at(along + PAD_EVERY * float(n) / 3.0)
			gauges.append(Vector3(mid.x - cos(mid.z) * 11.0 * side, mid.y + sin(mid.z) * 11.0 * side, mid.z))


static func _add_circle(x: float, z: float, radius: float, cold: float) -> void:
	var reach := radius + FULL_PAD + RAMP
	var circle := Vector4(x, z, radius, cold)
	for bx in range(int(floor((x - reach) / BUCKET)), int(floor((x + reach) / BUCKET)) + 1):
		for bz in range(int(floor((z - reach) / BUCKET)), int(floor((z + reach) / BUCKET)) + 1):
			var key := Vector2i(bx, bz)
			if not _circles.has(key):
				_circles[key] = []
			(_circles[key] as Array).append(circle)


# Gives the ground shader the numbers level_at() and depth() use, and turns
# its lava off in a world that has none.
static func push_constants() -> void:
	if material == null:
		return
	material.set_shader_parameter("lava_on", 1.0 if present else 0.0)
	material.set_shader_parameter("lava_west", Vector4(west_x, WEST_DROP, WEST_REACH, BORDER_DROP))
	material.set_shader_parameter("lava_ends", Vector4(BORDER_FROM, BORDER_TO, EAST_FROM, EAST_TO))
	material.set_shader_parameter("lava_east", Vector2(east_x, EAST_DROP))
	material.set_shader_parameter("lava_bands", Vector3(SKIN_DEPTH, HOT_DEPTH, POOL_DROP))
	material.set_shader_parameter("lava_crust", Vector4(CRUST_RISE, CRUST_SINK, CRUST_FULL, CRUST_FADE))
	material.set_shader_parameter("lava_lift", Vector3(LIFT, FULL_PAD, RAMP))
	if not present:
		material.set_shader_parameter("lava_level", NO_LAVA)


# Sets the Magma's level for this frame: the clock's, plus whatever the tide
# adds (the breath, a surge, an ebb, the rise each nemesis copy brings).
static func set_level(metres: float) -> void:
	level = metres


# Gives another biome a stretch of lava at a level of its own, between two x
# of the round's coordinates, fading in and out over `fade` metres. The bands,
# the damage and the picture all follow. NO_LAVA as the level takes it away.
static func set_pool(from_x: float, to_x: float, metres: float, fade: float = 200.0) -> void:
	pool = Vector4(from_x, to_x, metres, maxf(1.0, fade))


static func keyed_level(time_s: float) -> float:
	var last := KEYS.size() - 1
	if time_s >= KEYS[last].x:
		var copies := floorf((time_s - KEYS[last].x) / Biome.NEMESIS_EVERY)
		return minf(CAP, KEYS[last].y + COPY_RISE * copies)
	var k := 1
	while KEYS[k].x < time_s:
		k += 1
	return lerpf(KEYS[k - 1].y, KEYS[k].y, (time_s - KEYS[k - 1].x) / (KEYS[k].x - KEYS[k - 1].x))


# The stage of the round the lava is at, 1 to 6: one more at each surge.
static func stage(time_s: float) -> int:
	var n := 1
	for at: float in [540.0, 840.0, 1020.0, 1620.0, 1800.0]:
		if time_s >= at:
			n += 1
	return n


# The level at an x. The shader works out the same from the same numbers.
static func level_at(x: float) -> float:
	var here := NO_LAVA
	if present and level > NO_LAVA + 1.0:
		var into := x - west_x
		here = level - WEST_DROP * (1.0 - smoothstep(0.0, WEST_REACH, into)) \
			- BORDER_DROP * (1.0 - smoothstep(BORDER_FROM, BORDER_TO, into)) \
			- EAST_DROP * smoothstep(EAST_FROM, EAST_TO, x - east_x)
	if pool.z > NO_LAVA + 1.0:
		var theirs := pool.z - POOL_DROP * (1.0 - smoothstep(pool.x, pool.x + pool.w, x)) \
			- POOL_DROP * smoothstep(pool.y - pool.w, pool.y, x)
		here = maxf(here, theirs)
	return here


# --- the field ---

# One column of the terrain lattice. Keep the divisors in double precision
# and divide in the original order so a chunk and a single lookup agree.
class FieldColumn:
	var path_y := 0.0
	var path_sec := 1.0
	var rail_z := 0.0
	var rail_sec := 1.0
	var gap := 0.0
	var in_rail_range := false

	func prepare(x: float, min_z: float, max_z: float) -> void:
		path_y = Route.path_point_at_x(x).y
		if path_y > min_z - 60.0 and path_y < max_z + 60.0:
			var slope := Route.path_point_at_x(x + 0.5).y - Route.path_point_at_x(x - 0.5).y
			path_sec = sqrt(1.0 + slope * slope)
		in_rail_range = x > Lava._rail_from and x < Lava._rail_to
		if in_rail_range:
			rail_z = Route.rail_z_at(x)
			gap = absf(rail_z - path_y)
			if rail_z > min_z - 60.0 and rail_z < max_z + 60.0:
				var slope := Route.rail_slope_at(x)
				rail_sec = sqrt(1.0 + slope * slope)


# The distances and the cold at a terrain vertex. Pure: a function of the place
# and the round's corridor only.
static func _vertex(ix: int, iz: int, column: FieldColumn = null) -> Vector3:
	var x := float(ix) * CELL
	var z := float(iz) * CELL
	if not present or x < _field_from or x > _field_to:
		return Vector3(FAR, FAR, 0.0)
	if column == null:
		column = FieldColumn.new()
		column.prepare(x, z, z)
	# How far outside the nearest thing kept dry: under 0 is inside it.
	var out := FAR
	var cold := 0.0
	var off_path := absf(z - column.path_y)
	if off_path < 60.0:
		out = off_path / column.path_sec - ROAD_DRY
	if column.in_rail_range:
		var off_rail := absf(z - column.rail_z)
		if off_rail < 60.0:
			out = minf(out, off_rail / column.rail_sec - RAIL_DRY)
		# Where the two run side by side the ground between them stays dry, so
		# that whoever comes in on the track can always reach the road.
		var gap := column.gap
		if gap < BETWEEN_DRY + RAMP + FULL_PAD and off_path + off_rail < gap + 1.0:
			out = minf(out, gap - BETWEEN_DRY)
	var near: Variant = _circles.get(Vector2i(int(floor(x / BUCKET)), int(floor(z / BUCKET))))
	if near != null:
		for circle: Vector4 in near:
			var away := sqrt((x - circle.x) * (x - circle.x) + (z - circle.y) * (z - circle.y)) - circle.z
			out = minf(out, away)
			if circle.w > 0.5:
				cold = maxf(cold, SimMath.saturate(1.0 - away / 4.0))
	# Crust along the two families of ridge lines of the terrain's large hills
	# (where its first term is never negative), wandering a little.
	var u := x * 0.021 + 1.3
	var v := z * 0.017 - 0.4
	var a := wrapf(u - v - PI * 0.5 + 0.22 * sin((u + v) * 1.7 + 0.6), -PI, PI)
	var b := wrapf(u + v - PI * 0.5 + 0.22 * sin((u - v) * 1.3 + 2.0), -PI, PI)
	var off := minf(absf(a), absf(b)) / 0.02702
	return Vector3(maxf(out, -FAR), minf(off, FAR), cold)


# The three numbers at a point, blended over the terrain's own triangle.
static func field_at(x: float, z: float) -> Vector3:
	var gx := x / CELL
	var gz := z / CELL
	var fx := floorf(gx)
	var fz := floorf(gz)
	var ix := int(fx)
	var iz := int(fz)
	var tx := gx - fx
	var tz := gz - fz
	var v00 := _cached(ix, iz)
	var v11 := _cached(ix + 1, iz + 1)
	if tx >= tz:
		var v10 := _cached(ix + 1, iz)
		return v00 + (v10 - v00) * tx + (v11 - v10) * tz
	var v01 := _cached(ix, iz + 1)
	return v00 + (v11 - v01) * tx + (v01 - v00) * tz


static func _cached(ix: int, iz: int, column: FieldColumn = null) -> Vector3:
	var cells := _cells
	var o := ((ix & CACHE_MASK) | ((iz & CACHE_MASK) << CACHE_BITS)) * STRIDE
	var key := float(ix) * KEY_SCALE + float(iz)
	if cells[o] != key:
		var made := _vertex(ix, iz, column)
		cells[o] = key
		cells[o + 1] = made.x
		cells[o + 2] = made.y
		cells[o + 3] = made.z
		return made
	return Vector3(cells[o + 1], cells[o + 2], cells[o + 3])


# What World asks for each chunk of ground it builds (World.ground_field):
# the field at every corner, row by row.
static func field_for_chunk(base_ix: int, base_iz: int, side: int) -> PackedFloat32Array:
	ensure()
	var min_x := float(base_ix) * CELL
	var max_x := float(base_ix + side - 1) * CELL
	if not present or max_x < _field_from or min_x > _field_to:
		if _empty_field.size() != side * side * 3:
			_empty_field.resize(side * side * 3)
			_empty_field.fill(FAR)
			for i in range(2, _empty_field.size(), 3):
				_empty_field[i] = 0.0
		return _empty_field

	var out := PackedFloat32Array()
	out.resize(side * side * 3)
	var min_z := float(base_iz) * CELL
	var max_z := float(base_iz + side - 1) * CELL
	var column := FieldColumn.new()
	for local_x in side:
		var ix := base_ix + local_x
		var x := float(ix) * CELL
		if x >= _field_from and x <= _field_to:
			column.prepare(x, min_z, max_z)
		var o := local_x * 3
		for local_z in side:
			var made := _cached(ix, base_iz + local_z, column)
			out[o] = made.x
			out[o + 1] = made.y
			out[o + 2] = made.z
			o += side * 3
	return out


# Metres of ground above the lava at a point: under 0 is open lava, under
# SKIN_DEPTH skin, under HOT_DEPTH hot ground. Thrown slag and frost crust are
# not in it: see burns().
static func depth(x: float, z: float) -> float:
	var here := level_at(x)
	if here <= NO_LAVA + 1.0:
		return 100.0
	if _can_depth:
		var cached: float = _fast.call(&"cached_lava_depth", x, z, here, _cells, _shape)
		if not is_nan(cached):
			return cached
	var field := field_at(x, z)
	var lift := LIFT * SimMath.saturate(1.0 - (field.x - FULL_PAD) / RAMP)
	var crust := SimMath.saturate(1.0 + (CRUST_FULL - field.y) / CRUST_FADE)
	return maxf(DesertTerrain.ground_height(x, z) + lift - here, crust * CRUST_RISE - CRUST_SINK)


static func band(x: float, z: float) -> int:
	var d := depth(x, z)
	if d < 0.0:
		return OPEN
	if d < SKIN_DEPTH:
		return SKIN
	return HOT if d < HOT_DEPTH else COOL


static func is_open(x: float, z: float) -> bool:
	return depth(x, z) < 0.0


# Lava or skin: where what lives in the lava can go.
static func is_molten(x: float, z: float) -> bool:
	return depth(x, z) < SKIN_DEPTH


# True where something moving at `speed` is in lava: open lava, skin it is too
# slow (or too heavy) for, or thrown slag, unless frost has crusted it over.
static func burns(x: float, z: float, speed: float, heavy: bool = false) -> bool:
	if frost_at(x, z) != null:
		return false
	if slag_at(x, z) != null:
		return true
	var d := depth(x, z)
	return d < 0.0 or (d < SKIN_DEPTH and (heavy or speed < SKIN_HOLD_SPEED))


# Ground heat, 0 to 1: what cooks tyres. It goes by the ground's own height,
# so the bank of a causeway across a lake is as hot as the lake's shore.
# Cold ground (the Cold Road's deck, live pump pads, depots) is 0; frost
# crust is 0.3; thrown slag is 1.
static func heat(x: float, z: float) -> float:
	if frost_at(x, z) != null:
		return 0.3
	if slag_at(x, z) != null:
		return 1.0
	return ground_heat(x, z)


# LavaTide already knows whether frost or slag covers the car.
static func ground_heat(x: float, z: float) -> float:
	var here := level_at(x)
	if here <= NO_LAVA + 1.0:
		return 0.0
	var g := SimMath.saturate((HOT_DEPTH - (DesertTerrain.ground_height(x, z) - here)) / (HOT_DEPTH - SKIN_DEPTH))
	if g <= 0.0:
		return 0.0
	var chill := cold(x, z)
	if chill > 0.0:
		return g * (1.0 - chill)
	return g


# How cold the ground is kept, 0 to 1: the deck of the Cold Road west of the
# dead pump, live pump pads and depot aprons. Past the dead pump the deck is
# only half cold.
static func cold(x: float, z: float) -> float:
	if not present or x < west_x - 200.0 or x > east_x + 200.0:
		return 0.0
	var chill := field_at(x, z).z
	if chill >= 1.0:
		return 1.0
	if absf(z - Route.path_point_at_x(x).y) < DECK + 6.0 and Route.path_distance(x, z) < DECK:
		chill = maxf(chill, 0.5 if x > dead_from_x else 1.0)
	return chill


# --- thrown slag and frost crust ---

# A puddle of thrown lava: open lava without the drag, on any ground, for
# `seconds`. On cold ground it lasts two seconds at most, and none lands
# inside an outpost's apron.
static func add_slag(x: float, z: float, radius: float, seconds: float, tag: String = "slag") -> Patch:
	if Route.near_outpost(x, z, 14.0):
		return null
	if cold(x, z) > 0.5:
		seconds = minf(seconds, 2.0)
	_slag_circles.clear() # At capacity a new patch replaces the oldest.
	return _add_patch(slag, MAX_SLAG, x, z, radius, seconds, tag)


# Lava frozen over: dry, warm, for `seconds`. It puts out any slag under it.
static func add_frost(x: float, z: float, radius: float, seconds: float) -> Patch:
	for i in range(slag.size() - 1, -1, -1):
		var puddle := slag[i]
		if (puddle.x - x) * (puddle.x - x) + (puddle.z - z) * (puddle.z - z) < (radius + puddle.radius * 0.5) * (radius + puddle.radius * 0.5):
			slag.remove_at(i)
	# One crust near the last is the same crust, renewed.
	for crust in frost:
		if (crust.x - x) * (crust.x - x) + (crust.z - z) * (crust.z - z) < 4.5:
			crust.life = maxf(crust.life, seconds)
			return crust
	return _add_patch(frost, MAX_FROST, x, z, radius, seconds, "frost")


static func _add_patch(list: Array[Patch], most: int, x: float, z: float, radius: float, seconds: float, tag: String) -> Patch:
	if list.size() >= most:
		list.pop_front()
	var patch := Patch.new()
	patch.x = x
	patch.z = z
	patch.radius = radius
	patch.life = seconds
	patch.span = seconds
	patch.tag = tag
	list.append(patch)
	return patch


static func _slag_bounds() -> PackedFloat64Array:
	# Patches never move or grow. Expiry and frost only remove entries.
	if _slag_circles.size() != 3 * slag.size():
		_slag_circles.resize(3 * slag.size())
		for i in slag.size():
			var patch := slag[i]
			_slag_circles[3 * i] = patch.x
			_slag_circles[3 * i + 1] = patch.z
			_slag_circles[3 * i + 2] = patch.radius * patch.radius
	return _slag_circles


# Keep the original reverse visit order and recheck each candidate at the
# precise local level. Slag affects raiders even above the highest tide.
static func raider_candidates(active: Array) -> PackedInt32Array:
	if _can_raiders:
		return _fast.call(&"lava_raiders", active, maxf(level, pool.z), SKIN_DEPTH, _slag_bounds())
	return PackedInt32Array(range(active.size() - 1, -1, -1))


static func drop_candidates(drops: PackedFloat32Array) -> PackedFloat32Array:
	if _can_drops:
		return _fast.call(&"lava_drops", drops, maxf(level, pool.z))
	return drops


static func slag_at(x: float, z: float) -> Patch:
	if slag.is_empty():
		return null
	if _can_patch:
		var index: int = _fast.call(&"patch_at", x, z, _slag_bounds())
		return slag[index] if index >= 0 else null
	for patch in slag:
		if (patch.x - x) * (patch.x - x) + (patch.z - z) * (patch.z - z) < patch.radius * patch.radius:
			return patch
	return null


static func frost_at(x: float, z: float) -> Patch:
	for patch in frost:
		if (patch.x - x) * (patch.x - x) + (patch.z - z) * (patch.z - z) < patch.radius * patch.radius:
			return patch
	return null


static func age_patches(dt: float) -> void:
	_age(slag, dt)
	_age(frost, dt)


static func _age(patches: Array[Patch], dt: float) -> void:
	for i in range(patches.size() - 1, -1, -1):
		var patch := patches[i]
		patch.life -= dt
		if patch.life <= 0.0:
			patches.remove_at(i)


# --- looking for lava and for dry ground ---

# Metres of open lava on the straight line between two points.
static func lava_between(x0: float, z0: float, x1: float, z1: float, step: float = 8.0) -> float:
	var length := sqrt((x1 - x0) * (x1 - x0) + (z1 - z0) * (z1 - z0))
	var steps := maxi(1, int(ceil(length / step)))
	var wet := 0
	for i in range(1, steps + 1):
		var t := (float(i) - 0.5) / float(steps)
		if depth(lerpf(x0, x1, t), lerpf(z0, z1, t)) < 0.0:
			wet += 1
	return length * float(wet) / float(steps)


# The nearest point within `reach` whose depth is at least `least` (dry
# ground), looking outward in rings, or INF.
static func nearest_dry(x: float, z: float, reach: float = 60.0, least: float = SKIN_DEPTH) -> Vector2:
	return _nearest(x, z, reach, least, true)


# The nearest point within `reach` of open lava (or, with `most` above 0, of
# lava or skin), or INF.
static func nearest_lava(x: float, z: float, reach: float = 60.0, most: float = 0.0) -> Vector2:
	return _nearest(x, z, reach, most, false)


static func _nearest(x: float, z: float, reach: float, bound: float, above: bool) -> Vector2:
	var here := depth(x, z)
	if (here >= bound) == above:
		return Vector2(x, z)
	var ring := 4.0
	while ring <= reach:
		var count := maxi(8, int(ring * 0.9))
		var turn := SimMath.hash2(int(x), int(z)) * TAU
		for n in count:
			var angle := turn + TAU * float(n) / float(count)
			var px := x + sin(angle) * ring
			var pz := z + cos(angle) * ring
			if (depth(px, pz) >= bound) == above and not (above and Route.blocked_at(px, pz)):
				return Vector2(px, pz)
		ring += 4.0 if ring < 24.0 else 8.0
	return Vector2.INF
