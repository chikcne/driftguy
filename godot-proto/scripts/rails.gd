class_name Rails
extends Node3D

# Railway network: endless east-west lines that meander across the desert, and
# the train depots that sit on them. The layout is a pure function of position
# (the static half of this file), so the world generator, the train and the
# renderer all agree on it without sharing state. The node half draws the
# track and the depot buildings near the player.
#
# A depot is only ever found by following a line: nothing on the HUD points at
# one. Lines are LINE_SPACING apart and each carries one depot per DEPOT_PERIOD
# of its length.

const LINE_SPACING := 560.0
# Line 0 passes this far north of the spawn point, close enough to be seen
# from the start.
const LINE_ORIGIN_Z := 46.0
const WAVE_A1 := 60.0
const WAVE_L1 := 240.0
const WAVE_A2 := 22.0
const WAVE_L2 := 97.0

const HALF_GAUGE := 1.0
const RAIL_TOP := 0.34 # rail head above the ground
# Scenery with a collider keeps this far (plus its own footprint) off the
# centreline, which leaves the train and a car beside it room to pass.
const TRACK_CLEARANCE := 5.0
const TRACK_DECOR_CLEARANCE := 2.8

const DEPOT_PERIOD := 1400.0
const DEPOT_SPAWN_CLEAR := 380.0 # no depot this close to the spawn point
const DEPOT_CLEAR_RADIUS := 36.0

# Depot layout in the depot's own frame: n metres to the right of the track
# (lines run east, so negative n is north, the far side from the camera), t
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
const HOARD_T_MIN := -10.0
const HOARD_T_MAX := 10.0
const HOARD_T_STEP := 2.5
const HOARD_REPAIR := Vector2(-7.0, 14.0)

const SECTION := 48.0
const SECTION_RADIUS := 5
const SAMPLE_STEP := 2.0
const SLEEPER_SPACING := 1.5
const BALLAST_HALF := 2.3
const SLEEPER_HALF := 1.7
const DRAW_RANGE := 330.0 # lines and depots further than this are not drawn

static var _line_cache: Dictionary = {} # int -> Vector3(base z, phase 1, phase 2)

var _material: StandardMaterial3D
var _sections: Dictionary = {} # Vector2i(line, section) -> MeshInstance3D
var _depots: Dictionary = {} # Vector2i(line, bucket) -> Array[MeshInstance3D]
var _depot_meshes: Dictionary = {} # String -> ArrayMesh
var _fresh := true
var _pending := false # sections still waiting for their turn to be built
var _last_section := Vector2i(999999, 999999)
var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


static func _line(k: int) -> Vector3:
	var cached: Variant = _line_cache.get(k)
	if cached != null:
		return cached
	var p1 := SimMath.hash2(k, 911) * TAU
	var p2 := SimMath.hash2(k, 1777) * TAU
	var line := Vector3(float(k) * LINE_SPACING + LINE_ORIGIN_Z - WAVE_A1 * sin(p1) - WAVE_A2 * sin(p2), p1, p2)
	_line_cache[k] = line
	return line


static func line_z(k: int, x: float) -> float:
	var line := _line(k)
	return line.x + WAVE_A1 * sin(x / WAVE_L1 + line.y) + WAVE_A2 * sin(x / WAVE_L2 + line.z)


# dz/dx of the line.
static func line_slope(k: int, x: float) -> float:
	var line := _line(k)
	return (WAVE_A1 / WAVE_L1) * cos(x / WAVE_L1 + line.y) + (WAVE_A2 / WAVE_L2) * cos(x / WAVE_L2 + line.z)


# Heading (sin = +x, cos = +z) of travel along the line; dir is +1 toward +x.
static func line_heading(k: int, x: float, dir: float) -> float:
	return atan2(dir, dir * line_slope(k, x))


# The x reached by travelling `dist` metres of track from x (negative = toward -x).
static func advance(k: int, x: float, dist: float) -> float:
	var left := absf(dist)
	var sgn := 1.0 if dist >= 0.0 else -1.0
	while left > 0.0:
		var step := minf(left, 4.0)
		var s := line_slope(k, x)
		x += sgn * step / sqrt(1.0 + s * s)
		left -= step
	return x


static func nearest_line(x: float, z: float) -> int:
	var k0 := int(round((z - LINE_ORIGIN_Z) / LINE_SPACING))
	var best := k0
	var best_d := INF
	for k in range(k0 - 1, k0 + 2):
		var d := absf(z - line_z(k, x))
		if d < best_d:
			best_d = d
			best = k
	return best


# Distance from a point to the nearest line's centreline.
static func track_distance(x: float, z: float) -> float:
	var k := nearest_line(x, z)
	var s := line_slope(k, x)
	return absf(z - line_z(k, x)) / sqrt(1.0 + s * s)


