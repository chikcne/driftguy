class_name Rails
extends Node3D

# Railway network: a few endless lines laid out afresh for each run, and the
# train depots that sit on them. Each line comes in from one cardinal
# direction and leaves toward another, either straight through or round a
# long bend, wandering as it goes. None passes close to the spawn point: the
# player comes across one after driving a little way out.
#
# The layout is static state (generate()), so the world generator, the train
# and the renderer all read the same lines. The node half of this file draws
# the track and the depot buildings near the player.
#
# A depot is only ever found by following a line: nothing on the HUD points at
# one. Depots lie a long way along a line, in both directions from where it
# passes the spawn point.
#
# Only the stretch of each line around the player is stored. Both ends are
# laid further out (ensure_around) long before the player can reach them, so
# a line never runs out, and depots keep turning up along it.

const LINE_COUNT := 3
const POINT_STEP := 8.0 # metres of track between stored points
const INITIAL_ARM := 4000.0 # track laid either side of a line's middle at the start
# An end of a line that comes within EXTEND_MARGIN of the player is laid
# another EXTEND_LENGTH further out.
const EXTEND_MARGIN := 3000.0
const EXTEND_LENGTH := 2000.0
const TURN_HALF := 380.0 # a bend is spread over this much track either side of the middle
# Wander, as a swing of the heading in radians and the track length it repeats over.
const WAVE_A1 := 0.24
const WAVE_L1 := 260.0
const WAVE_A2 := 0.16
const WAVE_L2 := 97.0
# How far from the spawn point the first line passes, and how much further out
# each additional line is placed so tracks stay well separated.
const APPROACH_MIN := 320.0
const APPROACH_MAX := 500.0
const LINE_OFFSET_STEP := 650.0
const APPROACH_TRIES := 32
const PARALLEL_CLEARANCE := 700.0 # two lines cannot run nearly parallel within this distance
const PARALLEL_MIN_SIN := 0.5 # |sin(h1 - h2)| >= 0.5 (~30 deg) required inside PARALLEL_CLEARANCE
const COARSE_STEP := 8 # stored points between coarse checks in generate()
const CELL := 64.0
const NO_CELL := Vector2i(999999, 999999) # no update_around() yet this run
# Points are numbered from 0 at a line's middle, negative one way. A cell
# entry is line * ID_STRIDE + point number + ID_BIAS.
const ID_STRIDE := 1000000
const ID_BIAS := 500000

const HALF_GAUGE := 1.0
const RAIL_TOP := 0.34 # rail head above the ground
# Scenery with a collider keeps this far (plus its own footprint) off the
# centreline, which leaves the train and a car beside it room to pass.
const TRACK_CLEARANCE := 5.0
const TRACK_DECOR_CLEARANCE := 2.8

# The first depot each way is this much track from the line's middle; the
# rest follow at about DEPOT_PERIOD.
const DEPOT_FIRST_MIN := 2600.0
const DEPOT_FIRST_MAX := 3600.0
const DEPOT_PERIOD := 4200.0
const DEPOT_JITTER := 800.0
const DEPOT_CLEAR_RADIUS := 36.0

# Depot layout in the depot's own frame: n metres to the right of the track
# (a depot's frame is turned so that negative n is never the side nearer the camera), t
# metres along it. The tall shed stands north of the line so it never hides
# the hoard in front of it. Colliders are (n, t, radius).
const DEPOT_COLLIDERS := [
	Vector3(-15.5, -6.0, 4.9),
	Vector3(-15.5, 0.0, 4.9),
	Vector3(-15.5, 6.0, 4.9),
	Vector3(13.0, 12.0, 3.0),
	Vector3(13.5, -6.0, 2.6),
	Vector3(13.5, -11.0, 2.6),
	Vector3(6.0, -24.0, 0.6),
]
# Structures as (n, t) with the mesh each one uses. The meshes are modelled
# facing the other way and turned half a circle when placed.
const DEPOT_STRUCTURES := [
	["shed", -15.5, 0.0],
	["fuel_tower", 13.0, 12.0],
	["tank", 13.5, -8.5],
	["mast", 6.0, -24.0],
]
# The scrap hoard lies in rows between the track and the shed.
const HOARD_ROWS := [-6.0, -8.2]
const HOARD_EXTRA_ROW := -3.9 # a third row, for depots after the first of a run
const HOARD_T_MIN := -10.0
const HOARD_T_MAX := 10.0
const HOARD_T_STEP := 2.5
const HOARD_REPAIR := Vector2(-7.0, 14.0)

