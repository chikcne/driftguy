class_name CarBody
extends RefCounted

# Direct 1:1 port of src/vehicle.ts (240 Hz drift handling model).
# Simulation coordinates: +X right, +Z forward (heading = 0 -> +Z, steer > 0 turns right).

const AXLE_FRONT := 1.25
const AXLE_REAR := 1.35
const HALF_TRACK := 0.8

const WHEELBASE := AXLE_FRONT + AXLE_REAR
const WEIGHT_FRONT := AXLE_REAR / WHEELBASE
const WEIGHT_REAR := AXLE_FRONT / WHEELBASE
const SUBSTEP := 1.0 / 240.0
const LOW_SPEED_SOFTENING := 1.5
const TYRE_STIFFNESS := 6.0
const TYRE_SHAPE := 1.6
const TRACTION_LIMIT := 15.0
const BRAKE_DECEL := 17.0
const LOCKED_REAR_FRICTION := 0.7
const SELF_ALIGN := 1.0
const MAX_STEER_ANGLE := 1.1
const YAW_DAMPING := 0.9
const REVERSE_DASH_SPEED := 26.0
const REVERSE_DASH_ACCEL := 165.0 # ~0.16s ramp from 0 to top speed
const REVERSE_DASH_STOP_DECEL := 130.0 # ~0.20s / ~2.6m arrest skid
const REVERSE_DASH_THROTTLE_ARREST_DECEL := 90.0 # extra rapid halt when accelerating forward out of a reverse dash
const REVERSE_DASH_YAW_DAMP := 12.0
const REVERSE_DASH_LAT_DAMP := 14.0
const REVERSE_DASH_MOMENTUM_MIN_SPEED := 4.0
const BRAKE_REAR_UNLOAD := 0.26
const BRAKE_FRONT_LOAD := 0.42
const LIFT_OFF_REAR_UNLOAD := 0.14
const LIFT_OFF_FRONT_LOAD := 0.14
const TRAIL_BRAKE_YAW_ASSIST := 3.4
const TRAIL_BRAKE_SLIP_BONUS_RAD := deg_to_rad(10.0)
const DRIFT_BRAKE_DECEL_MULT := 0.78
const ROLLING_DRAG := 0.5
const LINEAR_DRAG := 0.012
const ENGINE_BRAKING := 3.8
const DRIFT_ANGLE_LIMIT := 0.8
# Thermal tyre-smoke model: rubber smokes when the contact patch gets hot.
# Heat input is kinetic friction power (constant mu*N) x contact-patch sliding
# speed, so it follows how fast rubber actually scrubs over the ground -- not
# the body's drift angle -- and naturally carries through manji crossovers
# where the tail is still sweeping sideways under yaw. Temperatures are
# normalised: 1.0 = equilibrium surface temp at TYRE_FULL_SLIP sliding speed.
#  - Flash layer: thin surface skin, heats/cools almost instantly.
#  - Bulk layer: tread carcass, slow to heat and slow to cool (thermal inertia).
# Calibrated from sim: steady swipe/gyro drifts sustain ~17-24 m/s rear sliding,
# manji crossovers dip to ~9-12 m/s briefly, mild non-drift turns stay ~5-6 m/s.
const TYRE_FULL_SLIP := 21.0 # Sliding speed (m/s) whose equilibrium surface temp = 1.0
const TYRE_FLASH_SHARE := 0.08
const TYRE_FLASH_RATE := 6.0
const TYRE_BULK_HEAT_RATE := 0.72 # Bulk warms smoothly over ~3 s of solid drifting (1/s)
const TYRE_BULK_COOL_RATE := 1.5 # Rapid straight-line cooling once sliding stops
const TYRE_SMOKE_TEMP := 0.3 # Normalised surface temp where rubber starts to smoke
const TYRE_SMOKE_SCRUB_SLIP := 1.5 # Sliding speed needed to shed vapour at full rate
const TYRE_BURNOUT_SLIP := 28.0 # Wheelspin surface speed at full burnout
const TYRE_REVERSE_DASH_SLIP := 0.32 # Reverse-dash wheelspin as a fraction of speed
# Heat soak: sustained or chained drifting stores extra carcass heat on top of
# surface temp, up to TYRE_MAX_HEAT. Stored heat raises smoke output above the
# 1.0 baseline and drives drift-gate XP.
const TYRE_MAX_HEAT := 1.8 # Max stored heat (normalised; 1.0 = baseline smoke)
const TYRE_SOAK_START := 0.55 # Heat input (~11.5 m/s sliding) above which heat soaks in
const TYRE_SOAK_CAP := 1.1 # Max stored carcass soak (lets 17-22 m/s drifts still reach max heat)
const TYRE_SOAK_RATE := 0.32 # Soak gain per second at full slip (heat_in = 1.0)
const TYRE_SOAK_DRIVE_MAX := 1.25 # Cap overdrive so nitrous/burnouts still ramp smoothly over ~3 s
const TYRE_SOAK_COOL_RATE := 1.4 # Aggressive straight-line soak cooling (scaled down during crossovers)
const SLIDE_SCRUB := 0.38
const HANDBRAKE_DRIFT_ANGLE_LIMIT := 1.25
const DRIFT_CATCH_STIFFNESS := 16.0
const DRIFT_CATCH_DAMPING := 3.0
# Absolute Drift-inspired handling tuning:
# Inner swipe turns cleanly with responsive countersteer and natural throttle oversteer;
# outer swipe applies progressive handbrake to kick the tail out smoothly while keeping
# momentum, and kinetic rear-grip hysteresis + throttle velocity carving lets drifts
# flow through sweeping arcs, tight hairpins, donuts, and snappy manji transitions.
const ARCADE_STEER_LOCK_LOW_MULT := 1.25
const ARCADE_STEER_LOCK_HIGH_MULT := 1.35
const ARCADE_STEER_LOCK_DRIFT_HIGH_MULT := 1.85
const ARCADE_STEER_SPEED_MULT := 2.6
const ARCADE_FRONT_GRIP_MULT := 1.35
const ARCADE_REAR_GRIP_MULT := 1.25
const ARCADE_SELF_ALIGN := 0.45
const ARCADE_YAW_DAMPING := 2.4
const ARCADE_SLIDE_ENTER_RAD := deg_to_rad(14.0)
const ARCADE_SLIDE_FULL_RAD := deg_to_rad(30.0)
const ARCADE_SLIDE_REAR_GRIP := 0.56
const ARCADE_SLIDE_IN_RATE := 11.0
const ARCADE_SLIDE_OUT_RATE := 4.5
const ARCADE_AUTO_DRIFT_GRIP_DROP := 0.14
const ARCADE_TURN_IN_YAW := 1.6
const ARCADE_DRIFT_HOLD_YAW := 3.6
const ARCADE_COUNTERSTEER_YAW := 7.2
const ARCADE_HANDBRAKE_ENGINE_KEEP := 0.78
const ARCADE_HANDBRAKE_REAR_GRIP := 0.28
const ARCADE_HANDBRAKE_LAT_FRICTION := 0.34
const ARCADE_HANDBRAKE_LONG_DRAG := 0.12
const ARCADE_HANDBRAKE_YAW := 7.8
const ARCADE_HANDBRAKE_TARGET_SLIP := deg_to_rad(54.0)
const ARCADE_DRIFT_ANGLE_LIMIT := deg_to_rad(48.0)
const ARCADE_HANDBRAKE_ANGLE_LIMIT := deg_to_rad(58.0)
const ARCADE_DRIFT_CATCH_STIFFNESS := 26.0
const ARCADE_DRIFT_CATCH_DAMPING := 5.8
const ARCADE_DRIFT_CARVE_LOW := 2.45 # rad/s velocity carve at low speed (tight donuts)
const ARCADE_DRIFT_CARVE_HIGH := 1.65 # rad/s velocity carve at top speed (sweeping arcs)
const ARCADE_DRIFT_CARVE_HB_MULT := 0.82 # handbrake swings slightly wider on entry
const ARCADE_SLIDE_SCRUB := 0.06
const ARCADE_DRIFT_DRIVE_BONUS := 0.18
const ARCADE_EXIT_YAW_DAMP := 8.0
const ARCADE_EXIT_VEL_ALIGN_RATE := 4.2
const TAIL_DRIFT_MIN_REAR_GRIP := 0.32
const TAIL_1D_MAX_SLIP_RAD := deg_to_rad(64.0)
const TAIL_1D_SLIP_STIFFNESS := 14.0
const TAIL_1D_YAW_DAMP := 2.4
const TAIL_1D_TURN_BIAS := 2.2
const TAIL_1D_LAT_PUSH := 4.8
const NITROUS_THRUST := 21.0
const NITROUS_TOP_SPEED := 0.45
const OVERSPEED_DRAG := 1.6