static func near_track(x: float, z: float, pad: float) -> bool:
	# The slope never exceeds about 0.5, so the perpendicular distance is at
	# least 0.89 of the distance in z: most points are rejected on that alone.
	var k0 := int(round((z - LINE_ORIGIN_Z) / LINE_SPACING))
	for k in range(k0 - 1, k0 + 2):
		var dz := absf(z - line_z(k, x))
		if dz * 0.88 >= pad:
			continue
		var s := line_slope(k, x)
		if dz / sqrt(1.0 + s * s) < pad:
			return true
	return false


# Depot of line k in bucket b as (x, z, heading), or null if that stretch has none.
static func depot_at(k: int, b: int) -> Variant:
	var x := (float(b) + 0.2 + 0.6 * SimMath.hash2(k * 131 + 17, b)) * DEPOT_PERIOD
	var z := line_z(k, x)
	if x * x + z * z < DEPOT_SPAWN_CLEAR * DEPOT_SPAWN_CLEAR:
		return null
	return Vector3(x, z, line_heading(k, x, 1.0))


# The depot whose grounds reach within `pad` of the point, or null.
static func depot_near(x: float, z: float, pad: float) -> Variant:
	var k := nearest_line(x, z)
	var depot: Variant = depot_at(k, int(floor(x / DEPOT_PERIOD)))
	if depot == null:
		return null
	var d: Vector3 = depot
	var reach := DEPOT_CLEAR_RADIUS + pad
	if (d.x - x) * (d.x - x) + (d.y - z) * (d.y - z) >= reach * reach:
		return null
	return depot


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


func reset() -> void:
	for node: MeshInstance3D in _sections.values():
		node.queue_free()
	_sections.clear()
	for nodes: Array in _depots.values():
		for node: MeshInstance3D in nodes:
			node.queue_free()
	_depots.clear()
	_fresh = true
	_last_section = Vector2i(999999, 999999)


# Keeps the track sections and depots around the focus built. After the first
# call of a run it builds at most one section per frame.
func update_around(x: float, z: float) -> void:
	var here := Vector2i(int(floor(x / SECTION)), int(floor(z / SECTION)))
	if here == _last_section and not _fresh and not _pending:
		return
	_last_section = here
	var centre := int(floor(x / SECTION))
	var k0 := nearest_line(x, z)
	var wanted: Dictionary = {}
	var wanted_depots: Dictionary = {}
	var built := false
	_pending = false
	for k in range(k0 - 1, k0 + 2):
		if absf(line_z(k, x) - z) > DRAW_RANGE:
			continue
		for i in range(centre - SECTION_RADIUS, centre + SECTION_RADIUS + 1):
			var key := Vector2i(k, i)
			wanted[key] = true
			if _sections.has(key):
				continue
			if built and not _fresh:
				_pending = true
				continue
			var node := _build_section(k, i)
			add_child(node)
			_sections[key] = node
			built = true
		for b in [int(floor((x - DRAW_RANGE) / DEPOT_PERIOD)), int(floor((x + DRAW_RANGE) / DEPOT_PERIOD))]:
			var depot: Variant = depot_at(k, b)
			if depot == null or absf((depot as Vector3).x - x) > DRAW_RANGE:
				continue
			var dkey := Vector2i(k, b)
			wanted_depots[dkey] = true
			if not _depots.has(dkey):
				_depots[dkey] = _build_depot(depot)
	_fresh = false

	for key: Vector2i in _sections.keys():
		if not wanted.has(key):
			(_sections[key] as MeshInstance3D).queue_free()
			_sections.erase(key)
	for dkey: Vector2i in _depots.keys():
		if not wanted_depots.has(dkey):
			for node: MeshInstance3D in _depots[dkey]:
				node.queue_free()
			_depots.erase(dkey)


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

	var x0 := float(index) * SECTION
	var steps := int(round(SECTION / SAMPLE_STEP))
	# Cross-sections: centre and unit right-hand normal at each sample.
	var cx := PackedFloat64Array()
	var cz := PackedFloat64Array()
	var nx := PackedFloat64Array()
	var nz := PackedFloat64Array()
	for i in steps + 1:
		var x := x0 + float(i) * SAMPLE_STEP
		var s := line_slope(k, x)
		var inv := 1.0 / sqrt(1.0 + s * s)
		cx.append(x)
		cz.append(line_z(k, x))
		nx.append(s * inv)
		nz.append(-inv)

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
	var count := int(floor(SECTION / SLEEPER_SPACING))
	for i in count:
		var x := x0 + (float(i) + 0.5) * SLEEPER_SPACING
		var z := line_z(k, x)
		var s := line_slope(k, x)
		var inv := 1.0 / sqrt(1.0 + s * s)
		var tx := inv * 0.3
		var tz := s * inv * 0.3
		var sx := s * inv * SLEEPER_HALF
		var sz := -inv * SLEEPER_HALF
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
