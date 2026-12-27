class_name MineRock
extends Node3D

# Builds the rock of the mine, one 64 m chunk at a time, from MinePlan.depth():
# the colliders a wall is made of, and the mesh that draws it.
#
# The colliders are laid synchronously as the chunk streams in. Every point
# of a 4 m lattice that lies 5 to 9 m inside the rock gets a round collider
# whose radius is its depth, so each touches the face exactly and none pokes
# through it: a face becomes a row of circles 4 m apart, scalloped by less
# than half a metre. Rock thinner than that gets smaller circles along its
# spine.
#
# The mesh is built a frame or so later, since a chunk streams in off screen.
# It follows the rules the fixed camera needs (design/biomes/subterranean.md,
# "How a cave reads with no ceiling"): rock tops are flat and unlit, a face
# the camera can see stands 5 m high and is painted, and an edge that would
# hide the floor behind it is bevelled down to a low lip. A self-lit ore seam
# runs along the foot of every standing face and the crest of every lip.

const CELL := 4.0
const SIDE := 16 # cells to a chunk side
const MARGIN := 2 # lattice points kept beyond the chunk on every side
const ROW := SIDE + 1 + MARGIN * 2
const TOP := 5.0 # metres a rock top stands above the floor
const LIP := 1.2 # and the lip of an edge that faces away from the camera
const BEVEL := 4.0 # metres over which a top comes down to its lip
const BAND_NEAR := 5.0 # lattice points between these depths carry a wall collider
const BAND_FAR := 9.0
const SPINE_MIN := 2.0
const FOOT := 0.8 # how far a face reaches below the floor
const SEAM := 0.36
const ROCK_TOP := Color(0.035, 0.035, 0.06)
const ORE := Color(0.35, 0.95, 0.88, 0.22) # alpha under 1 is self-lit in the scenery shader
const ARROW := Color(0.45, 1.0, 0.55, 0.2)
const SLATE_FOOT := Color(0.5, 0.48, 0.52)
const SLATE_HEAD := Color(0.2, 0.19, 0.25)
const STEEL_YELLOW := Color(0.92, 0.72, 0.16)
const RAIL_STEEL := Color(0.42, 0.42, 0.47)
const ARCH_EVERY := 32.0
const ARROW_EVERY := 24.0
const CART_OFFSET := 7.0

static var _instance: MineRock = null
static var _top_material: StandardMaterial3D = null

var _jobs: Array[Job] = []
var _initializing := false
var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _top_verts := PackedVector3Array()
var _heights := PackedFloat32Array()
var _ground := PackedFloat32Array()


class Job:
	extends RefCounted
	var node: MeshInstance3D
	var key: Vector2i
	var depth: PackedFloat32Array
	var x0 := 0.0
	var z0 := 0.0
	var solid := false # the whole chunk is rock
	var material: Material