# Base tuning matching BASE_TUNING in src/vehicle.ts
var engine_accel := 13.0
var top_speed := 33.0
var grip_front := 12.5
var grip_rear := 11.0
var steer_lock_low := 0.6
var steer_lock_high := 0.26
var steer_speed := 4.2
var yaw_response := 1.0

var x := 0.0
var z := 0.0
var heading := 0.0
var vx := 0.0
var vz := 0.0
var yaw_rate := 0.0
var steer_angle := 0.0

var speed := 0.0
var forward_speed := 0.0
var lateral_speed := 0.0
var rear_slip_speed := 0.0
var front_slip_speed := 0.0
var burnout := 0.0
var long_accel := 0.0
var lat_accel := 0.0
var arcade_drift := true

# Reverse-dash drive state: what the wheels are doing. main.gd owns the dash
# ability (when it may start, what ends it, the cooldown) and moves the car
# between these states with start_reverse_dash(), end_reverse_dash() and
# stop_reverse_dash(); the arrest skid then plays out here on its own.
#
#   OFF --start--> POWERED --end--> ARREST_FAST <--> ARREST_SLOW --halted--> OFF
#
# POWERED: driven backwards at REVERSE_DASH_SPEED, steering and tyres ignored.
# ARREST_FAST / ARREST_SLOW: braking the leftover reverse speed to a stop, above
# or below REVERSE_DASH_MOMENTUM_MIN_SPEED (a knock can speed the car back up).
# POWERED and ARREST_FAST still carry the dash's momentum: has_dash_momentum().
const DASH_OFF := 0
const DASH_ARREST_SLOW := 1
const DASH_ARREST_FAST := 2
const DASH_POWERED := 3
var dash_state := DASH_OFF

