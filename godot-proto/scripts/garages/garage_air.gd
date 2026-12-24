class_name GarageAir
extends RefCounted

# What hangs in the air of a garage: shafts of light, the dust turning in
# them, mist lying on the floor, and water dripping. None is a lamp, so none counts against
# Garage.MAX_LAMPS, and none lights anything: stand a shaft where the sun or a lamp already
# falls. Positions and directions are in garage space.

const BEAM_SHADER := "res://shaders/look/garage_beam.gdshader"
const MIST_SHADER := "res://shaders/look/garage_mist.gdshader"

static var _mote_material: StandardMaterial3D


# A shaft of light from a rectangular opening down to the floor. `centre` is
# the middle of the opening and `half_across` and `half_up` reach from there
# to the middle of two of its edges, so a slit in a wall facing +X that is
# 10 cm wide and 3 m tall is Vector3(0, 0, 0.05) and Vector3(0, 1.5, 0).
# Leave `toward` at zero for the way the garage's sun shines; give a
# direction for a skylight or a lamp. Options:
#   "color"      (warm white)
#   "strength"   how much light it adds where it is brightest (0.16)
#   "fade"       how bright it still is at the floor, as a share (0.25)
#   "reach"      the longest it may be, in metres (16)
#   "dust"       how many motes drift in it (0)
# It is already placed: do not put() it.
static func shaft(garage: Garage, centre: Vector3, half_across: Vector3, half_up: Vector3, toward: Vector3 = Vector3.ZERO, opts: Dictionary = {}) -> MeshInstance3D:
	var travel := toward
	if travel == Vector3.ZERO:
		travel = -Garage.to_godot(garage.sun.position) if garage.sun != null else Vector3.DOWN
	travel = travel.normalized()
	var color: Color = opts.get("color", Color(1.0, 0.9, 0.7))
	var fade: float = opts.get("fade", 0.25)
	var reach: float = opts.get("reach", 16.0)
	var corners: Array[Vector3] = [
		centre - half_across - half_up, centre + half_across - half_up,
		centre + half_across + half_up, centre - half_across + half_up,
	]
	var feet: Array[Vector3] = []
	for corner in corners:
		var length := reach if travel.y > -0.01 else minf(reach, corner.y / -travel.y)
		feet.append(corner + travel * length)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bright := Color(color.r, color.g, color.b, 1.0)
	var dim := Color(color.r, color.g, color.b, fade)
	for i in 4:
		var next := (i + 1) % 4
		var quad := [
			[corners[i], Vector2(0.0, 0.0), bright], [corners[next], Vector2(1.0, 0.0), bright],
			[feet[next], Vector2(1.0, 1.0), dim], [feet[i], Vector2(0.0, 1.0), dim],
		]
		for index: int in [0, 1, 2, 0, 2, 3]:
			tool.set_uv(quad[index][1])
			tool.set_color(quad[index][2])
			tool.add_vertex(Garage.to_godot(quad[index][0]))
	var material := ShaderMaterial.new()
	material.shader = load(BEAM_SHADER)
	material.set_shader_parameter("strength", float(opts.get("strength", 0.16)))
	var node := MeshInstance3D.new()
	node.name = "Shaft"
	node.mesh = tool.commit()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	garage.add_child(node)
	var motes: int = opts.get("dust", 0)
	if motes > 0:
		var middle := (corners[0] + corners[2] + feet[0] + feet[2]) * 0.25
		var along := (feet[0] + feet[2] - corners[0] - corners[2]) * 0.25
		var cloud := dust(garage, middle, Vector3.ONE * 2.0, motes, {"color": color})
		# The box of motes is sheared to lie along the shaft.
		cloud.transform = Transform3D(Basis(Garage.to_godot(half_across), Garage.to_godot(along), Garage.to_godot(half_up)), Garage.to_godot(middle))
	return node


