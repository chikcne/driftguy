class_name SimMath
extends RefCounted

# Shared math utilities, deterministic Mulberry32 RNG, BabylonJS -> Godot
# coordinate conversion helpers, and a fast MultiMesh InstanceBatch wrapper.

const HUGE_AABB := AABB(Vector3(-100000.0, -2000.0, -100000.0), Vector3(200000.0, 4000.0, 200000.0))
# Bounds of DesertTerrain.vertex_height(): the sum of its wave amplitudes.
const TERRAIN_MAX_ABS_HEIGHT := 4.6

# The patch of ground the camera can see, as a rectangle in sim coordinates
# aligned with the camera's ground heading. Render code skips instances that
# fall outside it; simulation never reads it. Callers pad the test by the
# instance's reach: its radius, plus the shadow it throws (about 0.93 m of
# ground per metre of height for this sun), plus a little slack for the frame
# or so of camera movement the rectangle can lag by.
static var view_active := false
static var view_cx := 0.0
static var view_cz := 0.0
static var view_ux := 0.0
static var view_uz := 1.0
static var view_half_u := 0.0
static var view_half_v := 0.0
# The four side planes of the camera frustum (left, top, right, bottom) in sim
# coordinates, each stored as 4 floats (nx, nz, ny, d) normalized by horizontal
# length so that `nx * x + nz * z + ny * y - d` is the horizontal distance in
# metres outside that screen edge at elevation `y` (<= 0 means inside).
static var _view_planes := PackedFloat64Array()
static var _view_planes_active := false


static func clear_view() -> void:
	view_active = false
	_view_planes_active = false


static func update_view(camera: Camera3D) -> void:
	# Sim coordinates are Godot (x, -z). Each screen corner's ray is cut by the
	# lowest and highest ground the terrain can have; the rectangle bounds all
	# eight points, so every visible patch of ground lies inside it.
	var size := camera.get_viewport().get_visible_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		view_active = false
		_view_planes_active = false
		return
	var fwd := -camera.global_transform.basis.z
	var flat := Vector2(fwd.x, -fwd.z)
	if flat.length_squared() < 0.0001:
		flat = Vector2(0.0, 1.0)
	flat = flat.normalized()
	var ux := flat.x
	var uz := flat.y
	var min_u := INF
	var max_u := -INF
	var min_v := INF
	var max_v := -INF
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0.0), Vector2(0.0, size.y), size]:
		var origin := camera.project_ray_origin(corner)
		var normal := camera.project_ray_normal(corner)
		if normal.y > -0.02:
			view_active = false
			_view_planes_active = false
			return
		for plane_y: float in [-TERRAIN_MAX_ABS_HEIGHT, TERRAIN_MAX_ABS_HEIGHT]:
			var t := (plane_y - origin.y) / normal.y
			if t < 0.0:
				continue
			var x := origin.x + normal.x * t
			var z := -(origin.z + normal.z * t)
			var u := x * ux + z * uz
			var v := x * uz - z * ux
			min_u = minf(min_u, u)
			max_u = maxf(max_u, u)
			min_v = minf(min_v, v)
			max_v = maxf(max_v, v)
	if min_u > max_u:
		view_active = false
		_view_planes_active = false
		return
	var mid_u := (min_u + max_u) * 0.5
	var mid_v := (min_v + max_v) * 0.5
	view_cx = mid_u * ux + mid_v * uz
	view_cz = mid_u * uz - mid_v * ux
	view_ux = ux
	view_uz = uz
	view_half_u = (max_u - min_u) * 0.5
	view_half_v = (max_v - min_v) * 0.5
	view_active = true

	var frustum := camera.get_frustum()
	_view_planes_active = false
	if frustum.size() == 6:
		if _view_planes.size() != 16:
			_view_planes.resize(16)
		var inside_pt := camera.global_position + fwd * 10.0
		var ok := true
		for idx in 4:
			var p: Plane = frustum[idx + 2] # left, top, right, bottom
			var n := p.normal
			var d := p.d
			# Ensure outward normal (negative signed distance for a point inside the frustum).
			if n.dot(inside_pt) - d > 0.0:
				n = -n
				d = -d
			var len_xz := sqrt(n.x * n.x + n.z * n.z)
			if len_xz < 0.001:
				ok = false
				break
			var inv := 1.0 / len_xz
			var base := idx * 4
			_view_planes[base] = n.x * inv
			_view_planes[base + 1] = -n.z * inv
			_view_planes[base + 2] = n.y * inv
			_view_planes[base + 3] = d * inv
		_view_planes_active = ok


static func in_view(x: float, z: float, pad: float) -> bool:
	if not view_active:
		return true
	var dx := x - view_cx
	var dz := z - view_cz
	return absf(dx * view_ux + dz * view_uz) <= view_half_u + pad and absf(dx * view_uz - dz * view_ux) <= view_half_v + pad


