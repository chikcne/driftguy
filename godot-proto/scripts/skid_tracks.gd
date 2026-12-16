class_name SkidTracks
extends MeshInstance3D

# Ring-buffer tyre tracks with GPU time-based smooth fading.
# Supports both fixed-index wheels (player car) and stateless segments (enemies).
# Geometry and incremental GPU patching run in native C++ (FastTracks / SimAccel).

const DEFAULT_MAX_QUADS := 2400
const HALF_WIDTH := 0.16
const DEFAULT_LIFT := 0.065
const DEFAULT_MIN_STEP := 0.35
const MAX_STEP := 6.0

var min_step := DEFAULT_MIN_STEP

var _fast: FastTracks = FastTracks.new()
var _max_quads := DEFAULT_MAX_QUADS
var _lift := DEFAULT_LIFT
var _heads: Array[Vector2] = []
var _head_times: Array[float] = []
var _head_intensities: Array[float] = []
var _active: Array[bool] = []
var _can_patch := false
var _time := 0.0
var _array_mesh := ArrayMesh.new()
var _mat: ShaderMaterial


func setup(
	wheel_count: int,
	max_quads: int = DEFAULT_MAX_QUADS,
	color: Color = Palette.SKID_MARK,
	fade_start: float = 10.0,
	fade_end: float = 16.0,
	lift: float = DEFAULT_LIFT,
	step_min: float = DEFAULT_MIN_STEP,
	priority: int = 1,
) -> void:
	_max_quads = max_quads
	_lift = lift
	min_step = step_min
	_fast.setup(max_quads, lift)

	_heads.resize(wheel_count)
	_head_times.resize(wheel_count)
	_head_intensities.resize(wheel_count)
	_active.resize(wheel_count)
	for i in wheel_count:
		_heads[i] = Vector2.ZERO
		_head_times[i] = 0.0
		_head_intensities[i] = 1.0
		_active[i] = false

	_build_surface()
	mesh = _array_mesh
	extra_cull_margin = 16384.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var shader: Shader = load("res://shaders/skid_tracks.gdshader")
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_mat.render_priority = priority
	_mat.set_shader_parameter("mark_color", color)
	_mat.set_shader_parameter("current_time", _time)
	_mat.set_shader_parameter("fade_start", fade_start)
	_mat.set_shader_parameter("fade_end", fade_end)
	material_override = _mat


func set_time(t: float) -> void:
	_time = t
	if _mat != null:
		_mat.set_shader_parameter("current_time", t)


func clear_tracks() -> void:
	_fast.clear()
	for i in _active.size():
		_active[i] = false
	_build_surface()
	custom_aabb = AABB(Vector3.ZERO, Vector3.ZERO)


func mark(wheel: int, sim_x: float, sim_z: float, sliding: bool, intensity: float = 1.0) -> void:
	if not sliding:
		_active[wheel] = false
		return
	if not _active[wheel]:
		_heads[wheel] = Vector2(sim_x, sim_z)
		_head_times[wheel] = _time
		_head_intensities[wheel] = intensity
		_active[wheel] = true
		return

	var prev := _heads[wheel]
	var dx := sim_x - prev.x
	var dz := sim_z - prev.y
	var length := sqrt(dx * dx + dz * dz)
	if length < min_step:
		return

	if length < MAX_STEP:
		_fast.add_segment(prev.x, prev.y, sim_x, sim_z, HALF_WIDTH, _head_times[wheel], _time, _head_intensities[wheel], intensity)

	_heads[wheel] = Vector2(sim_x, sim_z)
	_head_times[wheel] = _time
	_head_intensities[wheel] = intensity


func add_segment(
	x0: float,
	z0: float,
	x1: float,
	z1: float,
	half_width: float,
	t0: float,
	t1: float,
	i0: float = 1.0,
	i1: float = 1.0,
) -> void:
	_fast.add_segment(x0, z0, x1, z1, half_width, t0, t1, i0, i1)


func add_segments_batch(segs: PackedFloat64Array) -> void:
	_fast.add_segments_batch(segs)


func flush() -> void:
	if _fast.get_dirty_count() == 0:
		return
	var needs_rebuild := _fast.flush_to_mesh(_array_mesh.get_rid(), _can_patch)
	if needs_rebuild:
		_build_surface()
	else:
		custom_aabb = _fast.compute_bounds()


func _build_surface() -> void:
	var verts := _fast.get_verts()
	var uvs := _fast.get_uvs()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	_array_mesh.clear_surfaces()
	_array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	var format := _array_mesh.surface_get_format(0)
	var vertex_count := verts.size()
	_can_patch = (
		RenderingServer.mesh_surface_get_format_vertex_stride(format, vertex_count) == 12
		and RenderingServer.mesh_surface_get_format_attribute_stride(format, vertex_count) == 8
	)