var rear_tyre_slip := 0.0 # Rear contact-patch sliding speed (m/s), lateral + wheelspin
var rear_tyre_temp := 0.0 # Normalised rear surface temperature (flash + bulk)
var rear_tyre_heat := 0.0 # Total stored rear heat (surface + soak), 0..TYRE_MAX_HEAT * tyre_heat_capacity
var tyre_soak_room := 0.0 # more soaked heat than usual, while a raised ceiling (CarMods) gives it room
var tyre_heat_capacity := 1.0 # Scales the heat ceiling and the soak cap (the Tyre Heat chassis stat)
var _rear_bulk := 0.0
var _rear_soak := 0.0

var _leftover := 0.0
var _auto_drift := 0.0
var _drift_slide := 0.0
var _last_throttle := 0.0
var _last_hb_amount := 0.0


static func _saturate(v: float) -> float:
	return clampf(v, 0.0, 1.0)


static func _tyre_curve(slip_angle: float) -> float:
	return sin(TYRE_SHAPE * atan(TYRE_STIFFNESS * slip_angle))


func reset() -> void:
	x = 0.0
	z = 0.0
	heading = 0.0
	vx = 0.0
	vz = 0.0
	yaw_rate = 0.0
	steer_angle = 0.0
	speed = 0.0
	forward_speed = 0.0
	lateral_speed = 0.0
	rear_slip_speed = 0.0
	front_slip_speed = 0.0
	rear_tyre_slip = 0.0
	rear_tyre_temp = 0.0
	rear_tyre_heat = 0.0
	_rear_bulk = 0.0
	_rear_soak = 0.0
	burnout = 0.0
	long_accel = 0.0
	lat_accel = 0.0
	dash_state = DASH_OFF
	_leftover = 0.0
	_auto_drift = 0.0
	_drift_slide = 0.0
	_last_throttle = 0.0
	_last_hb_amount = 0.0


func start_reverse_dash() -> void:
	# Kill all existing forward and lateral momentum so every dash accelerates consistently from zero.
	vx = 0.0
	vz = 0.0
	yaw_rate = 0.0
	speed = 0.0
	forward_speed = 0.0
	lateral_speed = 0.0
	burnout = 0.0
	dash_state = DASH_POWERED


# Cut the dash's power; the car brakes itself to a halt from here.
func end_reverse_dash() -> void:
	if dash_state == DASH_POWERED:
		dash_state = DASH_ARREST_FAST


# Drop out of the dash on the spot, with no arrest skid (the car is wrecked).
func stop_reverse_dash() -> void:
	dash_state = DASH_OFF


# True while the car still carries a reverse dash's momentum: it knocks enemies
# aside, takes no wall damage, cannot score drift gates and holds the camera.
func has_dash_momentum() -> bool:
	return dash_state == DASH_POWERED or dash_state == DASH_ARREST_FAST


func get_drift_angle() -> float:
	return atan2(lateral_speed, absf(forward_speed) + 0.5)


func step(dt: float, in_throttle: float, in_brake: float, in_steer: float, in_handbrake: bool, in_boost: float, in_tail_drift_1d: float = 0.0, in_handbrake_amount: float = -1.0) -> void:
	var hb := clampf(in_handbrake_amount, 0.0, 1.0) if in_handbrake_amount >= 0.0 else (1.0 if in_handbrake else 0.0)
	_last_throttle = clampf(maxf(in_throttle, in_boost), 0.0, 1.0)
	_last_hb_amount = hb
	_leftover += minf(dt, 0.05)
	while _leftover >= SUBSTEP:
		_substep(SUBSTEP, in_throttle, in_brake, in_steer, hb, in_boost, in_tail_drift_1d)
		_leftover -= SUBSTEP
	_update_tyre_heat(dt, hb)