# Lays the rock of a chunk: its colliders now, its mesh soon. Called from the
# biome's lay_out_chunk().
static func lay_out(layout: ChunkLayout) -> void:
	MinePlan.ensure()
	if not MinePlan.valid:
		return
	if not is_instance_valid(_instance) or _instance.get_parent() != layout.world:
		_instance = MineRock.new()
		_instance.name = "MineRock"
		layout.world.add_child(_instance)
	# World supplies ground immediately only for the initial batch. The
	# first mine chunks may also arrive mid-round from a neighbouring biome.
	if layout.chunk.ground != null:
		_instance._initializing = true
	var job := Job.new()
	job.key = Vector2i(layout.chunk.cx, layout.chunk.cz)
	job.x0 = layout.x0
	job.z0 = layout.z0
	job.material = layout.world._material
	job.node = MeshInstance3D.new()
	job.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layout.add_node(job.node)

	var half := layout.size * 0.5
	var middle := MinePlan.depth_rock(layout.x0 + half, layout.z0 + half)
	if middle < -(half * 1.42 + CELL * float(MARGIN) + BAND_FAR):
		job.solid = true
		_instance._jobs.append(job)
		return

	var depth := MinePlan.rock_grid(layout.x0 - MARGIN * CELL, layout.z0 - MARGIN * CELL, CELL, ROW)
	job.depth = depth

	for j in SIDE:
		var row := (j + MARGIN) * ROW + MARGIN
		for i in SIDE:
			var at := row + i
			var deep := -depth[at]
			if deep < SPINE_MIN or deep >= BAND_FAR:
				continue
			if deep < BAND_NEAR:
				# Thin rock: only its spine, where no neighbour lies deeper.
				var most := maxf(maxf(-depth[at - 1], -depth[at + 1]), maxf(-depth[at - ROW], -depth[at + ROW]))
				if deep < most - 0.05:
					continue
			layout.add_collider(layout.x0 + float(i) * CELL, layout.z0 + float(j) * CELL, deep, true, false)

	# The round pillars of a hall and the columns of a cavern stand alone.
	var frame := MinePlan.locate(layout.x0 + half, layout.z0 + half)
	if absf(frame.y) < 120.0:
		for pillar in MinePlan.pillars_between(frame.x - 70.0, frame.x + 70.0):
			if not layout.inside(pillar.x, pillar.y):
				continue
			layout.add_collider(pillar.x, pillar.y, pillar.z, true, false)
			if pillar.z > MinePlan.HALL_PILLAR + 0.1:
				var yaw := SimMath.hash2(int(pillar.x), int(pillar.y)) * TAU
				layout.add_mesh("spire", SimMath.sim_transform(
					pillar.x, DesertTerrain.ground_height(pillar.x, pillar.y) - 0.4, pillar.y, yaw, 0.0, 0.0, 0.74, 0.8, 0.74,
				))
	_instance._jobs.append(job)


func _process(_delta: float) -> void:
	if _jobs.is_empty():
		return
	# A fresh world is drawn whole on its first frame; after that a chunk
	# streams in off screen and one a frame is plenty.
	var world := get_parent() as World
	while not _jobs.is_empty():
		var job: Job = _jobs.pop_front()
		if not is_instance_valid(job.node) or job.node.is_queued_for_deletion() or not world._chunks.has(job.key):
			continue
		_build(job)
		if not _initializing:
			break
	_initializing = false


static func _top() -> StandardMaterial3D:
	if _top_material == null:
		_top_material = StandardMaterial3D.new()
		_top_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_top_material.albedo_color = ROCK_TOP
		_top_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_top_material.disable_fog = true
	return _top_material


func _build(job: Job) -> void:
	_verts.clear()
	_normals.clear()
	_colors.clear()
	_top_verts.clear()
	if job.solid:
		_build_solid(job)
	else:
		_build_rock(job)
		_build_dressing(job)
	var mesh := ArrayMesh.new()
	if not _top_verts.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _top_verts
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _top())
	if not _verts.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _verts
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_COLOR] = _colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, job.material)
	job.node.mesh = mesh


# A chunk that is rock from edge to edge: one slab, with a skirt so that no
# floor shows between it and a neighbour whose tops follow the ground.
func _build_solid(job: Job) -> void:
	var size := CELL * float(SIDE)
	var high := -INF
	for j in 3:
		for i in 3:
			high = maxf(high, DesertTerrain.ground_height(job.x0 + float(i) * size * 0.5, job.z0 + float(j) * size * 0.5))
	var y := high + TOP + 0.9
	var a := Vector3(job.x0, y, -job.z0)
	var b := Vector3(job.x0 + size, y, -job.z0)
	var c := Vector3(job.x0 + size, y, -job.z0 - size)
	var d := Vector3(job.x0, y, -job.z0 - size)
	_top_quad(a, b, c, d)
	var drop := Vector3(0.0, -8.0, 0.0)
	_top_quad(a, b, b + drop, a + drop)
	_top_quad(b, c, c + drop, b + drop)
	_top_quad(c, d, d + drop, c + drop)
	_top_quad(d, a, a + drop, d + drop)


func _top_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_top_verts.append(a)
	_top_verts.append(b)
	_top_verts.append(c)
	_top_verts.append(a)
	_top_verts.append(c)
	_top_verts.append(d)


