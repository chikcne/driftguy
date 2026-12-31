class_name Outposts
extends Node3D

# The outpost buildings: a walled yard with a garage along its north wall and
# a gate in its west wall. Route says where they stand and which are open;
# this draws the ones near the player and gives the world their colliders.
#
# An open outpost (east of the round's start) has its gate leaves swung back,
# green lamps on its gate towers and beacon, and a lane of green bollards
# leading in. A closed one has a striped slab across the gate and red lamps.
# The east door, which a round starts in front of, is always shut.
#
# The yard is laid out in its own frame: x east and z north of its centre
# (Route.outpost_centre()). Rails owns the node, as it does the depots.

const DRAW_RANGE := 360.0 # outposts further than this are not drawn
const WALL_COLLIDER_RADIUS := 1.5
const WALL_COLLIDER_STEP := 2.6
const WALL_HEIGHT := 5.0
const LOW_WALL_HEIGHT := 1.7 # the south wall, kept low so it never hides the yard
const FOOTING := 4.0 # how far every piece reaches below its own ground
const LAMP_OPEN := Color(0.3, 1.0, 0.45)
const LAMP_CLOSED := Color(1.0, 0.2, 0.14)

const HALF_LENGTH := Route.OUTPOST_HALF_LENGTH
const HALF_WIDTH := Route.OUTPOST_HALF_WIDTH
const GATE_HALF := Route.OUTPOST_GATE_HALF_WIDTH
const GARAGE_CENTRE := Vector2(3.0, 10.4)
const GARAGE_HALF := Vector2(13.0, 4.6)

var _material: Material
var _meshes: Dictionary = {} # String -> ArrayMesh
var _nodes: Dictionary = {} # outpost id -> Array[MeshInstance3D]


# What an outpost is built of, as [mesh, x, z] in the yard's frame. Each piece
# stands on the ground under its own position. `on_street` is true when the
# outpost faces directly onto Urban's Ring Road boulevard (so long exit kerbs
# and bollards stay off the asphalt lanes).
static func pieces(open: bool, is_rail: bool = false, on_street: bool = false) -> Array:
	var side_z := (HALF_WIDTH + GATE_HALF) * 0.5
	var state := "open" if open else "closed"
	var list: Array = [
		["wall_north", -HALF_LENGTH * 0.5, HALF_WIDTH],
		["wall_north", HALF_LENGTH * 0.5, HALF_WIDTH],
		["wall_south", -HALF_LENGTH * 0.5, -HALF_WIDTH],
		["wall_south", HALF_LENGTH * 0.5, -HALF_WIDTH],
		["wall_side", -HALF_LENGTH, side_z],
		["wall_side", -HALF_LENGTH, -side_z],
		["wall_side", HALF_LENGTH, side_z],
		["wall_side", HALF_LENGTH, -side_z],
		["tower_" + state, -HALF_LENGTH, GATE_HALF + 1.0],
		["tower_" + state, -HALF_LENGTH, -GATE_HALF - 1.0],
		["door_shut", HALF_LENGTH, 0.0],
		["gate_" + state, -HALF_LENGTH, 0.0],
		["garage", GARAGE_CENTRE.x, GARAGE_CENTRE.y],
		["beacon_" + state, -HALF_LENGTH - 5.0, HALF_WIDTH - 1.0],
		# Yard interior dressing + symmetrical east-wall floodlights.
		["yard_supplies", -12.5, -11.5],
		["fuel_island", 11.5, -11.2],
		["yard_lamp", HALF_LENGTH + 2.2, HALF_WIDTH - 1.4],
		["yard_lamp", HALF_LENGTH + 2.2, -HALF_WIDTH + 1.4],
	]
	if on_street:
		# Sidewalk-flush supply stack on the north flank; the Ring Road begins
		# right outside the 5 m sidewalk so no kerbs or bollards jut into traffic.
		list.append(["yard_supplies", HALF_LENGTH + 2.6, HALF_WIDTH - 3.2])
	else:
		# Symmetrical east departure apron anchored flush to the east wall on both sides.
		list.append(["yard_supplies", HALF_LENGTH + 5.2, HALF_WIDTH - 1.2])
		list.append(["apron_kerb", HALF_LENGTH + 5.2, 10.2])
		list.append(["apron_kerb", HALF_LENGTH + 5.2, -10.2])
		list.append(["exit_bollard", HALF_LENGTH + 13.5, 10.2])
		list.append(["exit_bollard", HALF_LENGTH + 13.5, -10.2])
		list.append(["exit_bollard", HALF_LENGTH + 21.5, 10.2])
		list.append(["exit_bollard", HALF_LENGTH + 21.5, -10.2])
	if is_rail:
		# Trackside freight loading platform & railway signal standing cleanly
		# along the north edge of the track reserve.
		list.append(["rail_dock", -2.0, -23.6])
		list.append(["yard_lamp", -12.5, -22.2])
		list.append(["yard_lamp", 8.5, -22.2])
		if not on_street:
			list.append(["rail_signal", 32.0, -24.8])
			list.append(["yard_supplies", HALF_LENGTH + 5.2, -HALF_WIDTH + 1.2])
	if open:
		for along: float in [8.0, 18.0, 28.0, 38.0]:
			list.append(["bollard", -HALF_LENGTH - along, GATE_HALF + 2.0])
			list.append(["bollard", -HALF_LENGTH - along, -GATE_HALF - 2.0])
	return list


