class_name VehicleLights
extends Node3D

const MAX_RAIDERS := 160
const GLOWS_PER_VEHICLE := 2
const KINDS_WITHOUT_LAMPS := ["pod", "camel", "worm", "scarab", "train", "train_overall", "train_crew"]
const FLOATS_PER_TRANSFORM := 12
const FLOATS_PER_GLOW := FLOATS_PER_TRANSFORM + 4

const HEADLAMP_COLOR := Color(1.0, 0.93, 0.76)
const TAIL_LAMP_COLOR := Color(1.0, 0.16, 0.1)
const PLAYER_HEADLAMP_ENERGY := 16.0
const PLAYER_HEADLAMP_RANGE := 46.0
const PLAYER_HEADLAMP_ANGLE_DEG := 34.0
const PLAYER_HEADLAMP_PITCH_DEG := -7.0
const PLAYER_HEADLAMP_MOUNT := Vector3(0.0, 1.1, -2.0)
const PLAYER_HALO_ENERGY := 1.6
const PLAYER_HALO_RANGE := 9.0
const PLAYER_HALO_MOUNT := Vector3(0.0, 3.2, 0.0)
const PLAYER_HALF_LENGTH := 2.1
const PLAYER_HALF_WIDTH := 0.9

const RAIDER_BEAM_COLOR := Color(1.0, 0.86, 0.56)
const SHORTEST_RAIDER_BEAM := 6.0
const BEAM_REACH_PER_HALF_LENGTH := 2.2
const NARROWEST_RAIDER_BEAM := 2.2
const BEAM_WIDTH_PER_HALF_WIDTH := 2.6
const BEAM_VOLUME_HEIGHT := 8.0
const RAIDER_BEAM_BRIGHTNESS := 0.2
const GLOW_BRIGHTNESS := 1.4
const LAMP_HEIGHT := 0.8
const HEAD_GLOW_METRES := 1.5
const TAIL_GLOW_METRES := 1.1

var _headlamp: SpotLight3D
var _halo: OmniLight3D
var _beams := MultiMesh.new()
var _glows := MultiMesh.new()
var _beam_node: MultiMeshInstance3D
var _glow_node: MultiMeshInstance3D
var _beam_material := ShaderMaterial.new()
var _glow_material := ShaderMaterial.new()
var _beam_buffer := PackedFloat32Array()
var _glow_buffer := PackedFloat32Array()
var _packer: FastEnemySystem
var _unlit_ids := PackedStringArray()
var _unlit_kinds := {}
var _glow_kinds := {} # enemy id -> [[Vector3(right, up, forward), Color, metres], ...]


# An enemy kind that carries no lamps, beyond KINDS_WITHOUT_LAMPS.
func set_unlit(kind: String) -> void:
	if not _unlit_kinds.has(kind):
		_unlit_kinds[kind] = true
		_unlit_ids.append(kind)


# Gives an enemy kind (by its id) glows of its own in place of the headlamp
# and tail lamp: eyes, a furnace mouth, horn fires. Each is
# [Vector3(right, up, forward) from its middle in metres, Color, metres across].
# It throws no beam. Like every lamp they show from dusk on.
func set_glows(id: String, glows: Array) -> void:
	_glow_kinds[id] = glows