func _substep(dt: float, in_throttle: float, in_brake: float, in_steer: float, hb: float, in_boost: float, in_tail_drift_1d: float) -> void:
	var in_handbrake := hb > 0.02
	var fx := sin(heading)
	var fz := cos(heading)
	var rx := fz
	var rz := -fx
	var v_f := vx * fx + vz * fz
	var v_r := vx * rx + vz * rz
	var w := yaw_rate
	var abs_f := absf(v_f)

	if dash_state == DASH_POWERED:
		var dash_spd := DevTuning.reverse_dash_speed
		steer_angle = move_toward(steer_angle, 0.0, steer_speed * dt)
		var next_vf := move_toward(v_f, -dash_spd, REVERSE_DASH_ACCEL * dt)
		var next_vr := v_r * exp(-REVERSE_DASH_LAT_DAMP * dt)
		vx = fx * next_vf + rx * next_vr
		vz = fz * next_vf + rz * next_vr
		yaw_rate = w * exp(-REVERSE_DASH_YAW_DAMP * dt)
		heading += yaw_rate * dt
		x += vx * dt
		z += vz * dt

		speed = sqrt(vx * vx + vz * vz)
		forward_speed = next_vf
		lateral_speed = next_vr
		var dash_ratio := absf(next_vf) / maxf(1.0, dash_spd)
		rear_slip_speed = maxf(3.0, absf(next_vf) * 0.32)
		front_slip_speed = maxf(2.0, absf(next_vf) * 0.20)
		burnout = 0.0
		long_accel = lerpf(long_accel, -14.0 * dash_ratio, 0.12)
		lat_accel = lerpf(lat_accel, 0.0, 0.06)
		return

	var tail_1d := clampf(in_tail_drift_1d, -1.0, 1.0)
	var tail_1d_mag := absf(tail_1d)
	var tail_1d_active := tail_1d_mag > 0.05
	var tail_any_active := tail_1d_active
	var tail_any_mag := tail_1d_mag

	var spd_now := sqrt(v_f * v_f + v_r * v_r)
	var slip_now := atan2(v_r, maxf(v_f, 1.0)) if spd_now > 1.0 else 0.0
	var abs_slip := absf(slip_now)

	# Kinetic rear-slide hysteresis: static grip is crisp on straights, while once
	# the rear breaks loose (via handbrake or hard turn-in) it stays on a silky
	# kinetic slide plateau so you can glide and modulate drifts in the inner zone.
	var slip_frac := _saturate((abs_slip - ARCADE_SLIDE_ENTER_RAD) / (ARCADE_SLIDE_FULL_RAD - ARCADE_SLIDE_ENTER_RAD))
	var slide_target := maxf(hb, slip_frac) * _saturate((spd_now - 2.5) / 5.0)
	var slide_rate := DevTuning.arcade_slide_in_rate if slide_target > _drift_slide else DevTuning.arcade_slide_out_rate
	_drift_slide = lerpf(_drift_slide, slide_target, 1.0 - exp(-slide_rate * dt))

	# When the player releases steering/handbrake in arcade mode, preserve the car's
	# aimed heading instead of rubber-banding the nose back to the travel vector,
	# and smoothly hook the velocity vector up into the car's heading.
	var neutral_exit := 0.0
	if arcade_drift and not in_handbrake and not tail_any_active and absf(in_steer) < 0.14 and v_f > -0.5:
		neutral_exit = (1.0 - absf(in_steer) / 0.14) * _saturate((spd_now - 2.0) / 6.0)

	var front_lat := v_r + AXLE_FRONT * w
	var rear_lat := v_r - AXLE_REAR * w

	var speed_fraction := _saturate(spd_now / top_speed)
	var lock := lerpf(steer_lock_low, steer_lock_high, speed_fraction)
	var eff_steer_speed := steer_speed
	var base_self_align := SELF_ALIGN
	if arcade_drift:
		var high_mult := lerpf(ARCADE_STEER_LOCK_HIGH_MULT, ARCADE_STEER_LOCK_DRIFT_HIGH_MULT, _drift_slide)
		lock *= lerpf(ARCADE_STEER_LOCK_LOW_MULT, high_mult, speed_fraction)
		eff_steer_speed *= ARCADE_STEER_SPEED_MULT
		base_self_align = ARCADE_SELF_ALIGN
	var align_angle := atan2(front_lat, abs_f + 1.0) if v_f > 2.0 else 0.0
	var self_align := base_self_align * (1.0 - neutral_exit)
	var steer_target := clampf(in_steer * lock + self_align * align_angle, -MAX_STEER_ANGLE, MAX_STEER_ANGLE)
	steer_angle = move_toward(steer_angle, steer_target, eff_steer_speed * dt)

	var boost := _saturate(in_boost)
	var throttle := maxf(in_throttle, boost)
	var brake := _saturate(in_brake)

	var cd := cos(steer_angle)
	var sd := sin(steer_angle)
	var wheel_lat := -sd * v_f + cd * front_lat
	var wheel_long := cd * v_f + sd * front_lat
	var front_slip_angle := atan2(wheel_lat, absf(wheel_long) + LOW_SPEED_SOFTENING)
	# In arcade mode, soften post-peak front tyre dropoff so steering harder always
	# yields more bite instead of washing out into understeer.
	var eff_front_slip := clampf(front_slip_angle, -0.28, 0.28) if arcade_drift else front_slip_angle
	var speed_load := _saturate(spd_now / 6.0)
	var front_load := 1.0 + BRAKE_FRONT_LOAD * brake * speed_load + (LIFT_OFF_FRONT_LOAD * speed_load if throttle <= 0.05 else 0.0)
	var eff_grip_front := grip_front * (ARCADE_FRONT_GRIP_MULT if arcade_drift else 1.0)
	var eff_grip_rear := grip_rear * (ARCADE_REAR_GRIP_MULT if arcade_drift else 1.0)
	var front_force := -eff_grip_front * WEIGHT_FRONT * front_load * _tyre_curve(eff_front_slip)

	var speed_limit := top_speed * (1.0 + DevTuning.nitrous_top_speed * boost)
	var throttle_limit := speed_limit if boost > 0.01 else speed_limit * lerpf(0.18, 1.0, throttle)
	var ratio := v_f / maxf(1.0, throttle_limit)
	var headroom := maxf(0.0, 1.0 - ratio * ratio) if v_f > 0.0 else 1.0
	var engine := 0.0
	if brake <= 0.0:
		var hb_engine_scale := lerpf(1.0, DevTuning.arcade_handbrake_engine_keep, hb) if arcade_drift else (0.0 if in_handbrake else 1.0)
		var drift_drive := 1.0 + (DevTuning.arcade_drift_drive_bonus * _drift_slide if arcade_drift else 0.0)
		engine = throttle * engine_accel * headroom * hb_engine_scale * drift_drive

	var speed_gate := _saturate((spd_now - 4.0) / 9.0)
	if arcade_drift and throttle > 0.15 and brake <= 0.05:
		var steer_demand := _saturate((absf(in_steer) - 0.50) / 0.45) * speed_gate
		var ramp_rate := 6.5 if steer_demand > _auto_drift else 4.8
		_auto_drift = lerpf(_auto_drift, steer_demand, 1.0 - exp(-ramp_rate * dt))
	else:
		_auto_drift = lerpf(_auto_drift, 0.0, 1.0 - exp(-6.0 * dt))

	var tail_speed_gate := 0.0
	if tail_any_active:
		tail_speed_gate = _saturate((spd_now - 1.2) / 5.5)
	var traction_use := minf(0.75, absf(engine) / (TRACTION_LIMIT * 1.35)) if arcade_drift else minf(0.97, absf(engine) / TRACTION_LIMIT)
	var rear_grip_factor := sqrt(1.0 - traction_use * traction_use)
	rear_grip_factor *= 1.0 - BRAKE_REAR_UNLOAD * brake * speed_load
	if throttle <= 0.05:
		rear_grip_factor *= 1.0 - LIFT_OFF_REAR_UNLOAD
	if arcade_drift:
		rear_grip_factor *= lerpf(1.0, DevTuning.arcade_slide_rear_grip, _drift_slide)
		rear_grip_factor *= 1.0 - ARCADE_AUTO_DRIFT_GRIP_DROP * _auto_drift
		rear_grip_factor *= lerpf(1.0, DevTuning.arcade_handbrake_rear_grip, hb)
	if tail_any_active:
		rear_grip_factor *= lerpf(1.0, TAIL_DRIFT_MIN_REAR_GRIP, tail_any_mag)

	var rear_slip_angle := atan2(rear_lat, abs_f + LOW_SPEED_SOFTENING)
	var grip_rear_lat := -eff_grip_rear * WEIGHT_REAR * rear_grip_factor * _tyre_curve(rear_slip_angle)
	var rear_lat_force := grip_rear_lat
	var rear_long_force := 0.0
	if in_handbrake:
		var rear_speed := sqrt(v_f * v_f + rear_lat * rear_lat)
		if arcade_drift:
			var lat_scale := (ARCADE_HANDBRAKE_LAT_FRICTION * eff_grip_rear * WEIGHT_REAR * _saturate(rear_speed / 1.5)) / (rear_speed + 0.0001)
			var hb_lat := -rear_lat * lat_scale
			rear_lat_force = lerpf(grip_rear_lat, hb_lat, hb)
			rear_long_force = -v_f * lat_scale * ARCADE_HANDBRAKE_LONG_DRAG * hb
		else:
			var scale := (LOCKED_REAR_FRICTION * grip_rear * WEIGHT_REAR * _saturate(rear_speed / 1.5)) / (rear_speed + 0.0001)
			rear_lat_force = -rear_lat * scale
			rear_long_force = -v_f * scale

	var eng_brake := DevTuning.car_engine_braking
	var coasting := eng_brake if throttle <= 0.05 else (eng_brake * _saturate(1.0 - throttle) if v_f > throttle_limit else 0.0)
	var drag_force := -((ROLLING_DRAG + coasting) * tanh(v_f) + LINEAR_DRAG * v_f + OVERSPEED_DRAG * maxf(0.0, v_f - speed_limit))
	var force_long := engine + boost * DevTuning.nitrous_thrust * headroom + drag_force + rear_long_force - front_force * sd
	var force_lat := front_force * cd + rear_lat_force
	# 4-wheel foot brake decelerates smoothly along the car's velocity vector so
	# braking mid-drift shaves speed cleanly without snapping the drift angle.
	if brake > 0.0 and spd_now > 0.05:
		var brake_scale := lerpf(1.0, DRIFT_BRAKE_DECEL_MULT, _drift_slide) if arcade_drift else 1.0
		var brake_mag := minf(brake * DevTuning.car_brake_decel * brake_scale, spd_now / dt)
		force_long -= brake_mag * (v_f / spd_now)
		force_lat -= brake_mag * (v_r / spd_now)

	var arcade_yaw := 0.0
	if tail_1d_active:
		# Thumb drift: car-relative tail slip
		var desired_slip := tail_1d * (TAIL_1D_MAX_SLIP_RAD + TRAIL_BRAKE_SLIP_BONUS_RAD * brake)
		var slip_err := clampf(desired_slip - slip_now, -1.4, 1.4)
		force_lat += clampf(slip_err / 0.75, -1.0, 1.0) * TAIL_1D_LAT_PUSH * tail_speed_gate
		arcade_yaw += (-slip_err * TAIL_1D_SLIP_STIFFNESS - tail_1d * TAIL_1D_TURN_BIAS - w * TAIL_1D_YAW_DAMP) * tail_speed_gate
		if brake > 0.02:
			arcade_yaw += in_steer * brake * TRAIL_BRAKE_YAW_ASSIST * tail_speed_gate
	elif arcade_drift and spd_now > 2.5:
		var counter_dir := (in_steer * slip_now > 0.0) and abs_slip > 0.10
		var hb_speed_gate := _saturate((spd_now - 2.5) / 6.0)
		if in_handbrake:
			var hb_room := _saturate(1.0 - abs_slip / ARCADE_HANDBRAKE_TARGET_SLIP)
			var hb_authority := 1.0 if counter_dir else hb_room
			arcade_yaw += in_steer * hb * hb_authority * DevTuning.arcade_handbrake_yaw * hb_speed_gate
		if counter_dir:
			# Crisp countersteer & manji transition authority
			var cs_boost := 1.0 + 0.45 * _drift_slide
			arcade_yaw += in_steer * DevTuning.arcade_countersteer_yaw * cs_boost * hb_speed_gate
		elif throttle > 0.15 and brake <= 0.05:
			if _drift_slide > 0.12 and absf(in_steer) > 0.14:
				# Smooth drift-angle sustain on throttle once the tail is out
				var hold_room := _saturate(1.0 - abs_slip / deg_to_rad(46.0))
				arcade_yaw += in_steer * _drift_slide * hold_room * DevTuning.arcade_drift_hold_yaw * hb_speed_gate
			elif _auto_drift > 0.02:
				var turn_room := _saturate(1.0 - abs_slip / deg_to_rad(30.0))
				arcade_yaw += in_steer * _auto_drift * turn_room * DevTuning.arcade_turn_in_yaw * speed_gate
		if brake > 0.02 and absf(in_steer) > 0.05:
			var brake_room := 1.0 if counter_dir else _saturate(1.0 - abs_slip / deg_to_rad(48.0))
			arcade_yaw += in_steer * brake * brake_room * TRAIL_BRAKE_YAW_ASSIST * hb_speed_gate
		if neutral_exit > 0.001:
			arcade_yaw -= neutral_exit * w * ARCADE_EXIT_YAW_DAMP

	var tyre_yaw := ((AXLE_FRONT * front_force * cd - AXLE_REAR * rear_lat_force) / (AXLE_FRONT * AXLE_REAR)) * yaw_response
	if neutral_exit > 0.001:
		# Suppress unbalanced rear self-straightening torque on release so the nose
		# holds its aimed heading instead of snapping back into the old velocity vector.
		tyre_yaw *= (1.0 - neutral_exit)
	var eff_yaw_damp := ARCADE_YAW_DAMPING if arcade_drift else YAW_DAMPING
	var yaw_accel := (
		tyre_yaw
		- w * eff_yaw_damp
		+ arcade_yaw
		+ _drift_catch(v_f, v_r, w, hb, tail_any_mag) * (1.0 - neutral_exit)
	)

	var spd_total := sqrt(v_f * v_f + v_r * v_r)
	var scrub_coeff := DevTuning.arcade_slide_scrub if arcade_drift else SLIDE_SCRUB
	var scrub := 0.0 if (in_handbrake or tail_any_active) else (scrub_coeff * maxf(0.0, absf(rear_lat) - 2.0)) / (spd_total + 0.5)
	if spd_total > speed_limit:
		scrub += OVERSPEED_DRAG * (spd_total - speed_limit) / spd_total
	if dash_state != DASH_OFF:
		# Rapidly arrest any residual reverse-dash speed without ever reversing under normal controls.
		# Accelerating forward halts the reverse dash significantly faster than normal acceleration.
		var arrest_rate := REVERSE_DASH_STOP_DECEL + throttle * REVERSE_DASH_THROTTLE_ARREST_DECEL + brake * DevTuning.car_brake_decel
		var next_vf := minf(0.0, v_f + arrest_rate * dt)
		var next_vr := v_r * exp(-REVERSE_DASH_LAT_DAMP * dt)
		vx = fx * next_vf + rx * next_vr
		vz = fz * next_vf + rz * next_vr
		yaw_rate = w * exp(-REVERSE_DASH_YAW_DAMP * dt)
		heading += yaw_rate * dt
		x += vx * dt
		z += vz * dt
		v_f = next_vf
		v_r = next_vr
		if v_f >= -0.05:
			vx -= fx * v_f
			vz -= fz * v_f
			v_f = 0.0
			dash_state = DASH_OFF
	else:
		var prev_vf := v_f
		vx += (fx * force_long + rx * force_lat - vx * scrub) * dt
		vz += (fz * force_long + rz * force_lat - vz * scrub) * dt
		yaw_rate += yaw_accel * dt
		heading += yaw_rate * dt
		x += vx * dt
		z += vz * dt
		v_f = vx * fx + vz * fz
		v_r = vx * rx + vz * rz
		var spd_after := sqrt(v_f * v_f + v_r * v_r)
		if arcade_drift and spd_after > 1.0:
			var slip_after := atan2(v_r, v_f)
			if absf(slip_after) < PI * 0.65:
				var next_slip := slip_after
				if neutral_exit > 0.001:
					# Smoothly hook velocity up into heading on thumb release (zero snap-back).
					next_slip = slip_after * exp(-ARCADE_EXIT_VEL_ALIGN_RATE * neutral_exit * dt)
				elif _drift_slide > 0.02 and absf(slip_after) > 0.02:
					# Absolute Drift velocity carving: forward drive + cornering bite smoothly
					# curves the travel vector toward the angled nose so drifts carve brisk,
					# sweeping arcs and tight donuts instead of floating straight like a puck.
					var carve_base := lerpf(DevTuning.arcade_drift_carve_low, DevTuning.arcade_drift_carve_high, speed_fraction)
					var drive_scale := lerpf(0.35, 1.0, throttle) * lerpf(1.0, ARCADE_DRIFT_CARVE_HB_MULT, hb)
					var carve_step := carve_base * drive_scale * _drift_slide * absf(sin(slip_after)) * dt
					next_slip = move_toward(slip_after, 0.0, carve_step)
				if next_slip != slip_after:
					v_f = spd_after * cos(next_slip)
					v_r = spd_after * sin(next_slip)
					vx = fx * v_f + rx * v_r
					vz = fz * v_f + rz * v_r
		if brake > 0.0 and ((prev_vf >= 0.0 and v_f < 0.0) or (prev_vf <= 0.0 and v_f > 0.0)):
			# Normal braking never pushes the car into reverse.
			vx -= fx * v_f
			vz -= fz * v_f
			v_f = 0.0

	speed = sqrt(vx * vx + vz * vz)
	forward_speed = v_f
	lateral_speed = v_r
	if dash_state != DASH_OFF:
		dash_state = DASH_ARREST_FAST if v_f < -REVERSE_DASH_MOMENTUM_MIN_SPEED else DASH_ARREST_SLOW
	var arrest_slip := absf(v_f) * 0.25 if dash_state == DASH_ARREST_FAST else 0.0
	var tail_slip := (absf(rear_lat) + tail_any_mag * tail_speed_gate * 3.2) if tail_any_active else absf(rear_lat)
	var hb_slip := lerpf(tail_slip, sqrt(v_f * v_f + rear_lat * rear_lat), hb * 0.7) if in_handbrake else tail_slip
	rear_slip_speed = maxf(arrest_slip, hb_slip)
	front_slip_speed = maxf(arrest_slip * 0.6, absf(wheel_lat))
	burnout = 0.0 if (in_handbrake or v_f < -0.5) else traction_use * throttle * _saturate(1.0 - abs_f / (top_speed * 0.6))
	long_accel = lerpf(long_accel, force_long, 0.02)
	lat_accel = lerpf(lat_accel, force_lat, 0.02)