# Its colliders, as (x, z, radius) in the yard's frame: the walls, the garage,
# the east door, the gate when it is shut, and trackside rail docks.
static func colliders(open: bool, is_rail: bool = false, on_street: bool = false) -> Array[Vector3]:
	var list: Array[Vector3] = []
	_wall_colliders(list, Vector2(-HALF_LENGTH, HALF_WIDTH), Vector2(HALF_LENGTH, HALF_WIDTH))
	_wall_colliders(list, Vector2(-HALF_LENGTH, -HALF_WIDTH), Vector2(HALF_LENGTH, -HALF_WIDTH))
	_wall_colliders(list, Vector2(HALF_LENGTH, -HALF_WIDTH), Vector2(HALF_LENGTH, HALF_WIDTH))
	if open:
		_wall_colliders(list, Vector2(-HALF_LENGTH, GATE_HALF + 1.0), Vector2(-HALF_LENGTH, HALF_WIDTH))
		_wall_colliders(list, Vector2(-HALF_LENGTH, -HALF_WIDTH), Vector2(-HALF_LENGTH, -GATE_HALF - 1.0))
	else:
		_wall_colliders(list, Vector2(-HALF_LENGTH, -HALF_WIDTH), Vector2(-HALF_LENGTH, HALF_WIDTH))
	for step in 4:
		list.append(Vector3(GARAGE_CENTRE.x - GARAGE_HALF.x + 4.4 + float(step) * 5.8, GARAGE_CENTRE.y, GARAGE_HALF.y))
	# Exterior east apron corner supplies.
	if on_street:
		list.append(Vector3(HALF_LENGTH + 2.6, HALF_WIDTH - 3.2, 2.0))
	else:
		list.append(Vector3(HALF_LENGTH + 5.2, HALF_WIDTH - 1.2, 2.1))
	if is_rail:
		for step in 5:
			list.append(Vector3(-11.0 + float(step) * 4.5, -23.6, 2.1))
		if not on_street:
			list.append(Vector3(32.0, -24.8, 0.7))
			list.append(Vector3(HALF_LENGTH + 5.2, -HALF_WIDTH + 1.2, 2.1))
	return list


static func _wall_colliders(list: Array[Vector3], from: Vector2, to: Vector2) -> void:
	var count := maxi(1, int(ceil(from.distance_to(to) / WALL_COLLIDER_STEP)))
	for i in count + 1:
		var at := from.lerp(to, float(i) / float(count))
		list.append(Vector3(at.x, at.y, WALL_COLLIDER_RADIUS))


func setup(shared_material: Material) -> void:
	_material = shared_material
	_meshes = _build_meshes()


func reset() -> void:
	for nodes: Array in _nodes.values():
		for node: MeshInstance3D in nodes:
			node.queue_free()
	_nodes.clear()


# Keeps the outposts around the focus built.
func update_around(x: float, z: float) -> void:
	for outpost in Route.outposts():
		var id: String = outpost["id"]
		var centre := Route.outpost_centre(outpost)
		var close := absf(centre.x - x) < DRAW_RANGE and absf(centre.y - z) < DRAW_RANGE
		if close and not _nodes.has(id):
			_nodes[id] = _build(centre, outpost["open"], outpost["kind"] == Route.KIND_RAIL, int(outpost["border"]) == UrbanPlan.BIOME)
		elif not close and _nodes.has(id):
			for node: MeshInstance3D in _nodes[id]:
				node.queue_free()
			_nodes.erase(id)