func _build_rock(job: Job) -> void:
	var depth := job.depth
	var points := SIDE + 1
	_heights.resize(points * points)
	_ground.resize(points * points)
	# How high the rock stands at each lattice point: TOP, coming down to LIP
	# over the last BEVEL metres before an edge that faces north, away from the
	# camera, so that the floor beyond it is not hidden.
	for j in points:
		var z := job.z0 + float(j) * CELL
		for i in points:
			var at := (j + MARGIN) * ROW + i + MARGIN
			var n := j * points + i
			_ground[n] = DesertTerrain.ground_height(job.x0 + float(i) * CELL, z)
			var here := depth[at]
			var rise := TOP
			if here < 0.0:
				var gx := depth[at + 1] - depth[at - 1]
				var gz := depth[at + ROW] - depth[at - ROW]
				var north := gz / maxf(0.001, sqrt(gx * gx + gz * gz))
				if north > 0.1:
					var low := LIP + (TOP - LIP) * minf(1.0, -here / maxf(north, 0.2) / BEVEL)
					rise = lerpf(TOP, low, smoothstep(0.1, 0.6, north))
			_heights[n] = rise

	var corner_i: Array[int] = [0, 1, 1, 0]
	var corner_j: Array[int] = [0, 0, 1, 1]
	var ring: Array[Vector3] = []
	var crossing: Array[bool] = []
	for j in SIDE:
		for i in SIDE:
			var base := (j + MARGIN) * ROW + i + MARGIN
			var d0 := depth[base]
			var d1 := depth[base + 1]
			var d2 := depth[base + ROW + 1]
			var d3 := depth[base + ROW]
			var rock := (1 if d0 < 0.0 else 0) + (1 if d1 < 0.0 else 0) + (1 if d2 < 0.0 else 0) + (1 if d3 < 0.0 else 0)
			if rock == 0:
				continue
			var x := job.x0 + float(i) * CELL
			var z := job.z0 + float(j) * CELL
			var n := j * points + i
			if rock == 4:
				_top_quad(
					Vector3(x, _ground[n] + _heights[n], -z),
					Vector3(x + CELL, _ground[n + 1] + _heights[n + 1], -z),
					Vector3(x + CELL, _ground[n + points + 1] + _heights[n + points + 1], -z - CELL),
					Vector3(x, _ground[n + points] + _heights[n + points], -z - CELL),
				)
				continue
			# Walk the cell's edge: rock corners, and the points where the face
			# crosses a side. What comes out is the rock's share of the cell.
			var values: Array[float] = [d0, d1, d2, d3]
			var gx := (d1 + d2 - d0 - d3) * 0.5
			var gz := (d3 + d2 - d0 - d1) * 0.5
			var slope := maxf(0.001, sqrt(gx * gx + gz * gz))
			var north := gz / slope
			var lip := lerpf(TOP, LIP, smoothstep(0.1, 0.6, north))
			ring.clear()
			crossing.clear()
			for k in 4:
				var next := (k + 1) % 4
				var value: float = values[k]
				var px := x + float(corner_i[k]) * CELL
				var pz := z + float(corner_j[k]) * CELL
				if value < 0.0:
					var m := (j + corner_j[k]) * points + i + corner_i[k]
					ring.append(Vector3(px, _ground[m] + _heights[m], pz))
					crossing.append(false)
				var other: float = values[next]
				if (value < 0.0) != (other < 0.0):
					var t := value / (value - other)
					var qx := lerpf(px, x + float(corner_i[next]) * CELL, t)
					var qz := lerpf(pz, z + float(corner_j[next]) * CELL, t)
					ring.append(Vector3(qx, DesertTerrain.ground_height(qx, qz), qz))
					crossing.append(true)
			# The top, as a fan. A crossing point sits at the lip's height.
			var count := ring.size()
			var first := ring[0]
			var first_y := first.y + (lip if crossing[0] else 0.0)
			for k in range(1, count - 1):
				var p := ring[k]
				var q := ring[k + 1]
				_top_verts.append(Vector3(first.x, first_y, -first.z))
				_top_verts.append(Vector3(p.x, p.y + (lip if crossing[k] else 0.0), -p.z))
				_top_verts.append(Vector3(q.x, q.y + (lip if crossing[k + 1] else 0.0), -q.z))
			# The face, between each pair of crossings.
			for k in count:
				var after := (k + 1) % count
				if not (crossing[k] and crossing[after]):
					continue
				_face(ring[k], ring[after], lip, Vector3(gx / slope, 0.0, -gz / slope), north, i + j * 31 + int(x) * 7)


