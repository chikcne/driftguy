class_name Rails
extends Node3D

# The railway: one line, laid along the course Route gives it, and the train
# depots that stand on it.
#
# In a round that starts at the Desert's outpost the line begins at an empty
# depot a few kilometres down the path. In every other round it runs in from
# the west, meets the path at an empty junction depot, and runs on east past
# the railway outpost on each border. It ends for good only where its world
# does: behind Urban's railway outpost on the surface, and at the end of Hell.
#
# The layout is static state (generate()), so the world generator, the train
# and the renderer all read the same line. The node half of this file draws
# the track, the depot buildings and (through Outposts) the outposts near the
# player.
#
# Depots with a hoard are only ever found by following the line: nothing on
# the HUD points at one.
#
# Only the stretch of the line around the player is stored. Both ends are laid
# further out (ensure_around) long before the player can reach them, until an
# end of the line itself is reached.

const LINE_COUNT := 1
const POINT_STEP := 8.0 # metres of track between stored points
const INITIAL_ARM := 4000.0 # track laid either side of the line's middle at the start
# An end of the stored line that comes within EXTEND_MARGIN of the player is
# laid another EXTEND_LENGTH further out.
const EXTEND_MARGIN := 3000.0
const EXTEND_LENGTH := 2000.0
const CELL := 64.0
const NO_CELL := Vector2i(999999, 999999) # no update_around() yet this run
# Points are numbered from 0 at the line's middle (abreast of the round's
# start), negative to the west. A cell entry is line * ID_STRIDE + point
# number + ID_BIAS.
const ID_STRIDE := 1000000
const ID_BIAS := 500000

const HALF_GAUGE := 1.0
const RAIL_TOP := 0.34 # rail head above the ground
# Scenery with a collider keeps this far (plus its own footprint) off the
# centreline, which leaves the train and a car beside it room to pass.
const TRACK_CLEARANCE := 5.0
const TRACK_DECOR_CLEARANCE := 2.8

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

# Each line's stored points, POINT_STEP of track apart, and the track's
# heading at each. Index 0 holds point number _first[k].
static var _xs: Array[PackedFloat64Array] = []
static var _zs: Array[PackedFloat64Array] = []
static var _hs: Array[PackedFloat64Array] = []
static var _first := PackedInt32Array()
static var _ended := PackedByteArray() # per line: 1 once its west end is laid, then its east end
static var _cells: Dictionary = {} # Vector2i -> PackedInt32Array of point ids
static var _depot_list: Array[Vector3] = [] # (x, z, heading)
static var _depot_empty := PackedByteArray() # per depot: 1 when it holds no hoard

var _material: Material
var _outposts: Outposts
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


# Lays out the line and its depots along the course Route holds. Call it
# before the world streams in, after Route.generate() when that is called.
static func generate() -> void:
	_xs.clear()
	_zs.clear()
	_hs.clear()
	_first.clear()
	_ended.clear()
	_cells.clear()
	_depot_list.clear()
	_depot_empty.clear()

	var x := clampf(0.0, Route.rail_x_min(), Route.rail_x_max())
	var z := Route.rail_z_at(x)
	_xs.append(PackedFloat64Array([x]))
	_zs.append(PackedFloat64Array([z]))
	_hs.append(PackedFloat64Array([atan2(1.0, Route.rail_slope_at(x))]))
	_first.append(0)
	_ended.append_array([0, 0])
	_register(0, 0, x, z)
	var arm := int(INITIAL_ARM / POINT_STEP)
	_grow(0, -1, arm)
	_grow(0, 1, arm)

	for site in Route.depot_sites():
		# A depot's shed side (left of an eastbound track) is north, so it is
		# never the side nearer the camera.
		_depot_list.append(Vector3(site.x, site.y, atan2(1.0, Route.rail_slope_at(site.x))))
		_depot_empty.append(1 if site.z > 0.5 else 0)


static func _register(k: int, number: int, x: float, z: float) -> void:
	var key := Vector2i(int(floor(x / CELL)), int(floor(z / CELL)))
	var ids: PackedInt32Array = _cells.get(key, PackedInt32Array())
	ids.append(k * ID_STRIDE + number + ID_BIAS)
	_cells[key] = ids