func setup(player_car: Node3D, fast: FastEnemySystem = null) -> void:
	if fast != null and fast.has_method("pack_vehicle_lamps"):
		_packer = fast
	for kind in KINDS_WITHOUT_LAMPS:
		set_unlit(kind)

	_headlamp = SpotLight3D.new()
	_headlamp.name = "Headlamp"
	_headlamp.light_color = HEADLAMP_COLOR
	_headlamp.spot_range = PLAYER_HEADLAMP_RANGE
	_headlamp.spot_angle = PLAYER_HEADLAMP_ANGLE_DEG
	_headlamp.spot_attenuation = 0.7
	_headlamp.position = PLAYER_HEADLAMP_MOUNT
	_headlamp.rotation_degrees.x = PLAYER_HEADLAMP_PITCH_DEG
	_headlamp.visible = false
	player_car.add_child(_headlamp)

	_halo = OmniLight3D.new()
	_halo.name = "LampHalo"
	_halo.light_color = HEADLAMP_COLOR
	_halo.omni_range = PLAYER_HALO_RANGE
	_halo.position = PLAYER_HALO_MOUNT
	_halo.visible = false
	player_car.add_child(_halo)

	_beam_material.shader = load("res://shaders/look/lamp_beam.gdshader")
	_beam_material.set_shader_parameter("beam_color", RAIDER_BEAM_COLOR)
	_beams.transform_format = MultiMesh.TRANSFORM_3D
	_beams.mesh = BoxMesh.new()
	_beams.instance_count = MAX_RAIDERS
	_beams.visible_instance_count = 0
	_beams.custom_aabb = SimMath.HUGE_AABB
	_beam_node = _batch_node("LampBeams", _beams, _beam_material)

	_glow_material.shader = load("res://shaders/look/lamp_glow.gdshader")
	_glows.transform_format = MultiMesh.TRANSFORM_3D
	_glows.use_colors = true
	_glows.mesh = QuadMesh.new()
	_glows.instance_count = (MAX_RAIDERS + 1) * GLOWS_PER_VEHICLE
	_glows.visible_instance_count = 0
	_glows.custom_aabb = SimMath.HUGE_AABB
	_glow_node = _batch_node("LampGlows", _glows, _glow_material)

	_beam_buffer.resize(MAX_RAIDERS * FLOATS_PER_TRANSFORM)
	_glow_buffer.resize((MAX_RAIDERS + 1) * GLOWS_PER_VEHICLE * FLOATS_PER_GLOW)


func set_prewarm(on: bool, x := 0.0, y := 0.0, z := 0.0) -> void:
	if on:
		var tiny := Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(x, y, -z))
		_beams.set_instance_transform(0, tiny)
		_glows.set_instance_transform(0, tiny)
		_glows.set_instance_color(0, HEADLAMP_COLOR)
	_beams.visible_instance_count = 1 if on else 0
	_glows.visible_instance_count = 1 if on else 0
	_beam_node.visible = on
	_glow_node.visible = on


func show_lamps(lamps_on: float, car: CarBody, raiders: Array) -> void:
	if lamps_on <= 0.001 and not _beam_node.visible and not _glow_node.visible:
		return
	var lit := lamps_on > 0.01
	_headlamp.visible = lit
	_halo.visible = lit
	_beam_node.visible = lit
	_glow_node.visible = lit
	if not lit:
		return
	_headlamp.light_energy = PLAYER_HEADLAMP_ENERGY * lamps_on
	_halo.light_energy = PLAYER_HALO_ENERGY * lamps_on
	_beam_material.set_shader_parameter("brightness", RAIDER_BEAM_BRIGHTNESS * lamps_on)
	_glow_material.set_shader_parameter("brightness", GLOW_BRIGHTNESS * lamps_on)

	if _packer != null:
		_packer.call("pack_vehicle_lamps", _beams.get_rid(), _glows.get_rid(), lamps_on,
			car.x, car.z, car.heading, PLAYER_HALF_LENGTH, PLAYER_HALF_WIDTH, _glow_kinds, _unlit_ids)
		return
	var glow_count := _write_glow_pair(0, car.x, car.z, car.heading, PLAYER_HALF_LENGTH, PLAYER_HALF_WIDTH)
	var beam_count := 0
	for raider: FastEnemy in raiders:
		if beam_count >= MAX_RAIDERS:
			break
		if raider.life != EnemySystem.LIFE_ACTIVE:
			continue
		var spec: FastEnemySpec = raider.spec
		if _glow_kinds.has(spec.id):
			glow_count = _write_own_glows(glow_count, raider, _glow_kinds[spec.id])
			continue
		if _unlit_kinds.has(spec.kind):
			continue
		_write_beam(beam_count, raider.x, raider.z, raider.heading, spec.half_length, spec.half_width)
		glow_count = _write_glow_pair(glow_count, raider.x, raider.z, raider.heading, spec.half_length, spec.half_width)
		beam_count += 1
	_beams.buffer = _beam_buffer
	_beams.visible_instance_count = beam_count
	_glows.buffer = _glow_buffer
	_glows.visible_instance_count = glow_count