# One strip of rock face between two points on the floor (sim x, floor y,
# sim z), `rise` metres high, facing `normal`. A face that looks north is
# never seen by the camera, so only the seam along its crest is drawn.
func _face(a: Vector3, b: Vector3, rise: float, normal: Vector3, north: float, salt: int) -> void:
	var a_low := Vector3(a.x, a.y - FOOT, -a.z)
	var b_low := Vector3(b.x, b.y - FOOT, -b.z)
	var a_high := Vector3(a.x, a.y + rise, -a.z)
	var b_high := Vector3(b.x, b.y + rise, -b.z)
	var out := normal * 0.06
	if north > 0.35:
		# A lip: the seam lies along its crest, where the camera looks down on it.
		var back := Vector3(-normal.x, 0.0, -normal.z) * 0.45
		_quad(a_high + out, b_high + out, b_high + back + Vector3(0.0, 0.02, 0.0), a_high + back + Vector3(0.0, 0.02, 0.0), Vector3.UP, ORE, ORE)
		return
	var shade := 0.86 + 0.28 * SimMath.hash2(salt, 3)
	var foot := Color(SLATE_FOOT.r * shade, SLATE_FOOT.g * shade, SLATE_FOOT.b * shade)
	_quad(a_low, b_low, b_high, a_high, normal, foot, SLATE_HEAD)
	var a_seam := Vector3(a.x, a.y, -a.z) + out
	var b_seam := Vector3(b.x, b.y, -b.z) + out
	_quad(a_seam, b_seam, b_seam + Vector3(0.0, SEAM, 0.0), a_seam + Vector3(0.0, SEAM, 0.0), normal, ORE, ORE)


# A quad a-b-c-d in Godot space, coloured `low` along a-b and `high` along c-d.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, low: Color, high: Color) -> void:
	_verts.append(a)
	_verts.append(b)
	_verts.append(c)
	_verts.append(a)
	_verts.append(c)
	_verts.append(d)
	for _k in 6:
		_normals.append(normal)
	_colors.append(low)
	_colors.append(low)
	_colors.append(high)
	_colors.append(low)
	_colors.append(high)
	_colors.append(high)


# A box standing on (x, z), turned to `yaw`, `size` across (right, up,
# forward), its foot `lift` metres above the floor there.
func _box(x: float, z: float, yaw: float, size: Vector3, lift: float, color: Color, offset: Vector2 = Vector2.ZERO) -> void:
	var fx := sin(yaw)
	var fz := cos(yaw)
	var rx := fz
	var rz := -fx
	var cx := x + rx * offset.x + fx * offset.y
	var cz := z + rz * offset.x + fz * offset.y
	var y := DesertTerrain.ground_height(cx, cz) + lift
	var right := Vector3(rx, 0.0, -rz) * size.x * 0.5
	var forward := Vector3(fx, 0.0, -fz) * size.z * 0.5
	var up := Vector3(0.0, size.y, 0.0)
	var c := Vector3(cx, y, -cz)
	var dark := color.darkened(0.25)
	_quad(c - right - forward, c + right - forward, c + right - forward + up, c - right - forward + up, -forward.normalized(), dark, color)
	_quad(c + right + forward, c - right + forward, c - right + forward + up, c + right + forward + up, forward.normalized(), dark, color)
	_quad(c - right + forward, c - right - forward, c - right - forward + up, c - right + forward + up, -right.normalized(), dark, color)
	_quad(c + right - forward, c + right + forward, c + right + forward + up, c + right - forward + up, right.normalized(), dark, color)
	_quad(c - right - forward + up, c + right - forward + up, c + right + forward + up, c - right + forward + up, Vector3.UP, color, color)