# Lays up to `count` more points on one end of line k (way = +1 east, -1
# west), stopping for good where the line ends.
static func _grow(k: int, way: int, count: int) -> void:
	var slot := k * 2 + (1 if way > 0 else 0)
	if _ended[slot] != 0:
		return
	var xs := _xs[k]
	var zs := _zs[k]
	var hs := _hs[k]
	var edge := 0 if way < 0 else xs.size() - 1
	var number := _first[k] + edge
	var x := xs[edge]
	var slope := tan(PI * 0.5 - hs[edge])
	var limit := Route.rail_x_max() if way > 0 else Route.rail_x_min()
	var add_x := PackedFloat64Array()
	var add_z := PackedFloat64Array()
	var add_h := PackedFloat64Array()
	for _j in count:
		x += float(way) * POINT_STEP / sqrt(1.0 + slope * slope)
		if (x - limit) * float(way) > 0.0:
			_ended[slot] = 1
			break
		var z := Route.rail_z_at(x)
		slope = Route.rail_slope_at(x)
		number += way
		add_x.append(x)
		add_z.append(z)
		add_h.append(atan2(1.0, slope))
		_register(k, number, x, z)
	if add_x.is_empty():
		return
	if way > 0:
		xs.append_array(add_x)
		zs.append_array(add_z)
		hs.append_array(add_h)
	else:
		add_x.reverse()
		add_z.reverse()
		add_h.reverse()
		add_x.append_array(xs)
		add_z.append_array(zs)
		add_h.append_array(hs)
		xs = add_x
		zs = add_z
		hs = add_h
		_first[k] = number
	_xs[k] = xs
	_zs[k] = zs
	_hs[k] = hs


# Lays more track on any line end the point has come near. Called as the
# player moves, far enough ahead that the world never streams in a place
# before its track and depots are known.
static func ensure_around(x: float, z: float) -> void:
	var points := int(EXTEND_LENGTH / POINT_STEP)
	for k in _xs.size():
		for way: int in [-1, 1]:
			if _ended[k * 2 + (1 if way > 0 else 0)] != 0:
				continue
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
	var hs := _hs[k]
	var f := clampf(s / POINT_STEP - float(_first[k]), 0.0, float(hs.size() - 1) - 0.001)
	var i := int(f)
	return lerpf(hs[i], hs[i + 1], f - float(i))


# True once line k has been laid all the way to its end that way (+1 east,
# -1 west): there is no more track beyond s_max() or s_min().
static func ends(k: int, way: int) -> bool:
	return _ended[k * 2 + (1 if way > 0 else 0)] != 0


# The head position nearest `head_s` that keeps a train `length` long, running
# the way `dir` points, on the track when an end of the line is near.
static func keep_on_line(k: int, head_s: float, dir: float, length: float) -> float:
	var low := s_min(k) + (length if dir > 0.0 else 0.0)
	var high := s_max(k) - (0.0 if dir > 0.0 else length)
	if ends(k, -1) and head_s < low:
		return minf(low, high)
	if ends(k, 1) and head_s > high:
		return maxf(low, high)
	return head_s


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
				if i < 0 or i >= xs.size() - 1:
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


# True for a depot (as depot_near() gives it) that holds no hoard: a junction
# depot, or the one the Desert's line begins at.
static func depot_is_empty(depot: Vector3) -> bool:
	var index := _depot_list.find(depot)
	return index >= 0 and _depot_empty[index] != 0


# World position of a depot-frame point (n to the right of the track, t along it).
static func depot_point(depot: Vector3, n: float, t: float) -> Vector2:
	var fx := sin(depot.z)
	var fz := cos(depot.z)
	return Vector2(depot.x + fx * t + fz * n, depot.y + fz * t - fx * n)


# --- drawing ---------------------------------------------------------------

func setup(shared_material: Material) -> void:
	_material = shared_material
	_depot_meshes = _build_depot_meshes()
	_outposts = Outposts.new()
	_outposts.name = "Outposts"
	add_child(_outposts)
	_outposts.setup(shared_material)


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
	_outposts.reset()


# Keeps the track sections and depots around the focus built. After the first
# call of a run it builds at most one section per frame.
func update_around(x: float, z: float) -> void:
	var here := Vector2i(int(floor(x / CELL)), int(floor(z / CELL)))
	var first_of_run := _last_cell == NO_CELL
	if here != _last_cell:
		_last_cell = here
		ensure_around(x, z)
		_refresh_wanted(here, x, z)
		_outposts.update_around(x, z)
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
	# A biome may redress the buildings (Biome.depot_meshes); the colliders
	# and the hoard stay where they are.
	var dressed := Biomes.at(depot.x, depot.y).depot_meshes(depot_is_empty(depot))
	for entry: Array in DEPOT_STRUCTURES:
		var at := depot_point(depot, float(entry[1]), float(entry[2]))
		var node := MeshInstance3D.new()
		node.mesh = dressed.get(entry[0], _depot_meshes[entry[0]])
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
	var first := maxi(index * SECTION_POINTS - ID_BIAS, _first[k])
	var last := mini(index * SECTION_POINTS - ID_BIAS + SECTION_POINTS, _first[k] + _xs[k].size() - 1)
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
	# A section past the end of the line has no track in it.
	if not _verts.is_empty():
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
