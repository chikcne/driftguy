class_name RainforestCover
extends RefCounted

# What stands on each 4 m square of the Rainforest: the path, its verge, a
# glade, open forest or thicket, the railway cutting, a game trail or a
# logging camp. The layout plants by it, raiders are slowed by it and tyre
# smoke hangs by it, so all three always agree with what the player sees.
#
# A chunk's map is worked out the first time anything asks about it and kept
# for the round. It is a pure function of the place and the run's seed.

const PATH := 0
const VERGE := 1
const GLADE := 2
const OPEN := 3
const THICKET := 4
const CUT := 5
const TRAIL := 6
const CAMP := 7

const CELL := 4.0
const SIDE := 16 # cells along one side of a 64 m chunk
const CHUNK := 64.0

const PATH_HALF_WIDTH := 4.5
const VERGE_WIDTH := 10.0 # from the path's centre line
const CUT_HALF_WIDTH := 14.0
const TRAIL_HALF_WIDTH := 1.9
const TRAIL_EVERY := 330.0 # one candidate chord each this many metres of path
const TRAIL_SHARE := 0.6
const TRAIL_MIN_BOW := 13.0 # the path must swing this far off a chord for it to be a shortcut
const CAMP_EVERY := 1500.0
const CAMP_FIRST := 900.0
const CAMP_RADIUS := 20.0
const SPUR_HALF_WIDTH := 2.5
const LOGGED_OUT := 1500.0 # metres of path before the east border with no thicket left
# Thicket and glades are two noise fields of their own, so that open forest
# is the ground between them and not a band round every thicket. The
# thresholds are measured to give 35% thicket and 20% glade.
const THICKET_METRES := 75.0 # lattice of the noise: patches about this across
const GLADE_METRES := 55.0
const THICKET_ABOVE := 0.555
const GLADE_BELOW := 0.428

var biome_index := 2
var _grids := {} # Vector2i -> PackedByteArray of cover classes
var _offsets := {} # Vector2i -> PackedFloat32Array of metres south of the path
var _stamp := Vector3.INF
var _trails := {} # int -> Vector4 (ax, az, bx, bz), or null where no trail runs
var _camps := {} # int -> Vector4 (camp x, camp z, path x, path z)
var _west := 0.0
var _east := 0.0


# The cover class at a point.
func at(x: float, z: float) -> int:
	var cx := int(floor(x / CHUNK))
	var cz := int(floor(z / CHUNK))
	var grid := grid_of(cx, cz)
	var ix := clampi(int((x - float(cx) * CHUNK) / CELL), 0, SIDE - 1)
	var iz := clampi(int((z - float(cz) * CHUNK) / CELL), 0, SIDE - 1)
	return grid[iz * SIDE + ix]


# How much of a forest raider's speed the cover at a point takes: 0 on open
# ground, 0.3 in open forest, 1 in thicket.
func density_at(x: float, z: float) -> float:
	var cover := at(x, z)
	return 1.0 if cover == THICKET else (0.3 if cover == OPEN else 0.0)


static func is_open_ground(cover: int) -> bool:
	return cover != OPEN and cover != THICKET


func grid_of(cx: int, cz: int) -> PackedByteArray:
	_check_stamp()
	var key := Vector2i(cx, cz)
	if _grids.has(key):
		return _grids[key]
	_build(key)
	return _grids[key]


# Metres south of the path's centre line (negative: north) of each cell of a
# chunk, by the same indexing as grid_of().
func offsets_of(cx: int, cz: int) -> PackedFloat32Array:
	grid_of(cx, cz)
	return _offsets[Vector2i(cx, cz)]


# The n-th game trail as (ax, az, bx, bz), or null when that stretch of path
# has none: a straight shortcut across a bend.
func trail(n: int) -> Variant:
	_check_stamp()
	if _trails.has(n):
		return _trails[n]
	var found: Variant = null
	var base := Route.biome_along(biome_index)
	var from := base + 420.0 + float(n) * TRAIL_EVERY + SimMath.hash2(n * 5 + 1, 77) * 60.0
	var length := 150.0 + SimMath.hash2(n * 3 + 2, 91) * 110.0
	if n >= 0 and from + length < _east_along() - LOGGED_OUT and SimMath.hash2(n * 11 + 5, 19) < TRAIL_SHARE:
		var a := Route.path_at(from)
		var b := Route.path_at(from + length)
		var bow := 0.0
		var side := 0.0
		var same_side := true
		for step in 3:
			var p := Route.path_at(from + length * float(step + 1) * 0.25)
			var off := _off_segment(p.x, p.y, a.x, a.y, b.x, b.y)
			if side != 0.0 and signf(off) != side:
				same_side = false
			side = signf(off)
			bow = maxf(bow, absf(off))
		if same_side and bow >= TRAIL_MIN_BOW and not Route.near_outpost(a.x, a.y, 60.0) and not Route.near_outpost(b.x, b.y, 60.0):
			found = Vector4(a.x, a.y, b.x, b.y)
	_trails[n] = found
	return found