const SECTION_POINTS := 6 # stored points per drawn section (48 m)
const SECTION_CELLS := 5 # sections are drawn within this many cells of the player
const SAMPLE_STEP := 2.0
const SLEEPER_SPACING := 1.5
const BALLAST_HALF := 2.3
const SLEEPER_HALF := 1.7
const DRAW_RANGE := 330.0 # depots further than this are not drawn

# Each line's stored points, POINT_STEP of track apart. Index 0 holds point
# number _first[k].
static var _xs: Array[PackedFloat64Array] = []
static var _zs: Array[PackedFloat64Array] = []
static var _first := PackedInt32Array()
static var _shape: Array[Vector4] = [] # per line: heading in, turn, wander phases
static var _next_depot := PackedFloat64Array() # per line: s of the next depot toward -s, then toward +s
static var _cells: Dictionary = {} # Vector2i -> PackedInt32Array of point ids
static var _depot_list: Array[Vector3] = [] # (x, z, heading)

var _material: StandardMaterial3D
var _sections: Dictionary = {} # Vector2i(line, section) -> MeshInstance3D
var _depot_nodes: Dictionary = {} # depot index -> Array[MeshInstance3D]
var _depot_meshes: Dictionary = {} # String -> ArrayMesh
var _queue: Array[Vector2i] = [] # sections waiting for their turn to be built
# The cell the focus was in at the last update_around(); NO_CELL until the
# first one of a run, which is what makes that call build everything at once.
var _last_cell := NO_CELL
var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


# Lays out a new set of lines and depots. Call before the world streams in.
static func generate() -> void:
	_xs.clear()
	_zs.clear()
	_first.clear()
	_shape.clear()
	_next_depot.clear()
	_cells.clear()
	_depot_list.clear()
	var base_angle := randf() * TAU
	var sector_angles := PackedFloat64Array()
	sector_angles.resize(LINE_COUNT * 2)
	for s in LINE_COUNT * 2:
		sector_angles[s] = base_angle + float(s) * (TAU / float(LINE_COUNT * 2)) + SimMath.rand_signed(0.14)

	# Pair the 6 distinct sectors into 3 lines so no two arms ever share a
	# heading. Either 3 straight lines (~60 deg crossings) or 1 straight line
	# cutting across 2 sweeping bends on opposite sides of the origin.
	var use_bends := randf() < 0.5
	var pairs: Array = []
	if use_bends:
		pairs = [[0, 3], [1, 5], [2, 4]]
	else:
		pairs = [[0, 3], [1, 4], [2, 5]]
		pairs.shuffle()

	var placed_coarse: Array = [] # per placed line: Array of Vector4(x, z, sin(h), cos(h))
	var near := int(3200.0 / POINT_STEP)
	var par_sq := PARALLEL_CLEARANCE * PARALLEL_CLEARANCE

	for k in LINE_COUNT:
		var from_sec: int = pairs[k][0]
		var to_sec: int = pairs[k][1]
		var a_from := sector_angles[from_sec]
		var a_to := sector_angles[to_sec]
		var h_in := SimMath.wrap_angle(a_from + PI)
		var turn := SimMath.wrap_angle(a_to - h_in)
		_shape.append(Vector4(h_in, turn, randf() * TAU, randf() * TAU))

		# Trace the stretch near the middle to find where to put it: well clear
		# of the spawn point and never running closely parallel to an earlier
		# line (clean crossings are allowed).
		var trace := PackedVector2Array()
		var coarse: Array[Vector4] = []
		for way: float in [-1.0, 1.0]:
			var at := Vector2.ZERO
			for i in near:
				var h := heading(k, way * (float(i) + 0.5) * POINT_STEP)
				at += Vector2(sin(h), cos(h)) * (POINT_STEP * way)
				trace.append(at)
				if i % COARSE_STEP == 0:
					coarse.append(Vector4(at.x, at.y, sin(h), cos(h)))

		var min_dist := APPROACH_MIN + float(k) * LINE_OFFSET_STEP
		var max_dist := APPROACH_MAX + float(k) * LINE_OFFSET_STEP
		var is_bent := use_bends and k > 0
		var bend_bisector := base_angle if k == 1 else base_angle + PI
		var best_off := Vector2.ZERO
		var best_score := -INF
		for _try in APPROACH_TRIES:
			var bearing: float
			if is_bent:
				bearing = bend_bisector + SimMath.rand_signed(0.45)
			else:
				var side := 1.0 if randf() < 0.5 else -1.0
				bearing = a_from + side * PI * 0.5 + SimMath.rand_signed(0.4)
			var dist := randf_range(min_dist, max_dist)
			var off := Vector2(sin(bearing) * dist, cos(bearing) * dist)
			var gap_sq := off.length_squared()
			for at in trace:
				gap_sq = minf(gap_sq, (at + off).length_squared())

			var par_min_sq := par_sq
			var parallel_hit := false
			for other_coarse: Array in placed_coarse:
				for pt: Vector4 in coarse:
					var ax := pt.x + off.x
					var az := pt.y + off.y
					for opt: Vector4 in other_coarse:
						var dx := ax - opt.x
						var dz := az - opt.y
						var d_sq := dx * dx + dz * dz
						if d_sq < par_sq:
							var sin_ang := absf(pt.z * opt.w - pt.w * opt.z)
							if sin_ang < PARALLEL_MIN_SIN:
								parallel_hit = true
								par_min_sq = minf(par_min_sq, d_sq)

			var target_gap := min_dist * 0.8
			var ok_spawn := gap_sq >= target_gap * target_gap
			if ok_spawn and not parallel_hit:
				best_off = off
				break
			var score := minf(gap_sq, target_gap * target_gap) + (par_min_sq if parallel_hit else par_sq * 2.0)
			if score > best_score:
				best_score = score
				best_off = off

		var shifted: Array[Vector4] = []
		shifted.resize(coarse.size())
		for i in coarse.size():
			var pt := coarse[i]
			shifted[i] = Vector4(pt.x + best_off.x, pt.y + best_off.y, pt.z, pt.w)
		placed_coarse.append(shifted)

		_xs.append(PackedFloat64Array([best_off.x]))
		_zs.append(PackedFloat64Array([best_off.y]))
		_first.append(0)
		_register(k, 0, best_off.x, best_off.y)
		_next_depot.append(-randf_range(DEPOT_FIRST_MIN, DEPOT_FIRST_MAX))
		_next_depot.append(randf_range(DEPOT_FIRST_MIN, DEPOT_FIRST_MAX))
		var arm := int(INITIAL_ARM / POINT_STEP)
		_grow(k, -1, arm)
		_grow(k, 1, arm)