# True when the 3D segment (ax, ay, az)-(bx, by, bz) in sim (x, z) and world y
# comes within `pad` horizontal metres of the camera's visible screen area.
static func segment_in_screen(
	ax: float, ay: float, az: float,
	bx: float, by: float, bz: float,
	pad: float = 0.0,
) -> bool:
	if not _view_planes_active:
		return false
	var t0 := 0.0
	var t1 := 1.0
	for idx in 4:
		var base := idx * 4
		var nx := _view_planes[base]
		var nz := _view_planes[base + 1]
		var ny := _view_planes[base + 2]
		var d := _view_planes[base + 3]
		var fa := nx * ax + nz * az + ny * ay - d - pad
		var fb := nx * bx + nz * bz + ny * by - d - pad
		if fa > 0.0 and fb > 0.0:
			return false
		if fa <= 0.0 and fb <= 0.0:
			continue
		var t := fa / (fa - fb)
		if fa > 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
		if t0 > t1:
			return false
	return true


static func saturate(v: float) -> float:
	return clampf(v, 0.0, 1.0)


static func damp(from_val: float, to_val: float, rate: float, dt: float) -> float:
	return lerpf(from_val, to_val, 1.0 - exp(-rate * dt))


static func damp_angle(from_angle: float, to_angle: float, rate: float, dt: float) -> float:
	var diff := wrap_angle(to_angle - from_angle)
	return wrap_angle(from_angle + diff * (1.0 - exp(-rate * dt)))


static func smooth_damp(
	current: float,
	target: float,
	velocity: float,
	smooth_time: float,
	dt: float,
) -> Vector2:
	# Critically damped spring (Game Programming Gems 4, Ch. 1.10).
	# Returns Vector2(next_value, next_velocity) with C1-continuous rate and zero overshoot.
	var st := maxf(0.0001, smooth_time)
	var omega := 2.0 / st
	var x := omega * dt
	var exp_f := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := current - target
	var temp := (velocity + omega * change) * dt
	var next_vel := (velocity - omega * temp) * exp_f
	var next_val := target + (change + temp) * exp_f
	return Vector2(next_val, next_vel)


static func smooth_damp_angle(
	current: float,
	target: float,
	velocity: float,
	smooth_time: float,
	max_speed: float,
	dt: float,
) -> Vector2:
	# Critically damped angular spring (Game Programming Gems 4, Ch. 1.10).
	# Returns Vector2(next_angle, next_velocity) with C1-continuous yaw rate and zero overshoot.
	var st := maxf(0.0001, smooth_time)
	var omega := 2.0 / st
	var x := omega * dt
	var exp_f := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var raw_change := wrap_angle(current - target)
	var max_change := max_speed * st
	var change := clampf(raw_change, -max_change, max_change)
	var clamped_target := current - change
	var temp := (velocity + omega * change) * dt
	var next_vel := (velocity - omega * temp) * exp_f
	var next_val := clamped_target + (change + temp) * exp_f
	return Vector2(wrap_angle(next_val), next_vel)


static func smoothstep_f(edge0: float, edge1: float, v: float) -> float:
	var t := saturate((v - edge0) / (edge1 - edge0))
	return t * t * (3.0 - 2.0 * t)


static func wrap_angle(angle: float) -> float:
	var wrapped := fmod(angle + PI, TAU)
	if wrapped < 0.0:
		wrapped += TAU
	return wrapped - PI


static func rand_signed(magnitude: float) -> float:
	return (randf() * 2.0 - 1.0) * magnitude


static func hash2(a: int, b: int) -> float:
	# 32-bit unsigned mix matching src/math.ts hash2
	var h := ((a & 0xFFFFFFFF) * 374761393 + (b & 0xFFFFFFFF) * 668265263) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = (h ^ (h >> 16)) & 0xFFFFFFFF
	return float(h) / 4294967296.0


static func sim_pos(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, -z)


static func sim_basis_ypr(yaw: float, pitch: float, roll: float, sx: float = 1.0, sy: float = 1.0, sz: float = 1.0) -> Basis:
	# Exact conjugation S * R_sim * S where S = diag(1, 1, -1).
	# scaled_local() scales the basis columns in one native call.
	return Basis.from_euler(Vector3(-pitch, -yaw, roll), EULER_ORDER_YXZ).scaled_local(Vector3(sx, sy, sz))


static func sim_transform(
	x: float,
	y: float,
	z: float,
	yaw: float = 0.0,
	pitch: float = 0.0,
	roll: float = 0.0,
	sx: float = 1.0,
	sy: float = 1.0,
	sz: float = 1.0,
) -> Transform3D:
	# sim_basis_ypr() written out in place: this runs once per drawn instance.
	return Transform3D(
		Basis.from_euler(Vector3(-pitch, -yaw, roll), EULER_ORDER_YXZ).scaled_local(Vector3(sx, sy, sz)),
		Vector3(x, y, -z),
	)


