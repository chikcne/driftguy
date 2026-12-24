class_name KeeperStudio
extends SubViewport

# Where a keeper's bust (KeeperBust) sits to have its portrait taken: a painted
# ground behind, one light, and a camera with the movers' ink line. The bust
# says how it is lit and framed. The picture is this viewport's texture.

const BACKDROP_SHADER := "res://shaders/look/keeper_backdrop.gdshader"
const FIELD_OF_VIEW_DEG := 16.0
const INK_WIDTH_AT_1080 := 3.6
const GROUND_BEHIND := 0.5 # metres from the keeper back to the painted ground
const GROUND_SPARE := 1.5 # how much larger than the picture the ground is
const SITTER_DEPTH := 0.4 # metres in front of and behind the frame's middle that the keeper may reach
const LIGHT_DISTANCE := 30.0

var bust: KeeperBust

var _camera: Camera3D
var _key: DirectionalLight3D
var _ground: MeshInstance3D
var _ground_material: ShaderMaterial
var _marks: MeshInstance3D


func _init() -> void:
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	positional_shadow_atlas_size = 2048

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_energy = 0.0
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR

	_camera = Camera3D.new()
	_camera.fov = FIELD_OF_VIEW_DEG
	_camera.near = 0.5
	_camera.far = 200.0
	_camera.environment = environment
	var ink := WorldLook.mover_outline_quad()
	(ink.material_override as ShaderMaterial).set_shader_parameter("line_width_at_1080", INK_WIDTH_AT_1080)
	_camera.add_child(ink)
	add_child(_camera)
	_camera.current = true

	_key = DirectionalLight3D.new()
	_key.name = "Key"
	_key.shadow_enabled = true
	_key.shadow_blur = WorldLook.CRISP_SHADOW_BLUR
	_key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key.shadow_bias = 0.02
	_key.shadow_normal_bias = 1.0
	add_child(_key)

	_ground_material = ShaderMaterial.new()
	_ground_material.shader = load(BACKDROP_SHADER)
	_ground = MeshInstance3D.new()
	_ground.name = "Ground"
	_ground.mesh = QuadMesh.new()
	_ground.material_override = _ground_material
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)


# Seats the keeper of an outpost and starts drawing. False when the outpost
# has no bust. `turned_deg` turns the whole bust further, to see it from
# another side.
func seat(outpost_id: String, turned_deg: float = 0.0) -> bool:
	clear()
	bust = KeeperBust.of(outpost_id)
	if bust == null:
		return false
	bust.name = "Bust"
	add_child(bust)
	bust.build()
	bust.rotation.y += deg_to_rad(turned_deg)

	var scale_up := KeeperBust.SHOWN_AT
	var middle := bust.frame_middle * scale_up
	var tall := bust.frame_height * scale_up
	var distance := tall * 0.5 / tan(deg_to_rad(FIELD_OF_VIEW_DEG) * 0.5)
	_camera.look_at_from_position(middle + Vector3(0.0, 0.0, distance), middle, Vector3.UP)
	_key.light_color = bust.key_color
	# The shadow map is spent on the slab of space the keeper sits in. The far
	# plane stays where the game's cameras have it: the ink line reads depth
	# as a share of it.
	_camera.near = distance - SITTER_DEPTH * scale_up
	_key.directional_shadow_max_distance = distance + SITTER_DEPTH * scale_up
	_key.look_at_from_position(middle + bust.key_from.normalized() * LIGHT_DISTANCE, middle, Vector3.UP)

	var behind := GROUND_BEHIND * scale_up
	var ground_size := Vector2(tall * float(size.x) / float(size.y), tall) * GROUND_SPARE * (distance + behind) / distance
	(_ground.mesh as QuadMesh).size = ground_size
	_ground.position = middle - Vector3(0.0, 0.0, behind)
	_ground_material.set_shader_parameter("behind_lit_side", bust.ground_behind_lit)
	_ground_material.set_shader_parameter("behind_shadow_side", bust.ground_behind_shadow)
	_ground_material.set_shader_parameter("size_metres", ground_size / scale_up)
	_ground_material.set_shader_parameter("lit_side", signf(bust.key_from.x))
	_draw_marks(scale_up)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return true


func clear() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	if bust != null:
		bust.queue_free()
		bust = null
	if _marks != null:
		_marks.queue_free()
		_marks = null


# The loose marks the keeper has on the ground behind them: chalk, paint.
func _draw_marks(scale_up: float) -> void:
	if bust.ground_marks.is_empty():
		return
	var kit := BustKit.new()
	kit.dabs = 0.0
	for line in bust.ground_marks:
		var path := PackedVector3Array()
		var normals := PackedVector3Array()
		for point in line:
			path.append(Vector3(point.x, point.y, 0.0))
			normals.append(Vector3.BACK)
		kit.strip(path, normals, bust.ground_mark_width, bust.ground_mark_color)
	var chalk := StandardMaterial3D.new()
	chalk.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	chalk.vertex_color_use_as_albedo = true
	chalk.vertex_color_is_srgb = true
	chalk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	chalk.cull_mode = BaseMaterial3D.CULL_DISABLED
	_marks = MeshInstance3D.new()
	_marks.name = "GroundMarks"
	_marks.mesh = kit.build()
	_marks.material_override = chalk
	_marks.scale = Vector3.ONE * scale_up
	_marks.position = _ground.position + Vector3(0.0, 0.0, 0.02)
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marks)