static func _register(k: int, number: int, x: float, z: float) -> void:
	var key := Vector2i(int(floor(x / CELL)), int(floor(z / CELL)))
	var ids: PackedInt32Array = _cells.get(key, PackedInt32Array())
	ids.append(k * ID_STRIDE + number + ID_BIAS)
	_cells[key] = ids


# Lays `count` more points on one end of line k (way = +1 or -1), with any
# depots that fall on the new stretch.
static func _grow(k: int, way: int, count: int) -> void:
	var xs := _xs[k]
	var zs := _zs[k]
	var edge := 0 if way < 0 else xs.size() - 1
	var number := _first[k] + edge
	var x := xs[edge]
	var z := zs[edge]
	var add_x := PackedFloat64Array()
	var add_z := PackedFloat64Array()
	add_x.resize(count)
	add_z.resize(count)
	for j in count:
		var h := heading(k, (float(number) + 0.5 * float(way)) * POINT_STEP)
		number += way
		x += sin(h) * POINT_STEP * float(way)
		z += cos(h) * POINT_STEP * float(way)
		var slot := j if way > 0 else count - 1 - j
		add_x[slot] = x
		add_z[slot] = z
		_register(k, number, x, z)
	if way > 0:
		xs.append_array(add_x)
		zs.append_array(add_z)
	else:
		add_x.append_array(xs)
		add_z.append_array(zs)
		xs = add_x
		zs = add_z
		_first[k] = number
	_xs[k] = xs
	_zs[k] = zs

	var slot := k * 2 + (1 if way > 0 else 0)
	var laid := absf(float(number) * POINT_STEP) - 400.0
	while absf(_next_depot[slot]) < laid:
		var s := _next_depot[slot]
		var at := point(k, s)
		var h := heading(k, s)
		# Turn the depot's frame so its shed side (left) is never the side
		# nearer the camera, which looks north.
		if sin(h) < 0.0:
			h += PI
		_depot_list.append(Vector3(at.x, at.y, SimMath.wrap_angle(h)))
		_next_depot[slot] = s + float(way) * (DEPOT_PERIOD + SimMath.rand_signed(DEPOT_JITTER))