# The n-th logging camp as (camp x, camp z, x and z where its spur leaves the
# path).
func camp(n: int) -> Vector4:
	_check_stamp()
	if _camps.has(n):
		return _camps[n]
	var along := Route.biome_along(biome_index) + CAMP_FIRST + float(n) * CAMP_EVERY + SimMath.hash2(n * 7 + 3, 41) * 500.0
	var on_path := Route.path_at(along)
	var side := 1.0 if SimMath.hash2(n * 13 + 1, 59) < 0.5 else -1.0
	var out := lerpf(60.0, 170.0, SimMath.hash2(n * 17 + 9, 23))
	var found := Vector4(on_path.x + cos(on_path.z) * out * side, on_path.y - sin(on_path.z) * out * side, on_path.x, on_path.y)
	_camps[n] = found
	return found


func camp_count() -> int:
	_check_stamp()
	return maxi(0, int(floor((_east_along() - LOGGED_OUT - 300.0 - Route.biome_along(biome_index) - CAMP_FIRST - 500.0) / CAMP_EVERY)) + 1)


# True in the last stretch before the Suburban border, which is logged out.
func logged_out(x: float) -> bool:
	return Route.path_along_at_x(x) > _east_along() - LOGGED_OUT


func _east_along() -> float:
	return Route.biome_along(biome_index + 1)


func _check_stamp() -> void:
	var origin := Route.round_origin()
	var stamp := Vector3(float(Route.run_seed % 1000003), origin.x, origin.y)
	if stamp != _stamp:
		_stamp = stamp
		_grids.clear()
		_offsets.clear()
		_trails.clear()
		_camps.clear()


func _build(key: Vector2i) -> void:
	var grid := PackedByteArray()
	grid.resize(SIDE * SIDE)
	var offsets := PackedFloat32Array()
	offsets.resize(SIDE * SIDE)
	var x0 := float(key.x) * CHUNK
	var z0 := float(key.y) * CHUNK
	var origin := Route.round_origin()

	# Game trails and camps that could reach this chunk, as segments.
	var base := Route.biome_along(biome_index)
	var low := Route.path_along_at_x(x0 - 280.0) - base
	var high := Route.path_along_at_x(x0 + CHUNK + 280.0) - base
	var trails: Array[Vector4] = []
	for n in range(maxi(0, int(floor((low - 420.0 - 330.0) / TRAIL_EVERY))), int(floor((high - 420.0) / TRAIL_EVERY)) + 1):
		var chord: Variant = trail(n)
		if chord != null and _segment_near_chunk(chord, x0, z0, 8.0):
			trails.append(chord)
	var camps: Array[Vector4] = []
	var most_camps := camp_count()
	for n in range(maxi(0, int(floor((low - CAMP_FIRST - 500.0) / CAMP_EVERY))), mini(most_camps, int(floor((high - CAMP_FIRST) / CAMP_EVERY)) + 1)):
		var site := camp(n)
		if _segment_near_chunk(site, x0, z0, CAMP_RADIUS + 4.0):
			camps.append(site)

	var rail_from := Route.rail_x_min()
	var rail_to := Route.rail_x_max()
	var cleared := logged_out(x0 + CHUNK * 0.5)
	for ix in SIDE:
		var x := x0 + (float(ix) + 0.5) * CELL
		var path_z := Route.path_point_at_x(x).y
		var path_lean := cos(Route.travel_heading_at(x, 0.0) - PI * 0.5) # 1 where the path runs due east
		var has_rail := x >= rail_from and x <= rail_to
		var rail_z := Route.rail_z_at(x) if has_rail else 0.0
		var rail_lean := 1.0 / sqrt(1.0 + pow(Route.rail_slope_at(x), 2.0)) if has_rail else 1.0
		for iz in SIDE:
			var z := z0 + (float(iz) + 0.5) * CELL
			# The sim's +Z is north, so a point south of the path has the smaller z.
			var south := (path_z - z) * path_lean
			var off := absf(south)
			var cover := OPEN
			if off <= PATH_HALF_WIDTH:
				cover = PATH
			elif has_rail and absf(z - rail_z) * rail_lean <= CUT_HALF_WIDTH:
				cover = CUT
			else:
				for chord in trails:
					if absf(_off_segment(x, z, chord.x, chord.y, chord.z, chord.w)) <= TRAIL_HALF_WIDTH and _along_segment(x, z, chord) > -1.0:
						cover = TRAIL
				for site in camps:
					var dx := x - site.x
					var dz := z - site.y
					if dx * dx + dz * dz <= CAMP_RADIUS * CAMP_RADIUS:
						cover = CAMP
					elif _along_segment(x, z, site) > -1.0 and absf(_off_segment(x, z, site.x, site.y, site.z, site.w)) <= SPUR_HALF_WIDTH:
						cover = CAMP
				if cover == OPEN:
					if off <= VERGE_WIDTH:
						cover = VERGE
					else:
						var gx := x + origin.x
						var gz := z + origin.y
						if _field(gx, gz, THICKET_METRES, 0) > THICKET_ABOVE:
							cover = OPEN if cleared else THICKET
						elif _field(gx, gz, GLADE_METRES, 101) < GLADE_BELOW:
							cover = GLADE
			grid[iz * SIDE + ix] = cover
			offsets[iz * SIDE + ix] = south
	_grids[key] = grid
	_offsets[key] = offsets