# Motes of dust drifting in a box `size` metres on each side around `centre`,
# glowing faintly: for the air of a room the sun gets into. Options: "color",
# "size" of a mote in metres (0.016), "drift" in metres a second (0.06).
# It is already placed: do not put() it.
static func dust(garage: Garage, centre: Vector3, size: Vector3, count: int = 40, opts: Dictionary = {}) -> CPUParticles3D:
	if _mote_material == null:
		_mote_material = StandardMaterial3D.new()
		_mote_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mote_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mote_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_mote_material.vertex_color_use_as_albedo = true
		_mote_material.disable_fog = true
	var mote := QuadMesh.new()
	mote.size = Vector2.ONE * float(opts.get("size", 0.016))
	mote.material = _mote_material
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var drift: float = opts.get("drift", 0.06)
	var color: Color = opts.get("color", Color(1.0, 0.9, 0.7))
	var cloud := CPUParticles3D.new()
	cloud.name = "Dust"
	cloud.mesh = mote
	cloud.amount = count
	cloud.lifetime = 9.0
	cloud.preprocess = 9.0
	cloud.randomness = 1.0
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cloud.emission_box_extents = size * 0.5
	cloud.direction = Vector3.UP
	cloud.spread = 180.0
	cloud.gravity = Vector3.ZERO
	cloud.initial_velocity_min = drift * 0.3
	cloud.initial_velocity_max = drift
	cloud.color = Color(color.r, color.g, color.b, 0.6)
	cloud.color_ramp = fade
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	garage.add_child(cloud)
	cloud.position = Garage.to_godot(centre)
	return cloud


# Drops of water falling to the floor from a rectangle `size` across (X and Z)
# around `centre`: under a shaft, a leaking roof, a gutter. Options: "color",
# "length" of a drop in metres (0.09).
# It is already placed: do not put() it.
static func drips(garage: Garage, centre: Vector3, size: Vector2, count: int = 12, opts: Dictionary = {}) -> CPUParticles3D:
	var color: Color = opts.get("color", Color(0.8, 0.88, 1.0))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(color.r, color.g, color.b, 0.5)
	material.disable_fog = true
	var drop := BoxMesh.new()
	drop.size = Vector3(0.014, float(opts.get("length", 0.09)), 0.014)
	drop.material = material
	var fall := 9.8
	var rain := CPUParticles3D.new()
	rain.name = "Drips"
	rain.mesh = drop
	rain.amount = count
	rain.lifetime = sqrt(2.0 * maxf(centre.y, 0.1) / fall)
	rain.preprocess = rain.lifetime
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(size.x * 0.5, 0.02, size.y * 0.5)
	rain.direction = Vector3.DOWN
	rain.spread = 0.0
	rain.gravity = Vector3(0.0, -fall, 0.0)
	rain.initial_velocity_min = 0.0
	rain.initial_velocity_max = 0.0
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	garage.add_child(rain)
	rain.position = Garage.to_godot(centre)
	return rain


# Mist, steam or smoke lying level and drifting slowly: over cold water, a
# grating, a quench trough. `centre` is the middle of its foot and `size` how
# far it reaches across and up. It is thickest at the foot. Options: "color",
# "strength" (0.12), "sheets" it is made of (5), "patch" in metres (1.7),
# "drift" in patches a second (0.12), "edge" (0.22), the share of its breadth
# that fades out at each side.
# It is already placed: do not put() it.
static func mist(garage: Garage, centre: Vector3, size: Vector3, opts: Dictionary = {}) -> MeshInstance3D:
	var sheets: int = opts.get("sheets", 5)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sheet in sheets:
		var rise := float(sheet) / float(maxi(1, sheets - 1))
		tool.set_color(Color(float(sheet) * 0.1, 0.0, 0.0, 1.0 - 0.8 * rise))
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			tool.set_uv(corner)
			tool.add_vertex(Vector3((corner.x - 0.5) * size.x, rise * size.y, (corner.y - 0.5) * size.z))
	var material := ShaderMaterial.new()
	material.shader = load(MIST_SHADER)
	material.set_shader_parameter("mist_color", opts.get("color", Color(0.6, 0.85, 1.0)))
	material.set_shader_parameter("strength", float(opts.get("strength", 0.12)))
	material.set_shader_parameter("patch_metres", float(opts.get("patch", 1.7)))
	material.set_shader_parameter("drift", float(opts.get("drift", 0.12)))
	material.set_shader_parameter("edge_softness", float(opts.get("edge", 0.22)))
	var node := MeshInstance3D.new()
	node.name = "Mist"
	node.mesh = tool.commit()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	garage.add_child(node)
	node.position = Garage.to_godot(centre)
	return node