func _drift_catch(v_f: float, v_r: float, w: float, hb_amount: float, tail_mag: float = 0.0) -> float:
	var spd := sqrt(v_f * v_f + v_r * v_r)
	if spd < 3.0:
		return 0.0
	var slip_angle := atan2(v_r, v_f)
	var limit: float
	var stiff: float
	var damp: float
	if arcade_drift or tail_mag > 0.05:
		var tail_blend := maxf(hb_amount, _saturate(tail_mag / 0.6))
		limit = lerpf(deg_to_rad(DevTuning.arcade_drift_angle_limit_deg), deg_to_rad(DevTuning.arcade_handbrake_angle_limit_deg), tail_blend)
		stiff = ARCADE_DRIFT_CATCH_STIFFNESS
		damp = ARCADE_DRIFT_CATCH_DAMPING
	else:
		limit = HANDBRAKE_DRIFT_ANGLE_LIMIT if hb_amount > 0.05 else DRIFT_ANGLE_LIMIT
		stiff = DRIFT_CATCH_STIFFNESS
		damp = DRIFT_CATCH_DAMPING
	var excess := absf(slip_angle) - limit
	if excess <= 0.0 or absf(slip_angle) > PI * 0.75:
		return 0.0
	var authority := _saturate(spd / 8.0)
	var swinging_out := 1.0 if signf(slip_angle) * w < 0.0 else 0.0
	return authority * (signf(slip_angle) * excess * stiff - w * damp * swinging_out * _saturate(excess * 4.0))


