class_name ChunkLayout
extends RefCounted

# One 64 m chunk of ground being laid out. World hands this to the chunk's
# Biome (Biome.lay_out_chunk and Biome.place_feature), which sets things down
# through it and may change the scatter the chunk then gets.
#
# Everything must come out the same each time the chunk streams in: take
# randomness from `rng` or from SimMath.hash2() of a position, never randf().

var world: World
var chunk: World.ChunkData
var zone: Biome # what the chunk is laid out as: the biome, or the stretch it opens on
var biome_index := 0 # the biome that zone belongs to, as an index into Route.BIOME_ORDER
var rng: SimMath.SeededRng

# The chunk's square: x0 <= x < x0 + size, z0 <= z < z0 + size.
var x0 := 0.0
var z0 := 0.0
var size := 0.0

# Where its middle is.
var along := 0.0 # distance along the path of the nearest point of it (Route.path_locate)
var across := 0.0 # metres to the right of the path (south is positive)
var into := 0.0 # metres of path into the biome
var height := 0.0 # ground height

# The scatter the world gives the chunk after lay_out_chunk(), copied from
# the biome's own. Change them here to vary the ground by place.
var scatter: Array
var scatter_min := 0
var scatter_max := 0
var pebbles := 0
var shrubs := 0
var brush := 0
var ruins_chance := 0.0
var gate_chance := 0.0


# Defer live side effects until a prepared chunk comes into range. If
# another chunk changed an assumption since preparation, rebuild it.
func on_activation(action: Callable, still_valid: Callable) -> void:
	if world._preparing:
		world._preparing.actions.append(action)
		world._preparing.conditions.append(still_valid)
	else:
		action.call()


func mid() -> Vector2:
	return Vector2(x0 + size * 0.5, z0 + size * 0.5)


func inside(x: float, z: float) -> bool:
	return x >= x0 and x < x0 + size and z >= z0 and z < z0 + size


# True when something `radius` across could stand at a point: clear of the
# path, the railway, depots, outposts, solid ground, reserved ground and
# everything already set down in this chunk.
func fits(x: float, z: float, radius: float) -> bool:
	return world._fits(chunk, x, z, radius)


# Sets a prop down if it fits, with the collider, roots or loose body the
# prop has, at a size picked from the prop's range (or `scale` when given).
func place(prop: String, x: float, z: float, yaw: float, scale: float = 0.0) -> bool:
	if not inside(x, z):
		return false
	if scale > 0.0:
		if not world._fits(chunk, x, z, world._prop_footprint(world._dressed(zone, prop), scale)):
			return false
		return world._place(chunk, prop, x, z, yaw, rng, false, 1.0, 0.0, [], scale)
	return world._place(chunk, prop, x, z, yaw, rng)


# Sets a prop down without asking whether it fits: for set pieces that belong
# on the path or against something else.
func set_down(prop: String, x: float, z: float, yaw: float, scale: float = 1.0) -> void:
	if inside(x, z):
		world._place(chunk, prop, x, z, yaw, rng, false, 1.0, 0.0, [], scale)


# Draws a prop's mesh with no collider and nothing to knock over. `at` is a
# Godot transform: SimMath.sim_transform() makes one from sim coordinates.
func add_mesh(prop: String, at: Transform3D) -> void:
	world._add_instance(chunk, world._dressed(zone, prop), at)


# A round collider of the chunk's own. `hard` ones crash a car that hits them
# fast. Raiders steer round every one; keep the count within any 35 m under
# World.AVOID_MAX_OBS.
func add_collider(x: float, z: float, radius: float, hard: bool = true, makes_gates: bool = false) -> void:
	if inside(x, z):
		var owner := chunk.prop_count
		chunk.prop_count += 1
		chunk.colliders.append(World.Collider.new(x, z, radius, hard, owner, makes_gates))


# The colliders of one thing that takes several, as (x, z, radius): being one
# thing they make no drift gate between themselves. It is kept whole by the
# chunk its first is in.
func add_colliders(circles: PackedVector3Array, hard: bool = true, makes_gates: bool = false) -> void:
	if circles.is_empty() or not inside(circles[0].x, circles[0].y):
		return
	var owner := chunk.prop_count
	chunk.prop_count += 1
	for circle in circles:
		chunk.colliders.append(World.Collider.new(circle.x, circle.y, circle.z, hard, owner, makes_gates))


# A round collider that only raiders and what avoids it by looking meet: the
# car is held off the wall it stands for by Biome.push_out().
func add_wall_collider(x: float, z: float, radius: float) -> void:
	if inside(x, z):
		var wall := World.Collider.new(x, z, radius, true, chunk.prop_count, false)
		chunk.prop_count += 1
		wall.flat = true
		chunk.colliders.append(wall)


# A node of the biome's own that belongs to this chunk: a mesh built for it,
# a light. It is added to the world now and freed when the chunk streams out.
func add_node(node: Node3D) -> void:
	chunk.nodes.append(node)
	world.add_child(node)


# Keeps the scatter, ruins and gates `radius` clear of a point.
func reserve(x: float, z: float, radius: float) -> void:
	chunk.reserved.append(Vector3(x, z, radius))


# One more plant of brush (Biome.brush), which only the car meets.
func add_brush(x: float, z: float, scale: float, yaw: float = 0.0) -> void:
	if inside(x, z):
		world._add_brush(chunk, x, z, scale, yaw)


# Scrap lying on the ground: one pickup group at these (x, z) points.
func add_scrap(points: PackedVector2Array) -> void:
	world._emit_scrap_group(chunk, points)