# Lays more track on any line end the point has come near. Called as the
# player moves, far enough ahead that the world never streams in a place
# before its track and depots are known.
static func ensure_around(x: float, z: float) -> void:
	var points := int(EXTEND_LENGTH / POINT_STEP)
	for k in _xs.size():
		for way: int in [-1, 1]:
			var edge := 0 if way < 0 else _xs[k].size() - 1
			var dx := _xs[k][edge] - x
			var dz := _zs[k][edge] - z
			if dx * dx + dz * dz < EXTEND_MARGIN * EXTEND_MARGIN:
				_grow(k, way, points)


static func line_count() -> int:
	return _xs.size()


# The track positions line k is stored between.
static func s_min(k: int) -> float:
	return float(_first[k]) * POINT_STEP


static func s_max(k: int) -> float:
	return float(_first[k] + _xs[k].size() - 1) * POINT_STEP


# Position on line k at s metres of track from its middle.
static func point(k: int, s: float) -> Vector2:
	var xs := _xs[k]
	var f := clampf(s / POINT_STEP - float(_first[k]), 0.0, float(xs.size() - 1) - 0.001)
	var i := int(f)
	var t := f - float(i)
	return Vector2(lerpf(xs[i], xs[i + 1], t), lerpf(_zs[k][i], _zs[k][i + 1], t))


# Heading (sin = +x, cos = +z) of line k at s, facing the way s increases.
static func heading(k: int, s: float) -> float:
	var shape := _shape[k]
	return shape.x + shape.y * SimMath.smoothstep_f(-TURN_HALF, TURN_HALF, s) + WAVE_A1 * sin(s / WAVE_L1 + shape.z) + WAVE_A2 * sin(s / WAVE_L2 + shape.w)


# Nearest piece of track within `reach` of a point, as (line, s, distance).
# The distance is INF when there is none. Bits set in `skip_mask` skip those lines.
static func locate(x: float, z: float, reach: float, skip_mask: int = 0) -> Vector3:
	var best := Vector3(0.0, 0.0, INF)
	var best_sq := reach * reach
	var pad := reach + POINT_STEP
	var x0 := int(floor((x - pad) / CELL))
	var x1 := int(floor((x + pad) / CELL))
	var z0 := int(floor((z - pad) / CELL))
	var z1 := int(floor((z + pad) / CELL))
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var found: Variant = _cells.get(Vector2i(cx, cz))
			if found == null:
				continue
			var ids: PackedInt32Array = found
			for id in ids:
				var k := id / ID_STRIDE
				if (skip_mask & (1 << k)) != 0:
					continue
				var number := id % ID_STRIDE - ID_BIAS
				var i := number - _first[k]
				var xs := _xs[k]
				if i >= xs.size() - 1:
					continue
				var zs := _zs[k]
				var ax := xs[i]
				var az := zs[i]
				var bx := xs[i + 1] - ax
				var bz := zs[i + 1] - az
				var t := clampf(((x - ax) * bx + (z - az) * bz) / (bx * bx + bz * bz), 0.0, 1.0)
				var dx := x - ax - bx * t
				var dz := z - az - bz * t
				var d_sq := dx * dx + dz * dz
				if d_sq < best_sq:
					best_sq = d_sq
					best = Vector3(float(k), (float(number) + t) * POINT_STEP, sqrt(d_sq))
	return best


static func near_track(x: float, z: float, pad: float) -> bool:
	return locate(x, z, pad).z < pad