# Raw rear-tyre slide amount (0..1) from slip speed alone; drives screech audio.
func slide_intensity() -> float:
	return _saturate((rear_slip_speed - 1.1) / 5.5) if arcade_drift else _saturate((rear_slip_speed - 2.0) / 7.0)


func _update_tyre_heat(dt: float, hb_amount: float) -> void:
	var rear_lat := absf(lateral_speed - AXLE_REAR * yaw_rate)
	var long_slip := burnout * DevTuning.tyre_burnout_slip
	if dash_state == DASH_POWERED or dash_state == DASH_ARREST_FAST:
		long_slip = maxf(long_slip, absf(forward_speed) * TYRE_REVERSE_DASH_SLIP)
	else:
		if _drift_slide > 0.1 and _last_throttle > 0.1:
			long_slip = maxf(long_slip, _drift_slide * _last_throttle * 9.5)
		if hb_amount > 0.02:
			long_slip = maxf(long_slip, absf(forward_speed) * (0.45 * hb_amount if arcade_drift else hb_amount))
	rear_tyre_slip = sqrt(rear_lat * rear_lat + long_slip * long_slip)
	var heat_in := rear_tyre_slip / maxf(1.0, DevTuning.tyre_full_slip)
	var rear := _heat_layers(dt, minf(1.0, heat_in), _rear_bulk, rear_tyre_temp)
	_rear_bulk = rear.x
	rear_tyre_temp = rear.y
	var soak_start := DevTuning.tyre_soak_start
	var max_heat := DevTuning.tyre_max_heat * tyre_heat_capacity
	if heat_in > soak_start:
		var drive := minf(DevTuning.tyre_soak_drive_max, (heat_in - soak_start) / maxf(0.05, 1.0 - soak_start))
		_rear_soak += DevTuning.tyre_soak_rate * drive * dt
	else:
		var cool_f := 1.0 - heat_in / maxf(0.05, soak_start)
		_rear_soak *= exp(-DevTuning.tyre_soak_cool_rate * cool_f * dt)
	_rear_soak = clampf(_rear_soak, 0.0, minf(DevTuning.tyre_soak_cap * tyre_heat_capacity + tyre_soak_room, maxf(0.0, max_heat - rear_tyre_temp)))
	rear_tyre_heat = minf(max_heat, rear_tyre_temp + _rear_soak)


