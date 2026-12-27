class_name TrailPool
extends Node3D

# Membership in _free means clean and non-emitting. Only creation and
# _recycle() put trails here, never release() while sections are fading.
var _free: Array[Trail3D] = []
var _active: Array[Trail3D] = []
var _fading: Array[Trail3D] = []
var _fade_times: Array[float] = []
var _prewarming: Trail3D

var _max_pool: int
var _width: float
var _lifetime: float
var _min_section: float
var _gradient: Gradient
var _width_curve: Curve
var _material_mode: LineBase3D.MaterialMode
var _mesh_alignment: LineBase3D.MeshAlignment
var _base_color: Color


func setup(
	p_name: String, max_pool: int, width: float, lifetime: float, min_section: float,
	gradient: Gradient, width_curve: Curve,
	material_mode: LineBase3D.MaterialMode = LineBase3D.MATERIAL_MODE_MIX,
	mesh_alignment: LineBase3D.MeshAlignment = LineBase3D.MESH_ALIGNMENT_BILLBOARD,
	base_color: Color = Color.WHITE,
	prealloc: int = -1,
) -> void:
	name = p_name
	_max_pool = max_pool
	_width = width
	_lifetime = lifetime
	_min_section = min_section
	_gradient = gradient
	_width_curve = width_curve
	_material_mode = material_mode
	_mesh_alignment = mesh_alignment
	_base_color = base_color
	for i in mini(_max_pool, 24 if prealloc < 0 else prealloc):
		_free.append(_create_trail())


static func sim_to_world(sim_x: float, y: float, sim_z: float) -> Vector3:
	return Vector3(sim_x, y, -sim_z)


static func make_taper_curve(head: float, mid: float, tail: float) -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, head))
	curve.add_point(Vector2(0.5, mid))
	curve.add_point(Vector2(1.0, tail))
	return curve


static func make_gradient(offsets: PackedFloat32Array, colors: PackedColorArray) -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = offsets
	gradient.colors = colors
	return gradient


func _create_trail() -> Trail3D:
	var trail := Trail3D.new()
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.limit_mode = Trail3D.LIMIT_MODE_LIFETIME
	trail.tiling_mode = LineBase3D.TILING_MODE_STRETCH
	trail.width = _width
	trail.lifetime = _lifetime
	trail.min_section_length = _min_section
	trail.color_gradient = _gradient
	trail.width_curve = _width_curve
	trail.material_mode = _material_mode
	trail.mesh_alignment = _mesh_alignment
	trail.color = _base_color
	trail.emitting = false
	trail.visible = false
	trail.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(trail)
	return trail


func acquire(sim_x: float, y: float, sim_z: float, width_scale: float = 1.0) -> Trail3D:
	var trail: Trail3D
	if not _free.is_empty():
		trail = _free.pop_back()
	elif get_child_count() < _max_pool:
		trail = _create_trail()
	else:
		return null
	# Move the clean trail before enabling emission at its new launch point.
	trail.position = sim_to_world(sim_x, y, sim_z)
	var target_w := _width * width_scale
	if absf(trail.width - target_w) > 0.001:
		trail.width = target_w
	trail.visible = true
	trail.process_mode = Node.PROCESS_MODE_INHERIT
	trail.emitting = true
	_active.append(trail)
	return trail


func move(trail: Trail3D, sim_x: float, y: float, sim_z: float) -> void:
	if trail != null:
		trail.position = sim_to_world(sim_x, y, sim_z)


func release(trail: Trail3D) -> void:
	if trail == null or not _active.has(trail):
		return
	_active.erase(trail)
	trail.emitting = false
	_fading.append(trail)
	_fade_times.append(_lifetime + 0.06)


func _recycle(trail: Trail3D) -> void:
	trail.emitting = false
	trail.clear()
	trail.visible = false
	trail.process_mode = Node.PROCESS_MODE_DISABLED
	_free.append(trail)


func step(dt: float) -> void:
	if process_mode == Node.PROCESS_MODE_DISABLED:
		return
	for i in range(_fading.size() - 1, -1, -1):
		_fade_times[i] -= dt
		if _fade_times[i] <= 0.0:
			_recycle(_fading[i])
			_fading.remove_at(i)
			_fade_times.remove_at(i)


func set_paused(paused: bool) -> void:
	process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT


func clear_all() -> void:
	end_prewarm()
	for trail in _active:
		_recycle(trail)
	for trail in _fading:
		_recycle(trail)
	_active.clear()
	_fading.clear()
	_fade_times.clear()


func prewarm(sim_x: float, y: float, sim_z: float) -> void:
	if _prewarming != null or _free.is_empty():
		return
	_prewarming = _free.pop_front()
	_prewarming.position = sim_to_world(sim_x, y, sim_z)
	_prewarming.width = 0.001
	_prewarming.visible = true
	_prewarming.process_mode = Node.PROCESS_MODE_INHERIT
	_prewarming.emitting = true
	# Give the renderer a real section even when the car is stationary.
	RenderingServer.frame_post_draw.connect(_advance_prewarm, CONNECT_ONE_SHOT)


func _advance_prewarm() -> void:
	if _prewarming != null:
		_prewarming.position.x += _min_section + 0.01


func end_prewarm() -> void:
	if _prewarming == null:
		return
	if RenderingServer.frame_post_draw.is_connected(_advance_prewarm):
		RenderingServer.frame_post_draw.disconnect(_advance_prewarm)
	_prewarming.width = _width
	_recycle(_prewarming)
	_prewarming = null