# Bitmask of lines whose track comes within `margin` horizontal metres of the
# current camera screen (accounting for the track's ballast width).
# Bits set in `skip_mask` are skipped.
static func visible_lines(margin: float = 0.0, skip_mask: int = 0) -> int:
	var count := _xs.size()
	if not SimMath.view_active or count == 0:
		return 0
	var all_mask := (1 << count) - 1
	if (skip_mask & all_mask) == all_mask:
		return 0
	var pad := BALLAST_HALF + margin
	var hu := SimMath.view_half_u + pad + POINT_STEP
	var hv := SimMath.view_half_v + pad + POINT_STEP
	var rx := absf(SimMath.view_ux) * hu + absf(SimMath.view_uz) * hv
	var rz := absf(SimMath.view_uz) * hu + absf(SimMath.view_ux) * hv
	var x0 := int(floor((SimMath.view_cx - rx) / CELL))
	var x1 := int(floor((SimMath.view_cx + rx) / CELL))
	var z0 := int(floor((SimMath.view_cz - rz) / CELL))
	var z1 := int(floor((SimMath.view_cz + rz) / CELL))
	var mask := 0
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var found: Variant = _cells.get(Vector2i(cx, cz))
			if found == null:
				continue
			var ids: PackedInt32Array = found
			for id in ids:
				var k := id / ID_STRIDE
				var bit := 1 << k
				if ((mask | skip_mask) & bit) != 0:
					continue
				var number := id % ID_STRIDE - ID_BIAS
				var i := number - _first[k]
				var xs := _xs[k]
				if i < 0 or i >= xs.size() - 1:
					continue
				var zs := _zs[k]
				var ax := xs[i]
				var az := zs[i]
				var bx := xs[i + 1]
				var bz := zs[i + 1]
				var ay := DesertTerrain.ground_height(ax, az) + RAIL_TOP
				var by := DesertTerrain.ground_height(bx, bz) + RAIL_TOP
				if SimMath.segment_in_screen(ax, ay, az, bx, by, bz, pad):
					mask |= bit
					if ((mask | skip_mask) & all_mask) == all_mask:
						return mask
	return mask


# The depot whose grounds reach within `pad` of the point, or null.
static func depot_near(x: float, z: float, pad: float) -> Variant:
	var reach := DEPOT_CLEAR_RADIUS + pad
	for d in _depot_list:
		if absf(d.x - x) < reach and absf(d.y - z) < reach and (d.x - x) * (d.x - x) + (d.y - z) * (d.y - z) < reach * reach:
			return d
	return null


static func near_depot(x: float, z: float, pad: float) -> bool:
	return depot_near(x, z, pad) != null


# World position of a depot-frame point (n to the right of the track, t along it).
static func depot_point(depot: Vector3, n: float, t: float) -> Vector2:
	var fx := sin(depot.z)
	var fz := cos(depot.z)
	return Vector2(depot.x + fx * t + fz * n, depot.y + fz * t - fx * n)


# --- drawing ---------------------------------------------------------------

func setup(shared_material: StandardMaterial3D) -> void:
	_material = shared_material
	_depot_meshes = _build_depot_meshes()


# Clears what was drawn. The layout itself is replaced by generate().
func reset() -> void:
	for node: MeshInstance3D in _sections.values():
		node.queue_free()
	_sections.clear()
	for nodes: Array in _depot_nodes.values():
		for node: MeshInstance3D in nodes:
			node.queue_free()
	_depot_nodes.clear()
	_queue.clear()
	_last_cell = NO_CELL


# Keeps the track sections and depots around the focus built. After the first
# call of a run it builds at most one section per frame.
func update_around(x: float, z: float) -> void:
	var here := Vector2i(int(floor(x / CELL)), int(floor(z / CELL)))
	var first_of_run := _last_cell == NO_CELL
	if here != _last_cell:
		_last_cell = here
		ensure_around(x, z)
		_refresh_wanted(here, x, z)
	while not _queue.is_empty():
		var key: Vector2i = _queue.pop_back()
		if _sections.has(key):
			continue
		var node := _build_section(key.x, key.y)
		add_child(node)
		_sections[key] = node
		if not first_of_run:
			break