# Heat put into the rear tyres from outside (hot ground), in the units of
# rear_tyre_heat. It soaks in as heat from sliding does, and cools the same way.
func add_tyre_heat(amount: float) -> void:
	_rear_soak = maxf(0.0, _rear_soak + amount)
	rear_tyre_heat = clampf(rear_tyre_heat + amount, 0.0, DevTuning.tyre_max_heat * tyre_heat_capacity)


# Takes `share` (0 to 1) of the heat out of the rear tyres: water, rain.
func cool_tyres(share: float) -> void:
	var keep := 1.0 - clampf(share, 0.0, 1.0)
	_rear_soak *= keep
	_rear_bulk *= keep
	rear_tyre_temp *= keep
	rear_tyre_heat *= keep


# Returns (bulk, surface) temps after dt given normalised heat input.
func _heat_layers(dt: float, heat: float, bulk: float, surface: float) -> Vector2:
	var flash_share := DevTuning.tyre_flash_share
	var bulk_target := (1.0 - flash_share) * heat
	var bulk_rate := DevTuning.tyre_bulk_heat_rate if bulk_target > bulk else DevTuning.tyre_bulk_cool_rate
	bulk = lerpf(bulk, bulk_target, 1.0 - exp(-bulk_rate * dt))
	var flash := surface - bulk
	flash = lerpf(flash, flash_share * heat, 1.0 - exp(-DevTuning.tyre_flash_rate * dt))
	return Vector2(bulk, bulk + maxf(0.0, flash))


# Rear tyre smoke output: stored heat above the smoke threshold, shed only while
# the rubber is still sliding. 1.0 at heat 1.0, up to ~2.1 with fully soaked
# tyres (TYRE_MAX_HEAT). Fronts never smoke.
func smoke_intensity() -> float:
	var smoke_temp := DevTuning.tyre_smoke_temp
	var hot := maxf(0.0, (rear_tyre_heat - smoke_temp) / maxf(0.05, 1.0 - smoke_temp))
	return hot * _saturate(rear_tyre_slip / maxf(0.05, DevTuning.tyre_smoke_scrub_slip))
