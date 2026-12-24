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
# stands on the ground under its own position.
static func pieces(open: bool) -> Array:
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
	]
	if open:
		for along: float in [8.0, 18.0, 28.0, 38.0]:
			list.append(["bollard", -HALF_LENGTH - along, GATE_HALF + 2.0])
			list.append(["bollard", -HALF_LENGTH - along, -GATE_HALF - 2.0])
	return list


# Its colliders, as (x, z, radius) in the yard's frame: the walls, the garage,
# the east door, and the gate when it is shut.
static func colliders(open: bool) -> Array[Vector3]:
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
			_nodes[id] = _build(centre, outpost["open"])
		elif not close and _nodes.has(id):
			for node: MeshInstance3D in _nodes[id]:
				node.queue_free()
			_nodes.erase(id)


func _build(centre: Vector2, open: bool) -> Array:
	var nodes: Array = []
	for piece: Array in pieces(open):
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
	# facing the yard.
	var garage_height := 6.2
	kit \
		.box(Vector3(GARAGE_HALF.x * 2.0, garage_height + FOOTING, GARAGE_HALF.y * 2.0), Vector3(0.0, (garage_height - FOOTING) * 0.5, 0.0), plaster) \
		.box(Vector3(GARAGE_HALF.x * 2.0 + 1.2, 0.5, GARAGE_HALF.y * 2.0 + 1.6), Vector3(0.0, garage_height + 0.2, -0.3), trim, Vector3(0.07, 0.0, 0.0)) \
		.cylinder(1.6, 1.6, 1.2, 8, Vector3(-8.0, garage_height + 1.0, 0.5), Palette.RUST_LIGHT) \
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

	return meshes