# A flat strip on the floor from one point to another, `width` across.
func _floor_strip(ax: float, az: float, bx: float, bz: float, width: float, color: Color, lift: float = 0.09) -> void:
	var dx := bx - ax
	var dz := bz - az
	var length := maxf(0.001, sqrt(dx * dx + dz * dz))
	var sx := -dz / length * width * 0.5
	var sz := dx / length * width * 0.5
	var ay := DesertTerrain.ground_height(ax, az) + lift
	var by := DesertTerrain.ground_height(bx, bz) + lift
	_quad(
		Vector3(ax - sx, ay, -(az - sz)), Vector3(ax + sx, ay, -(az + sz)),
		Vector3(bx + sx, by, -(bz + sz)), Vector3(bx - sx, by, -(bz - sz)),
		Vector3.UP, color, color,
	)


# What stands in the galleries and never changes: round pillars, the steel
# arches over the path, the escape-way arrows and the cart track.
func _build_dressing(job: Job) -> void:
	var size := CELL * float(SIDE)
	var frame := MinePlan.locate(job.x0 + size * 0.5, job.z0 + size * 0.5)
	if absf(frame.y) > 130.0:
		return
	var from := frame.x - 56.0
	var to := frame.x + 56.0
	for pillar in MinePlan.pillars_between(from, to):
		if pillar.z > MinePlan.HALL_PILLAR + 0.1 or not _inside(job, pillar.x, pillar.y):
			continue
		_round_pillar(pillar.x, pillar.y, pillar.z)

	var n := int(ceil(from / ARROW_EVERY))
	while float(n) * ARROW_EVERY <= to:
		var at := MinePlan.point(float(n) * ARROW_EVERY)
		if _inside(job, at.x, at.y):
			# A chevron pointing east along the path: the way out.
			var fx := sin(at.z)
			var fz := cos(at.z)
			for side: float in [-1.0, 1.0]:
				_floor_strip(
					at.x + fx * 1.3, at.y + fz * 1.3,
					at.x - fx * 0.5 + fz * side * 1.9, at.y - fz * 0.5 - fx * side * 1.9,
					0.55, ARROW,
				)
		n += 1

	n = int(ceil(from / ARCH_EVERY))
	while float(n) * ARCH_EVERY <= to:
		var u := float(n) * ARCH_EVERY + 8.0
		n += 1
		var at := MinePlan.point(u)
		if not _inside(job, at.x, at.y):
			continue
		var walls := _gallery_walls(at, u)
		if walls.x <= 0.0:
			continue
		_box(at.x, at.y, at.z, Vector3(0.5, 7.0, 0.5), 0.0, STEEL_YELLOW, Vector2(walls.y - 0.5, 0.0))
		_box(at.x, at.y, at.z, Vector3(0.5, 7.0, 0.5), 0.0, STEEL_YELLOW, Vector2(-walls.x + 0.5, 0.0))
		_box(at.x, at.y, at.z, Vector3(walls.x + walls.y, 0.5, 0.5), 6.9, STEEL_YELLOW, Vector2((walls.y - walls.x) * 0.5, 0.0))

	# Bad roof: black and yellow chevrons on the floor under the pit props.
	for patch in MinePlan.bad_roof_between(from, to):
		for stripe in int(patch.z) * 4 + 2:
			var u := patch.x - 5.0 + 1.75 * float(stripe)
			var mid := MinePlan.point(u, patch.y)
			if not _inside(job, mid.x, mid.y) or MinePlan.depth(mid.x, mid.y) < 1.5:
				continue
			var fx := sin(mid.z) * 0.9
			var fz := cos(mid.z) * 0.9
			var rx := cos(mid.z) * 2.6
			var rz := -sin(mid.z) * 2.6
			_floor_strip(mid.x - rx - fx, mid.y - rz - fz, mid.x + rx + fx, mid.y + rz + fz, 0.7, STEEL_YELLOW if stripe % 2 == 0 else Color(0.06, 0.06, 0.07), 0.07)

	# The cart track: two rails flush with the floor, on one side of the path.
	var step := 8.0
	n = int(floor(from / step))
	while float(n) * step < to:
		var u := float(n) * step
		n += 1
		var side := MinePlan.cart_side(u + step * 0.5)
		var a := MinePlan.point(u, side * CART_OFFSET)
		if not _inside(job, a.x, a.y) or u < 20.0:
			continue
		var b := MinePlan.point(u + step, side * CART_OFFSET)
		var rx := cos(a.z) * 0.45
		var rz := -sin(a.z) * 0.45
		_floor_strip(a.x + rx, a.y + rz, b.x + rx, b.y + rz, 0.16, RAIL_STEEL)
		_floor_strip(a.x - rx, a.y - rz, b.x - rx, b.y - rz, 0.16, RAIL_STEEL)
		for tie in 4:
			var t := (float(tie) + 0.5) / 4.0
			var tx := lerpf(a.x, b.x, t)
			var tz := lerpf(a.y, b.y, t)
			_floor_strip(tx + rx * 1.7, tz + rz * 1.7, tx - rx * 1.7, tz - rz * 1.7, 0.3, Color(0.24, 0.19, 0.15), 0.06)