func _batch_node(node_name: String, multimesh: MultiMesh, material: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node


func _write_beam(index: int, sim_x: float, sim_z: float, heading: float, half_length: float, half_width: float) -> void:
	var forward_x := sin(heading)
	var forward_z := -cos(heading)
	var reach := SHORTEST_RAIDER_BEAM + half_length * BEAM_REACH_PER_HALF_LENGTH
	var width := NARROWEST_RAIDER_BEAM + half_width * BEAM_WIDTH_PER_HALF_WIDTH
	var centre_ahead := half_length + reach * 0.5
	var x := sim_x + sin(heading) * centre_ahead
	var z := sim_z + cos(heading) * centre_ahead
	var o := index * FLOATS_PER_TRANSFORM
	_beam_buffer[o] = -forward_z * width
	_beam_buffer[o + 1] = 0.0
	_beam_buffer[o + 2] = -forward_x * reach
	_beam_buffer[o + 3] = x
	_beam_buffer[o + 4] = 0.0
	_beam_buffer[o + 5] = BEAM_VOLUME_HEIGHT
	_beam_buffer[o + 6] = 0.0
	_beam_buffer[o + 7] = DesertTerrain.ground_height(x, z)
	_beam_buffer[o + 8] = forward_x * width
	_beam_buffer[o + 9] = 0.0
	_beam_buffer[o + 10] = -forward_z * reach
	_beam_buffer[o + 11] = -z


func _write_glow_pair(index: int, sim_x: float, sim_z: float, heading: float, half_length: float, half_width: float) -> int:
	var y := DesertTerrain.ground_height(sim_x, sim_z) + LAMP_HEIGHT
	var ahead_x := sin(heading) * half_length
	var ahead_z := cos(heading) * half_length
	_write_glow(index, sim_x + ahead_x, y, sim_z + ahead_z, half_width * 2.0 + HEAD_GLOW_METRES, HEAD_GLOW_METRES, HEADLAMP_COLOR)
	_write_glow(index + 1, sim_x - ahead_x, y, sim_z - ahead_z, half_width * 2.0 + TAIL_GLOW_METRES, TAIL_GLOW_METRES, TAIL_LAMP_COLOR)
	return index + GLOWS_PER_VEHICLE


func _write_own_glows(index: int, raider: FastEnemy, glows: Array) -> int:
	var fx := sin(raider.heading)
	var fz := cos(raider.heading)
	var ground := DesertTerrain.ground_height(raider.x, raider.z)
	var most := (MAX_RAIDERS + 1) * GLOWS_PER_VEHICLE
	for glow: Array in glows:
		if index >= most:
			break
		var at: Vector3 = glow[0]
		var metres := float(glow[2])
		_write_glow(index, raider.x + fx * at.z + fz * at.x, ground + at.y, raider.z + fz * at.z - fx * at.x, metres, metres, glow[1])
		index += 1
	return index


func _write_glow(index: int, sim_x: float, y: float, sim_z: float, width: float, height: float, color: Color) -> void:
	var o := index * FLOATS_PER_GLOW
	_glow_buffer[o] = width
	_glow_buffer[o + 1] = 0.0
	_glow_buffer[o + 2] = 0.0
	_glow_buffer[o + 3] = sim_x
	_glow_buffer[o + 4] = 0.0
	_glow_buffer[o + 5] = height
	_glow_buffer[o + 6] = 0.0
	_glow_buffer[o + 7] = y
	_glow_buffer[o + 8] = 0.0
	_glow_buffer[o + 9] = 0.0
	_glow_buffer[o + 10] = 1.0
	_glow_buffer[o + 11] = -sim_z
	_glow_buffer[o + 12] = color.r
	_glow_buffer[o + 13] = color.g
	_glow_buffer[o + 14] = color.b
	_glow_buffer[o + 15] = 1.0