static func sim_quat_transform(
	x: float,
	y: float,
	z: float,
	qx: float,
	qy: float,
	qz: float,
	qw: float,
	scale: float,
	scale_y: float,
	origin: float,
) -> Transform3D:
	# Exact conjugation S * B_sim * S for loose rigid bodies and leaning rooted plants
	var b00 := 1.0 - 2.0 * (qy * qy + qz * qz)
	var b10 := 2.0 * (qx * qy + qz * qw)
	var b20 := 2.0 * (qx * qz - qy * qw)

	var xy := 2.0 * (qx * qy - qz * qw)
	var yy := 1.0 - 2.0 * (qx * qx + qz * qz)
	var zy := 2.0 * (qy * qz + qx * qw)

	var b02 := 2.0 * (qx * qz + qy * qw)
	var b12 := 2.0 * (qy * qz - qx * qw)
	var b22 := 1.0 - 2.0 * (qx * qx + qy * qy)

	var col0 := Vector3(b00 * scale, b10 * scale, -b20 * scale)
	var col1 := Vector3(xy * scale_y, yy * scale_y, -zy * scale_y)
	var col2 := Vector3(-b02 * scale, -b12 * scale, b22 * scale)
	var pos := Vector3(x - xy * origin, y - yy * origin, -(z - zy * origin))
	return Transform3D(Basis(col0, col1, col2), pos)


class SeededRng:
	extends RefCounted

	var _state: int = 0

	func _init(seed_val: int) -> void:
		_state = seed_val & 0xFFFFFFFF

	func next() -> float:
		_state = (_state + 0x6D2B79F5) & 0xFFFFFFFF
		var t := ((_state ^ (_state >> 15)) * (1 | _state)) & 0xFFFFFFFF
		t = ((t + (((t ^ (t >> 7)) * (61 | t)) & 0xFFFFFFFF)) ^ t) & 0xFFFFFFFF
		return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0


class InstanceBatch:
	extends RefCounted

	var node: MultiMeshInstance3D
	var multimesh: MultiMesh
	var capacity: int = 0
	var count: int = 0
	var _tinted: bool = false
	var _custom_data: bool = false

	func _init(
		parent: Node3D,
		mesh: Mesh,
		material: Material,
		max_count: int,
		tinted: bool = false,
		casts_shadow: bool = true,
		batch_name: String = "Batch",
		custom_data: bool = false,
	) -> void:
		capacity = max_count
		_tinted = tinted
		_custom_data = custom_data

		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = tinted
		multimesh.use_custom_data = custom_data
		multimesh.mesh = mesh
		multimesh.instance_count = max_count
		multimesh.visible_instance_count = 0
		multimesh.custom_aabb = HUGE_AABB

		node = MultiMeshInstance3D.new()
		node.name = batch_name
		node.multimesh = multimesh
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		parent.add_child(node)

	func begin() -> void:
		count = 0

	func push_transform(xform: Transform3D) -> void:
		if count >= capacity:
			return
		multimesh.set_instance_transform(count, xform)
		count += 1

	func push(
		x: float,
		y: float,
		z: float,
		yaw: float = 0.0,
		pitch: float = 0.0,
		roll: float = 0.0,
		sx: float = 1.0,
		sy: float = 1.0,
		sz: float = 1.0,
	) -> void:
		if count >= capacity:
			return
		multimesh.set_instance_transform(count, Transform3D(
			Basis.from_euler(Vector3(-pitch, -yaw, roll), EULER_ORDER_YXZ).scaled_local(Vector3(sx, sy, sz)),
			Vector3(x, y, -z),
		))
		count += 1

	func push_under(
		parent_xform: Transform3D,
		x: float,
		y: float,
		z: float,
		yaw: float,
		pitch: float,
		roll: float,
		sx: float,
		sy: float,
		sz: float,
	) -> Transform3D:
		var world := parent_xform * Transform3D(
			Basis.from_euler(Vector3(-pitch, -yaw, roll), EULER_ORDER_YXZ).scaled_local(Vector3(sx, sy, sz)),
			Vector3(x, y, -z),
		)
		if count < capacity:
			multimesh.set_instance_transform(count, world)
			count += 1
		return world

	func tint(color: Color) -> void:
		if not _tinted or count <= 0:
			return
		multimesh.set_instance_color(count - 1, color)

	func set_custom(data: Color) -> void:
		if not _custom_data or count <= 0:
			return
		multimesh.set_instance_custom_data(count - 1, data)

	func commit() -> void:
		multimesh.visible_instance_count = count
		node.visible = count > 0