func _refresh_wanted(here: Vector2i, x: float, z: float) -> void:
	var wanted: Dictionary = {}
	_queue.clear()
	for cz in range(here.y - SECTION_CELLS, here.y + SECTION_CELLS + 1):
		for cx in range(here.x - SECTION_CELLS, here.x + SECTION_CELLS + 1):
			var found: Variant = _cells.get(Vector2i(cx, cz))
			if found == null:
				continue
			var ids: PackedInt32Array = found
			for id in ids:
				# Biased point numbers are never negative, so this divides evenly
				# across a line's middle.
				var key := Vector2i(id / ID_STRIDE, (id % ID_STRIDE) / SECTION_POINTS)
				if wanted.has(key):
					continue
				wanted[key] = true
				if not _sections.has(key):
					_queue.append(key)
	for key: Vector2i in _sections.keys():
		if not wanted.has(key):
			(_sections[key] as MeshInstance3D).queue_free()
			_sections.erase(key)

	for index in _depot_list.size():
		var d := _depot_list[index]
		var close := absf(d.x - x) < DRAW_RANGE and absf(d.y - z) < DRAW_RANGE
		if close and not _depot_nodes.has(index):
			_depot_nodes[index] = _build_depot(d)
		elif not close and _depot_nodes.has(index):
			for node: MeshInstance3D in _depot_nodes[index]:
				node.queue_free()
			_depot_nodes.erase(index)


func _build_depot(depot: Vector3) -> Array:
	var nodes: Array = []
	for entry: Array in DEPOT_STRUCTURES:
		var at := depot_point(depot, float(entry[1]), float(entry[2]))
		var node := MeshInstance3D.new()
		node.mesh = _depot_meshes[entry[0]]
		node.material_override = _material
		node.transform = SimMath.sim_transform(at.x, DesertTerrain.ground_height(at.x, at.y), at.y, depot.z + PI)
		add_child(node)
		nodes.append(node)
	return nodes


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, facing: Vector3) -> void:
	var n := (b - a).cross(d - a).normalized()
	if n.dot(facing) < 0.0:
		n = -n
	_verts.append_array([a, b, c, a, c, d])
	_normals.append_array([n, n, n, n, n, n])
	_colors.append_array([color, color, color, color, color, color])


static func _at(x: float, z: float, lift: float) -> Vector3:
	return Vector3(x, DesertTerrain.ground_height(x, z) + lift, -z)