# Smooth noise from 0 to 1 with features about `metres` across: two lattices
# turned against each other, so that no edge runs along the grid, and a finer
# one to fray the outline.
static func _field(x: float, z: float, metres: float, salt: int) -> float:
	var ax := x * 0.8253 + z * 0.5646
	var az := -x * 0.5646 + z * 0.8253
	var bx := x * 0.8776 - z * 0.4794
	var bz := x * 0.4794 + z * 0.8776
	var fine := metres * 0.62
	return _value_noise(ax / metres, az / metres, salt) * 0.5 + _value_noise(bx / fine, bz / fine, salt + 17) * 0.36 + _value_noise(x / 17.0, z / 17.0, salt + 37) * 0.14


static func _value_noise(u: float, v: float, salt: int) -> float:
	var iu := int(floor(u))
	var iv := int(floor(v))
	var fu := u - float(iu)
	var fv := v - float(iv)
	fu = fu * fu * (3.0 - 2.0 * fu)
	fv = fv * fv * (3.0 - 2.0 * fv)
	var a := SimMath.hash2(iu + salt, iv - salt)
	var b := SimMath.hash2(iu + 1 + salt, iv - salt)
	var c := SimMath.hash2(iu + salt, iv + 1 - salt)
	var d := SimMath.hash2(iu + 1 + salt, iv + 1 - salt)
	return lerpf(lerpf(a, b, fu), lerpf(c, d, fu), fv)


# Signed distance from a point to the line through a and b.
static func _off_segment(x: float, z: float, ax: float, az: float, bx: float, bz: float) -> float:
	var dx := bx - ax
	var dz := bz - az
	var length := sqrt(dx * dx + dz * dz)
	if length < 0.001:
		return sqrt((x - ax) * (x - ax) + (z - az) * (z - az))
	return ((x - ax) * dz - (z - az) * dx) / length


# Metres along a segment (x, y) -> (z, w) of the point of it nearest a point,
# or -1 when the point lies beyond either end.
static func _along_segment(x: float, z: float, segment: Vector4) -> float:
	var dx := segment.z - segment.x
	var dz := segment.w - segment.y
	var length := sqrt(dx * dx + dz * dz)
	if length < 0.001:
		return -1.0
	var t := ((x - segment.x) * dx + (z - segment.y) * dz) / length
	return t if t >= 0.0 and t <= length else -1.0


static func _segment_near_chunk(segment: Vector4, x0: float, z0: float, pad: float) -> bool:
	return maxf(segment.x, segment.z) >= x0 - pad and minf(segment.x, segment.z) <= x0 + CHUNK + pad \
		and maxf(segment.y, segment.w) >= z0 - pad and minf(segment.y, segment.w) <= z0 + CHUNK + pad