static func _inside(job: Job, x: float, z: float) -> bool:
	var size := CELL * float(SIDE)
	return x >= job.x0 and x < job.x0 + size and z >= job.z0 and z < job.z0 + size


# How far the gallery's walls stand from the path at a point of it, as
# (north, south), when both are near enough to carry an arch; else ZERO.
static func _gallery_walls(at: Vector3, _u: float) -> Vector2:
	var rx := cos(at.z)
	var rz := -sin(at.z)
	var found := Vector2.ZERO
	for side in 2:
		var sign := -1.0 if side == 0 else 1.0
		var reach := 0.0
		var off := 9.0
		while off <= 16.0:
			if MinePlan.depth(at.x + rx * off * sign, at.y + rz * off * sign) < 0.0:
				reach = off
				break
			off += 0.5
		if reach <= 0.0:
			return Vector2.ZERO
		if side == 0:
			found.x = reach
		else:
			found.y = reach
	return found


# A round pillar of a hall: a drum of slate with a flat black top, an ore
# seam round its foot and along the crest of its near side.
func _round_pillar(x: float, z: float, radius: float) -> void:
	var sides := 10
	var ground := DesertTerrain.ground_height(x, z)
	var top := ground + TOP
	var centre := Vector3(x, top, -z)
	for k in sides:
		var a0 := TAU * float(k) / float(sides)
		var a1 := TAU * float(k + 1) / float(sides)
		var p0 := Vector3(x + sin(a0) * radius, ground, -(z + cos(a0) * radius))
		var p1 := Vector3(x + sin(a1) * radius, ground, -(z + cos(a1) * radius))
		var up := Vector3(0.0, TOP, 0.0)
		_top_verts.append(centre)
		_top_verts.append(p0 + up)
		_top_verts.append(p1 + up)
		var mid := (a0 + a1) * 0.5
		var normal := Vector3(sin(mid), 0.0, -cos(mid))
		if cos(mid) > 0.5:
			continue # looks north: never seen
		var shade := 0.86 + 0.28 * SimMath.hash2(k, int(x))
		var foot := Color(SLATE_FOOT.r * shade, SLATE_FOOT.g * shade, SLATE_FOOT.b * shade)
		var sink := Vector3(0.0, -FOOT, 0.0)
		_quad(p0 + sink, p1 + sink, p1 + up, p0 + up, normal, foot, SLATE_HEAD)
		var out := normal * 0.06
		_quad(p0 + out, p1 + out, p1 + out + Vector3(0.0, SEAM, 0.0), p0 + out + Vector3(0.0, SEAM, 0.0), normal, ORE, ORE)
