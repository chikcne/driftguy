class_name GyroStabilizer
extends RefCounted

# Phone-roll estimator for gyro steering + counter-rotating horizon lock.
#
# On iOS, Godot rotates CoreMotion's gravity and rotationRate into the active
# screen orientation: +X = screen right, +Y = screen up, +Z = out of the screen.
# Turning the phone clockwise (steering right) tilts gravity toward +X
# (gravity_roll = atan2(g.x, -g.y) > 0) and gives a negative rate around +Z.
#
# Fusing gyro.z (zero lag) with gravity_roll (drift free) in a complementary
# filter gives a crisp, drift-free roll, fading the gravity anchor out when the
# phone is held flat. With no IMU (desktop), A/D or Left/Right simulate turning
# the phone so steering and counter-rotation can be previewed.

const COUNTER_ROTATE_SCALE := 0.85 # Fraction of the phone's roll the camera cancels.
const MAX_STEER_DEG := 38.0
const DEADZONE_DEG := 2.5
const STEER_CURVE := 1.25
# Gravity anchor weight per 60 Hz tick. CoreMotion's gravity is already
# gyro-fused, so leaning on it harder keeps the horizon from creeping during
# fast wheel turns or frame-rate dips without adding noise.
const GRAVITY_CORRECTION := 0.08
# One-euro filter on the displayed roll: heavy smoothing when the phone is
# held steady (kills hand tremor and sensor jitter), opening up as it turns
# so fast turns aren't lagged. Steering uses the unfiltered roll.
const VIEW_MIN_CUTOFF_HZ := 1.6
const VIEW_BETA := 1.2 # Cutoff Hz added per rad/s of roll speed.
const VIEW_DERIV_CUTOFF_HZ := 2.0
# A gravity-roll jump this large in one sample is the screen flipping between
# landscape-left and landscape-right, not the phone turning.
const ORIENTATION_FLIP_RAD := deg_to_rad(140.0)

var has_hardware_imu := false
var fused_roll := 0.0
var zero_offset := 0.0
var steer_output := 0.0 # -1..1, + = steer right
var roll := 0.0 # Unfiltered roll from straight ahead, radians (+ = clockwise)
var display_roll := 0.0 # Radians to counter-rotate the camera (+ = phone turned clockwise)

var _gravity_roll := 0.0
var _plane_gravity := 0.0
var _initialized := false
var _pending_recenter := true
var _sim_roll := 0.0
var _view_roll := 0.0
var _view_speed := 0.0


# Makes the phone's current roll the new "straight ahead".
func recenter() -> void:
	var g := Input.get_gravity()
	if g.length_squared() > 0.01 or Input.get_gyroscope().length_squared() > 0.0001:
		has_hardware_imu = true
	if has_hardware_imu:
		_plane_gravity = sqrt(g.x * g.x + g.y * g.y)
		if _plane_gravity > 1.2:
			_gravity_roll = atan2(g.x, -g.y)
			fused_roll = _gravity_roll
			_initialized = true
		if _initialized:
			zero_offset = fused_roll
			_pending_recenter = false
		else:
			_pending_recenter = true
	else:
		_sim_roll = 0.0
		fused_roll = 0.0
		zero_offset = 0.0
		_pending_recenter = false
	steer_output = 0.0
	roll = 0.0
	display_roll = 0.0
	_view_roll = 0.0
	_view_speed = 0.0


func update(dt: float, sim_left: bool, sim_right: bool) -> void:
	var g := Input.get_gravity()
	var w := Input.get_gyroscope()
	if g.length_squared() > 0.01 or w.length_squared() > 0.0001:
		has_hardware_imu = true

	if has_hardware_imu:
		_update_imu(dt, g, w)
	else:
		_update_desktop_sim(dt, sim_left, sim_right)

	roll = _wrap_angle(fused_roll - zero_offset)
	var max_rad := deg_to_rad(MAX_STEER_DEG)
	var dead_rad := deg_to_rad(DEADZONE_DEG)
	var mag := absf(roll)
	if mag <= dead_rad:
		steer_output = 0.0
	else:
		var norm := clampf((mag - dead_rad) / (max_rad - dead_rad), 0.0, 1.0)
		steer_output = signf(roll) * pow(norm, STEER_CURVE)
	# Counter-rotation follows the true roll so the desert stays level with gravity.
	_filter_view(roll, dt)
	display_roll = _view_roll * COUNTER_ROTATE_SCALE


func _filter_view(roll: float, dt: float) -> void:
	if dt <= 0.0:
		return
	var raw_speed := _wrap_angle(roll - _view_roll) / dt
	_view_speed = lerpf(_view_speed, raw_speed, _smoothing_alpha(VIEW_DERIV_CUTOFF_HZ, dt))
	var cutoff := VIEW_MIN_CUTOFF_HZ + VIEW_BETA * absf(_view_speed)
	_view_roll = _lerp_angle(_view_roll, roll, _smoothing_alpha(cutoff, dt))


static func _smoothing_alpha(cutoff_hz: float, dt: float) -> float:
	var tau := 1.0 / (TAU * cutoff_hz)
	return 1.0 / (1.0 + tau / dt)


func _update_imu(dt: float, g: Vector3, w: Vector3) -> void:
	_plane_gravity = sqrt(g.x * g.x + g.y * g.y)
	if _plane_gravity > 0.25:
		var next_roll := atan2(g.x, -g.y)
		var jump := _wrap_angle(next_roll - _gravity_roll)
		if _initialized and _plane_gravity > 2.0 and absf(jump) > ORIENTATION_FLIP_RAD:
			# The OS re-mapped the axes for the other landscape side: shift the
			# whole frame so steering carries on without a lurch.
			fused_roll = _wrap_angle(fused_roll + jump)
			zero_offset = _wrap_angle(zero_offset + jump)
		_gravity_roll = next_roll

	if not _initialized:
		fused_roll = _gravity_roll if _plane_gravity > 0.25 else 0.0
		_initialized = true
		if _pending_recenter:
			zero_offset = fused_roll
			_pending_recenter = false
		return

	# Integrate the gyro around screen Z (clockwise = -w.z).
	var predicted := _wrap_angle(fused_roll - w.z * dt)
	# Fade the gravity anchor out as the phone nears flat (avoids gimbal jitter).
	var flat_fade := clampf((_plane_gravity - 1.2) / 3.3, 0.0, 1.0)
	var alpha := (1.0 - pow(1.0 - GRAVITY_CORRECTION, dt * 60.0)) * flat_fade
	if alpha > 0.0:
		fused_roll = _lerp_angle(predicted, _gravity_roll, alpha)
	else:
		fused_roll = predicted


func _update_desktop_sim(dt: float, left: bool, right: bool) -> void:
	var target := ((1.0 if right else 0.0) - (1.0 if left else 0.0)) * deg_to_rad(MAX_STEER_DEG)
	_sim_roll = lerpf(_sim_roll, target, 1.0 - exp(-9.0 * dt))
	fused_roll = _sim_roll


static func _wrap_angle(angle: float) -> float:
	return fposmod(angle + PI, TAU) - PI


static func _lerp_angle(from_angle: float, to_angle: float, weight: float) -> float:
	return _wrap_angle(from_angle + _wrap_angle(to_angle - from_angle) * weight)