func _build(centre: Vector2, open: bool, is_rail: bool = false, on_street: bool = false) -> Array:
	var nodes: Array = []
	for piece: Array in pieces(open, is_rail, on_street):
		var x := centre.x + float(piece[1])
		var z := centre.y + float(piece[2])
		var node := MeshInstance3D.new()
		node.mesh = _meshes[piece[0]]
		node.material_override = _material
		node.transform = SimMath.sim_transform(x, DesertTerrain.ground_height(x, z), z)
		add_child(node)
		nodes.append(node)
	return nodes


static func _lit(color: Color) -> Color:
	return Color(color.r, color.g, color.b, 0.1)


static func _build_meshes() -> Dictionary:
	var kit := ModelKit.new()
	var meshes := {}
	var plaster := Palette.RAIDER_BONE
	var plaster_dark := Palette.CONCRETE_DARK
	var trim := Palette.TEAL
	var trim_dark := Palette.TEAL_DARK
	var wall_mid := (WALL_HEIGHT - FOOTING) * 0.5
	var wall_tall := WALL_HEIGHT + FOOTING

	# North wall, half the yard long: plaster with a teal cap and buttresses.
	kit \
		.box(Vector3(HALF_LENGTH, wall_tall, 1.2), Vector3(0.0, wall_mid, 0.0), plaster) \
		.box(Vector3(HALF_LENGTH + 0.2, 0.5, 1.5), Vector3(0.0, WALL_HEIGHT + 0.1, 0.0), trim) \
		.box(Vector3(1.4, wall_tall, 1.8), Vector3(-HALF_LENGTH * 0.5 + 0.7, wall_mid, 0.0), plaster_dark) \
		.box(Vector3(1.4, wall_tall, 1.8), Vector3(HALF_LENGTH * 0.5 - 0.7, wall_mid, 0.0), plaster_dark)
	meshes["wall_north"] = kit.build()

	# South wall: a low parapet.
	var low_mid := (LOW_WALL_HEIGHT - FOOTING) * 0.5
	kit \
		.box(Vector3(HALF_LENGTH, LOW_WALL_HEIGHT + FOOTING, 1.0), Vector3(0.0, low_mid, 0.0), plaster_dark) \
		.box(Vector3(HALF_LENGTH + 0.2, 0.3, 1.3), Vector3(0.0, LOW_WALL_HEIGHT, 0.0), trim_dark) \
		.box(Vector3(0.5, 1.2, 0.5), Vector3(-HALF_LENGTH * 0.5 + 0.4, LOW_WALL_HEIGHT + 0.5, 0.0), Palette.METAL_DARK) \
		.box(Vector3(0.5, 1.2, 0.5), Vector3(HALF_LENGTH * 0.5 - 0.4, LOW_WALL_HEIGHT + 0.5, 0.0), Palette.METAL_DARK)
	meshes["wall_south"] = kit.build()

	# West and east walls either side of a doorway, running north-south.
	var side_length := HALF_WIDTH - GATE_HALF
	kit \
		.box(Vector3(1.2, wall_tall - 1.2, side_length), Vector3(0.0, wall_mid - 0.6, 0.0), plaster) \
		.box(Vector3(1.5, 0.4, side_length + 0.2), Vector3(0.0, WALL_HEIGHT - 1.1, 0.0), trim)
	meshes["wall_side"] = kit.build()

	# Gate towers, with the lamp that says whether the outpost takes cars in.
	for state: String in ["open", "closed"]:
		var lamp := _lit(LAMP_OPEN if state == "open" else LAMP_CLOSED)
		kit \
			.box(Vector3(2.6, 7.4 + FOOTING, 2.6), Vector3(0.0, (7.4 - FOOTING) * 0.5, 0.0), plaster_dark) \
			.box(Vector3(3.0, 0.5, 3.0), Vector3(0.0, 7.5, 0.0), trim) \
			.box(Vector3(2.0, 1.3, 2.0), Vector3(0.0, 8.4, 0.0), Palette.METAL_DARK) \
			.box(Vector3(2.2, 0.9, 2.2), Vector3(0.0, 8.5, 0.0), lamp) \
			.box(Vector3(2.8, 0.3, 2.8), Vector3(0.0, 9.2, 0.0), trim_dark) \
			.box(Vector3(0.5, 4.2, 2.7), Vector3(-1.2, 3.6, 0.0), lamp)
		meshes["tower_" + state] = kit.build()

		# Beacon: a mast outside the gate, seen from well down the path.
		kit \
			.cylinder(1.6, 2.0, 1.0 + FOOTING, 6, Vector3(0.0, (1.0 - FOOTING) * 0.5, 0.0), plaster_dark) \
			.cylinder(0.3, 0.5, 13.0, 6, Vector3(0.0, 7.0, 0.0), Palette.METAL_DARK) \
			.box(Vector3(3.2, 0.3, 0.3), Vector3(0.0, 11.5, 0.0), Palette.METAL) \
			.blob(1.1, Vector3(0.0, 14.0, 0.0), lamp, Vector3.ONE, 0.05) \
			.box(Vector3(0.8, 0.8, 0.8), Vector3(-1.5, 11.0, 0.0), lamp) \
			.box(Vector3(0.8, 0.8, 0.8), Vector3(1.5, 11.0, 0.0), lamp)
		meshes["beacon_" + state] = kit.build()

	# The gate, open: the two leaves swung out along the approach, and a lit sill.
	kit \
		.box(Vector3(GATE_HALF, 4.2, 0.4), Vector3(-GATE_HALF * 0.5, 2.1, GATE_HALF - 0.1), trim_dark, Vector3(0.0, 0.12, 0.0)) \
		.box(Vector3(GATE_HALF, 4.2, 0.4), Vector3(-GATE_HALF * 0.5, 2.1, -GATE_HALF + 0.1), trim_dark, Vector3(0.0, -0.12, 0.0)) \
		.box(Vector3(1.6, 0.5, GATE_HALF * 2.0 + 2.0), Vector3(0.0, 6.4, 0.0), trim) \
		.box(Vector3(0.9, 0.36, GATE_HALF * 2.0 - 1.0), Vector3(0.0, 5.9, 0.0), _lit(LAMP_OPEN))
	meshes["gate_open"] = kit.build()

	# The gate, shut: a slab in hazard stripes with a red bar across it.
	var slab_width := GATE_HALF * 2.0
	kit \
		.box(Vector3(0.9, 5.4 + FOOTING, slab_width), Vector3(0.0, (5.4 - FOOTING) * 0.5, 0.0), Palette.RAIDER_BLACK) \
		.box(Vector3(1.6, 0.5, slab_width + 2.0), Vector3(0.0, 6.4, 0.0), trim) \
		.box(Vector3(1.1, 0.5, slab_width - 0.6), Vector3(0.0, 3.3, 0.0), _lit(LAMP_CLOSED))
	for stripe in 5:
		kit.box(Vector3(1.0, 4.6, 0.9), Vector3(0.0, 2.6, -slab_width * 0.5 + 1.1 + float(stripe) * 2.2), Palette.RAIDER_YELLOW, Vector3(0.5, 0.0, 0.0))
	meshes["gate_closed"] = kit.build()

	# The east door: always shut, plainer than the gate.
	kit \
		.box(Vector3(0.8, WALL_HEIGHT - 1.2 + FOOTING, slab_width), Vector3(0.0, (WALL_HEIGHT - 1.2 - FOOTING) * 0.5, 0.0), Palette.METAL_DARK) \
		.box(Vector3(0.9, 0.4, slab_width), Vector3(0.0, 1.3, 0.0), Palette.RUST) \
		.box(Vector3(0.9, 0.4, slab_width), Vector3(0.0, 2.7, 0.0), Palette.RUST) \
		.box(Vector3(1.5, 0.4, slab_width + 0.2), Vector3(0.0, WALL_HEIGHT - 1.1, 0.0), trim)
	meshes["door_shut"] = kit.build()

	# The garage: a roofed block against the north wall with three dark bays
	# facing the yard, projecting service canopy, and rooftop HVAC/comms.
	var garage_height := 6.2
	kit \
		.box(Vector3(GARAGE_HALF.x * 2.0, garage_height + FOOTING, GARAGE_HALF.y * 2.0), Vector3(0.0, (garage_height - FOOTING) * 0.5, 0.0), plaster) \
		.box(Vector3(GARAGE_HALF.x * 2.0 + 1.2, 0.5, GARAGE_HALF.y * 2.0 + 1.6), Vector3(0.0, garage_height + 0.2, -0.3), trim, Vector3(0.07, 0.0, 0.0)) \
		.box(Vector3(GARAGE_HALF.x * 2.0 + 0.6, 0.28, 2.3), Vector3(0.0, 4.75, -GARAGE_HALF.y - 1.15), trim_dark, Vector3(0.14, 0.0, 0.0)) \
		.cylinder(1.6, 1.6, 1.2, 8, Vector3(-8.0, garage_height + 1.0, 0.5), Palette.RUST_LIGHT) \
		.box(Vector3(3.4, 1.1, 2.2), Vector3(1.5, garage_height + 0.85, 0.4), plaster_dark) \
		.cylinder(0.5, 0.7, 3.0, 6, Vector3(9.0, garage_height + 1.6, 1.0), Palette.METAL_DARK) \
		.box(Vector3(GARAGE_HALF.x * 2.0 + 0.1, 0.7, 0.3), Vector3(0.0, 4.9, -GARAGE_HALF.y - 0.05), Palette.RAIDER_YELLOW)
	for bay in 3:
		kit.box(Vector3(6.4, 4.2, 0.3), Vector3(-8.2 + float(bay) * 8.2, 2.1, -GARAGE_HALF.y - 0.05), Palette.RAIDER_BLACK)
	meshes["garage"] = kit.build()

	# Bollard: a short post with a green lamp, in a lane leading to an open gate.
	kit \
		.cylinder(0.5, 0.7, 1.2 + FOOTING * 0.5, 6, Vector3(0.0, (1.2 - FOOTING * 0.5) * 0.5, 0.0), Palette.METAL_DARK) \
		.box(Vector3(0.7, 0.5, 0.7), Vector3(0.0, 1.45, 0.0), _lit(LAMP_OPEN))
	meshes["bollard"] = kit.build()

	# Exit guide bollard: concrete post with amber reflective band framing the east apron.
	kit \
		.cylinder(0.46, 0.54, 1.15 + FOOTING * 0.4, 8, Vector3(0.0, (1.15 - FOOTING * 0.4) * 0.5, 0.0), plaster) \
		.cylinder(0.52, 0.52, 0.24, 8, Vector3(0.0, 0.86, 0.0), Palette.RAIDER_YELLOW)
	meshes["exit_bollard"] = kit.build()

	# Low concrete departure apron guide kerb (8 m long along X, striped safety cap).
	kit \
		.box(Vector3(8.0, 0.65 + FOOTING * 0.4, 0.85), Vector3(0.0, (0.65 - FOOTING * 0.4) * 0.5, 0.0), plaster_dark) \
		.box(Vector3(8.1, 0.18, 0.96), Vector3(0.0, 0.68, 0.0), plaster)
	for s in 4:
		kit.box(Vector3(0.9, 0.22, 1.0), Vector3(-3.0 + float(s) * 2.0, 0.69, 0.0), Palette.RAIDER_YELLOW if s % 2 == 0 else Palette.RAIDER_BLACK)
	meshes["apron_kerb"] = kit.build()

	# Tall yard floodlight mast illuminating the departure apron and rail siding.
	kit \
		.box(Vector3(1.1, 0.8 + FOOTING * 0.4, 1.1), Vector3(0.0, (0.8 - FOOTING * 0.4) * 0.5, 0.0), plaster_dark) \
		.cylinder(0.18, 0.30, 8.2, 6, Vector3(0.0, 4.3, 0.0), Palette.METAL_DARK) \
		.box(Vector3(1.8, 0.16, 0.16), Vector3(0.6, 8.3, 0.0), Palette.METAL) \
		.box(Vector3(0.9, 0.45, 1.5), Vector3(1.2, 8.45, 0.0), Palette.METAL_DARK) \
		.box(Vector3(0.7, 0.16, 1.3), Vector3(1.2, 8.18, 0.0), _lit(Color(1.0, 0.82, 0.48)))
	meshes["yard_lamp"] = kit.build()

	# Compact workshop supply cluster: pallet crates, oil drums, and spare tyres.
	var crate_col := Color(0.58, 0.44, 0.28)
	var drum_col := Color(0.62, 0.26, 0.20)
	kit \
		.box(Vector3(3.6, 0.22 + FOOTING * 0.3, 2.6), Vector3(0.0, (0.22 - FOOTING * 0.3) * 0.5, 0.0), plaster_dark) \
		.box(Vector3(1.5, 1.35, 1.4), Vector3(-0.85, 0.88, 0.25), crate_col) \
		.box(Vector3(1.56, 0.18, 1.46), Vector3(-0.85, 0.90, 0.25), crate_col.darkened(0.28)) \
		.box(Vector3(1.15, 0.95, 1.1), Vector3(-0.65, 2.0, 0.15), crate_col.lightened(0.08), Vector3(0.0, 0.18, 0.0)) \
		.cylinder(0.68, 0.68, 1.15, 8, Vector3(0.95, 0.78, 0.45), drum_col) \
		.cylinder(0.68, 0.68, 1.15, 8, Vector3(0.85, 0.78, -0.45), trim) \
		.cylinder(0.95, 0.95, 0.36, 10, Vector3(-0.5, 0.38, -0.85), Palette.RAIDER_BLACK)
	meshes["yard_supplies"] = kit.build()

	# Compact fuel tank & pump island tucked inside the outpost yard.
	kit \
		.box(Vector3(4.2, 0.28 + FOOTING * 0.3, 2.2), Vector3(0.0, (0.28 - FOOTING * 0.3) * 0.5, 0.0), plaster_dark) \
		.cylinder(1.55, 1.55, 3.2, 10, Vector3(-0.3, 1.35, 0.0), Palette.RUST_LIGHT, Vector3(0.0, 0.0, PI * 0.5)) \
		.box(Vector3(0.75, 1.55, 0.65), Vector3(1.55, 1.05, 0.0), trim) \
		.box(Vector3(0.62, 0.42, 0.7), Vector3(1.55, 1.45, 0.0), Palette.RAIDER_YELLOW)
	meshes["fuel_island"] = kit.build()

	# Trackside freight loading dock for rail outposts (22 m along X, yellow safety lip,
	# corrugated canopy shelter, and cargo pallets).
	kit \
		.box(Vector3(22.0, 1.15 + FOOTING * 0.5, 4.2), Vector3(0.0, (1.15 - FOOTING * 0.5) * 0.5, 0.0), plaster_dark) \
		.box(Vector3(22.2, 0.22, 4.4), Vector3(0.0, 1.22, 0.0), plaster) \
		.box(Vector3(22.2, 0.26, 0.5), Vector3(0.0, 1.24, -1.96), Palette.RAIDER_YELLOW) \
		.box(Vector3(10.5, 0.28, 3.4), Vector3(-2.5, 4.35, 0.1), trim, Vector3(0.08, 0.0, 0.0)) \
		.box(Vector3(0.32, 3.2, 0.32), Vector3(-7.0, 2.75, 1.2), Palette.METAL_DARK) \
		.box(Vector3(0.32, 3.2, 0.32), Vector3(2.0, 2.75, 1.2), Palette.METAL_DARK) \
		.box(Vector3(0.32, 3.0, 0.32), Vector3(-7.0, 2.65, -1.0), Palette.METAL_DARK) \
		.box(Vector3(0.32, 3.0, 0.32), Vector3(2.0, 2.65, -1.0), Palette.METAL_DARK) \
		.box(Vector3(2.4, 1.45, 1.8), Vector3(6.2, 2.02, 0.2), crate_col) \
		.box(Vector3(1.8, 1.1, 1.5), Vector3(8.5, 1.85, -0.2), crate_col.darkened(0.15)) \
		.cylinder(0.7, 0.7, 1.15, 8, Vector3(-4.5, 1.88, 0.4), drum_col) \
		.cylinder(0.7, 0.7, 1.15, 8, Vector3(-3.5, 1.88, 0.5), trim_dark)
	meshes["rail_dock"] = kit.build()

	# Trackside railway signal mast with twin amber/red lamps.
	kit \
		.box(Vector3(1.0, 0.7 + FOOTING * 0.4, 1.0), Vector3(0.0, (0.7 - FOOTING * 0.4) * 0.5, 0.0), plaster_dark) \
		.cylinder(0.22, 0.32, 6.8, 6, Vector3(0.0, 3.6, 0.0), Palette.METAL_DARK) \
		.box(Vector3(0.65, 1.75, 0.55), Vector3(0.0, 6.2, -0.35), Palette.RAIDER_BLACK) \
		.box(Vector3(0.36, 0.36, 0.14), Vector3(0.0, 6.6, -0.66), _lit(Color(1.0, 0.72, 0.18))) \
		.box(Vector3(0.36, 0.36, 0.14), Vector3(0.0, 5.8, -0.66), _lit(LAMP_OPEN)) \
		.box(Vector3(2.4, 0.24, 0.14), Vector3(1.2, 5.2, 0.0), Palette.RAIDER_YELLOW)
	meshes["rail_signal"] = kit.build()

	return meshes