func _build_section(k: int, index: int) -> MeshInstance3D:
	_verts.clear()
	_normals.clear()
	_colors.clear()
	var ballast := Palette.SAND_SHADOW.lerp(Palette.ROCK_DARK, 0.45)
	var ballast_dark := Palette.SAND_SHADOW.lerp(Palette.ROCK_DARK, 0.62)
	var wood := Palette.DEAD_WOOD.lerp(Palette.RAIDER_BLACK, 0.45)
	var rail_top := Color("#9a9ca3")
	var rail_side := Palette.RUST_DARK

	# `index` counts sections in biased point numbers (_refresh_wanted).
	var first := index * SECTION_POINTS - ID_BIAS
	var last := mini(first + SECTION_POINTS, _first[k] + _xs[k].size() - 1)
	var s0 := float(first) * POINT_STEP
	var length := float(last - first) * POINT_STEP
	var steps := int(round(length / SAMPLE_STEP))
	# Cross-sections: centre and unit right-hand normal at each sample.
	var cx := PackedFloat64Array()
	var cz := PackedFloat64Array()
	var nx := PackedFloat64Array()
	var nz := PackedFloat64Array()
	for i in steps + 1:
		var s := s0 + float(i) * SAMPLE_STEP
		var at := point(k, s)
		var h := heading(k, s)
		cx.append(at.x)
		cz.append(at.y)
		nx.append(cos(h))
		nz.append(-sin(h))

	for i in steps:
		var j := i + 1
		# Ballast bed, in two halves so it follows the cross slope.
		var tone := ballast if (index * steps + i) % 3 != 0 else ballast_dark
		var c0 := _at(cx[i], cz[i], 0.1)
		var c1 := _at(cx[j], cz[j], 0.1)
		for side: float in [-1.0, 1.0]:
			var e0 := _at(cx[i] + nx[i] * BALLAST_HALF * side, cz[i] + nz[i] * BALLAST_HALF * side, 0.06)
			var e1 := _at(cx[j] + nx[j] * BALLAST_HALF * side, cz[j] + nz[j] * BALLAST_HALF * side, 0.06)
			_quad(c0, c1, e1, e0, tone, Vector3.UP)
			# Rail: head plus both flanks.
			var half := 0.09
			var r0x := cx[i] + nx[i] * HALF_GAUGE * side
			var r0z := cz[i] + nz[i] * HALF_GAUGE * side
			var r1x := cx[j] + nx[j] * HALF_GAUGE * side
			var r1z := cz[j] + nz[j] * HALF_GAUGE * side
			var a_in := _at(r0x - nx[i] * half, r0z - nz[i] * half, RAIL_TOP)
			var a_out := _at(r0x + nx[i] * half, r0z + nz[i] * half, RAIL_TOP)
			var b_in := _at(r1x - nx[j] * half, r1z - nz[j] * half, RAIL_TOP)
			var b_out := _at(r1x + nx[j] * half, r1z + nz[j] * half, RAIL_TOP)
			_quad(a_in, b_in, b_out, a_out, rail_top, Vector3.UP)
			var drop := Vector3(0.0, RAIL_TOP - 0.1, 0.0)
			var out_dir := Vector3(nx[i], 0.0, -nz[i])
			_quad(a_out, b_out, b_out - drop, a_out - drop, rail_side, out_dir)
			_quad(a_in, b_in, b_in - drop, a_in - drop, rail_side, -out_dir)

	# Sleepers.
	var count := int(floor(length / SLEEPER_SPACING))
	for i in count:
		var s := s0 + (float(i) + 0.5) * SLEEPER_SPACING
		var at := point(k, s)
		var h := heading(k, s)
		var x := at.x
		var z := at.y
		var tx := sin(h) * 0.3
		var tz := cos(h) * 0.3
		var sx := cos(h) * SLEEPER_HALF
		var sz := -sin(h) * SLEEPER_HALF
		var top := 0.22
		var a := _at(x - sx - tx, z - sz - tz, top)
		var b := _at(x + sx - tx, z + sz - tz, top)
		var c := _at(x + sx + tx, z + sz + tz, top)
		var d := _at(x - sx + tx, z - sz + tz, top)
		_quad(a, b, c, d, wood, Vector3.UP)
		var drop := Vector3(0.0, top - 0.04, 0.0)
		var along := Vector3(tx, 0.0, -tz)
		_quad(d, c, c - drop, d - drop, wood, along)
		_quad(a, b, b - drop, a - drop, wood, -along)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = "Track_%d_%d" % [k, index]
	node.mesh = mesh
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _build_depot_meshes() -> Dictionary:
	var kit := ModelKit.new()
	var half_pi := PI * 0.5

	# Engine shed: a long rust barrel-vault with two bays open toward the track
	# (local -x), on a deep footing so it sits on sloping ground.
	kit \
		.box(Vector3(9.6, 2.4, 20.6), Vector3(0.0, -0.9, 0.0), Palette.CONCRETE_DARK) \
		.box(Vector3(9.0, 5.2, 20.0), Vector3(0.0, 2.6, 0.0), Palette.RUST) \
		.cylinder(9.3, 9.3, 20.4, 10, Vector3(0.0, 5.2, 0.0), Palette.RUST_LIGHT, Vector3(half_pi, 0.0, 0.0)) \
		.cylinder(9.5, 9.5, 0.5, 10, Vector3(0.0, 5.2, -6.5), Palette.RUST_DARK, Vector3(half_pi, 0.0, 0.0)) \
		.cylinder(9.5, 9.5, 0.5, 10, Vector3(0.0, 5.2, 6.5), Palette.RUST_DARK, Vector3(half_pi, 0.0, 0.0)) \
		.box(Vector3(0.3, 4.3, 6.2), Vector3(-4.45, 2.15, -5.0), Palette.RAIDER_BLACK) \
		.box(Vector3(0.3, 4.3, 6.2), Vector3(-4.45, 2.15, 5.0), Palette.RAIDER_BLACK) \
		.box(Vector3(0.34, 0.5, 20.0), Vector3(-4.45, 4.75, 0.0), Palette.RAIDER_YELLOW) \
		.box(Vector3(0.34, 5.0, 0.7), Vector3(-4.45, 2.5, 0.0), Palette.RAIDER_YELLOW) \
		.cylinder(0.9, 1.1, 3.4, 7, Vector3(2.2, 10.4, -7.0), Palette.METAL_DARK) \
		.cylinder(0.9, 1.1, 2.6, 7, Vector3(2.2, 10.0, 4.0), Palette.METAL_DARK) \
		.box(Vector3(2.4, 1.6, 2.4), Vector3(-6.4, 0.8, -11.6), Palette.RUST_LIGHT, Vector3(0.0, 0.3, 0.0)) \
		.box(Vector3(1.6, 1.2, 1.6), Vector3(-6.0, 2.2, -11.5), Palette.TEAL_DARK, Vector3(0.0, 0.7, 0.0)) \
		.cylinder(1.1, 1.1, 1.5, 8, Vector3(-6.2, 0.75, 11.8), Palette.RAIDER_RED) \
		.cylinder(1.1, 1.1, 1.5, 8, Vector3(-5.2, 0.75, 13.0), Palette.TEAL)
	var shed := kit.build()

	# Fuel tower: a raised petrol tank with a filling arm swung over the track (+x).
	for leg: Vector2 in [Vector2(1.6, 1.6), Vector2(-1.6, 1.6), Vector2(1.6, -1.6), Vector2(-1.6, -1.6)]:
		kit.box(Vector3(0.4, 9.6, 0.4), Vector3(leg.x, 3.2, leg.y), Palette.METAL_DARK)
	kit \
		.box(Vector3(3.8, 0.24, 0.24), Vector3(0.0, 3.0, 1.7), Palette.METAL, Vector3(0.0, 0.0, 0.5)) \
		.box(Vector3(3.8, 0.24, 0.24), Vector3(0.0, 3.0, -1.7), Palette.METAL, Vector3(0.0, 0.0, -0.5)) \
		.cylinder(4.8, 4.8, 3.6, 10, Vector3(0.0, 9.6, 0.0), Palette.RAIDER_RED) \
		.cylinder(5.0, 5.0, 0.45, 10, Vector3(0.0, 8.6, 0.0), Palette.RAIDER_BLACK) \
		.cylinder(5.0, 5.0, 0.45, 10, Vector3(0.0, 10.6, 0.0), Palette.RAIDER_YELLOW) \
		.cylinder(0.3, 5.0, 1.3, 10, Vector3(0.0, 12.05, 0.0), Palette.RUST_DARK) \
		.box(Vector3(8.6, 0.36, 0.36), Vector3(5.6, 7.4, 0.0), Palette.METAL) \
		.box(Vector3(0.3, 1.6, 0.3), Vector3(9.7, 6.6, 0.0), Palette.RUBBER)
	var fuel_tower := kit.build()

	# Bulk tank lying on cradles beside the line.
	kit \
		.cylinder(4.4, 4.4, 10.0, 10, Vector3(0.0, 2.9, 0.0), Palette.RAIDER_BLACK, Vector3(half_pi, 0.0, 0.0)) \
		.cylinder(4.6, 4.6, 0.6, 10, Vector3(0.0, 2.9, -2.6), Palette.RAIDER_YELLOW, Vector3(half_pi, 0.0, 0.0)) \
		.cylinder(4.6, 4.6, 0.6, 10, Vector3(0.0, 2.9, 2.6), Palette.RAIDER_YELLOW, Vector3(half_pi, 0.0, 0.0)) \
		.box(Vector3(4.0, 3.2, 0.8), Vector3(0.0, 0.2, -3.6), Palette.CONCRETE_DARK) \
		.box(Vector3(4.0, 3.2, 0.8), Vector3(0.0, 0.2, 3.6), Palette.CONCRETE_DARK) \
		.cylinder(0.7, 0.7, 1.2, 7, Vector3(0.0, 5.5, 1.0), Palette.METAL)
	var tank := kit.build()

	# Signal mast.
	kit \
		.cylinder(0.9, 1.2, 1.0, 6, Vector3(0.0, 0.3, 0.0), Palette.CONCRETE_DARK) \
		.cylinder(0.26, 0.4, 9.0, 6, Vector3(0.0, 4.5, 0.0), Palette.METAL_DARK) \
		.box(Vector3(3.4, 0.5, 0.16), Vector3(1.5, 8.2, 0.0), Palette.RAIDER_RED, Vector3(0.0, 0.0, -0.35)) \
		.box(Vector3(0.9, 0.52, 0.18), Vector3(2.75, 7.75, 0.0), Palette.RAIDER_BONE, Vector3(0.0, 0.0, -0.35)) \
		.blob(0.34, Vector3(0.0, 9.2, 0.0), Palette.RAIDER_BONE, Vector3.ONE, 0.08)
	var mast := kit.build()

	return { "shed": shed, "fuel_tower": fuel_tower, "tank": tank, "mast": mast }
