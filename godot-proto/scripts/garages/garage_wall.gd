class_name GarageWall
extends Node3D

# One wall (or the roof) of a garage, and everything fixed to it. It dissolves
# when the orbiting camera passes behind it, so the car is never hidden, and
# takes what is mounted on it along. Made by Garage.wall() and Garage.roof_slab().

const FADE_SECONDS := 0.16
const CLEARANCE := 0.7 # it goes when the camera is this close to its inner face
const RETURN_MARGIN := 0.35 # and comes back this much further in, so it never flickers

var garage: Garage
var start := Vector3.ZERO # a point on the inner face, at the floor
var along := Vector3.RIGHT # unit vector the wall runs in, from its first corner
var inward := Vector3.BACK # unit vector pointing into the room
var length := 0.0
var height := 0.0

var _meshes: Array[MeshInstance3D] = []
var _others: Array[Node3D] = []
var _sheer: Dictionary = {} # MeshInstance3D -> the share of it that is never drawn
var _cut := false
var _shown := -1.0


# Fixes a prop to the wall: `along_m` metres from the wall's first corner,
# `height_m` above the floor, standing `out` metres off the wall, facing into
# the room. `thing` is a Mesh or a Node3D. Returns the node.
func mount(thing: Variant, along_m: float, height_m: float = 0.0, out: float = 0.0, turn_deg: float = 0.0) -> Node3D:
	var node := garage.as_node(thing, garage.interior)
	add_child(node)
	var facing := Basis(Vector3.UP.cross(-inward), Vector3.UP, -inward)
	node.transform = Transform3D(facing.rotated(Vector3.UP, -deg_to_rad(turn_deg)), point(along_m, height_m, out))
	adopt(node)
	return node


# Where a spot on the wall is, in the garage's own (Godot) space.
func point(along_m: float, height_m: float, out: float = 0.0) -> Vector3:
	return start + along * along_m + Vector3.UP * height_m + inward * out


# Makes something mounted here see-through, as netting or gauze is: `share`
# (0 to 1) of it is never drawn. It still dissolves with the wall.
func sheer(node: Node, share: float = 0.5) -> void:
	if node is MeshInstance3D:
		_sheer[node] = share
		node.set_instance_shader_parameter(&"cutaway", maxf(share, _shown))
	for child in node.get_children():
		sheer(child, share)


func adopt(node: Node) -> void:
	if node is MeshInstance3D:
		_meshes.append(node)
	elif node is Label3D:
		_others.append(node)
	for child in node.get_children():
		adopt(child)


# `delta` is the frame's seconds; 0 or less jumps to the result.
func show_from(camera_position: Vector3, delta: float = 0.0) -> void:
	var inside := (camera_position - start).dot(inward)
	if inside < CLEARANCE:
		_cut = true
	elif inside > CLEARANCE + RETURN_MARGIN:
		_cut = false
	var wanted := 1.0 if _cut else 0.0
	var cutaway := wanted if delta <= 0.0 or _shown < 0.0 else move_toward(_shown, wanted, delta / FADE_SECONDS)
	if is_equal_approx(cutaway, _shown):
		return
	_shown = cutaway
	for mesh in _meshes:
		mesh.set_instance_shader_parameter(&"cutaway", maxf(cutaway, float(_sheer.get(mesh, 0.0))))
	for other in _others:
		other.visible = cutaway < 0.5
